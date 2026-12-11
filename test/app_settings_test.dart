import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_preferences.dart';
import 'package:meshever/radio/radio_settings.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class SettingsTestRadio extends TestRadio {
  SettingsTestRadio(super.protocol);
  Object token = Object();
  Completer<RadioSettings>? reading;
  Completer<RadioSettingsDocument>? groupReading;
  Completer<SettingsWriteResult>? saving;
  int writes = 0;
  int groupReads = 0;
  bool sessionAvailable = true;

  RadioSettings snapshot({String name = 'Alpha'}) => RadioSettings(
    sessionToken: token,
    deviceId: deviceId ?? 'radio-a',
    name: name,
    channels: [
      RadioChannelSettings(index: 0, name: 'Public', key: [1]),
    ],
    lora: const RadioLoRaSettings(
      bandwidthKhz: 250,
      spreadingFactor: 11,
      codingRate: 5,
    ),
  );

  @override
  bool get supportsSettings => true;
  @override
  Object? get settingsSessionToken => sessionAvailable ? token : null;
  @override
  Future<RadioSettings> readSettings() async =>
      await reading?.future ?? snapshot();
  @override
  Future<RadioSettingsDocument> readSettingsGroup(String groupId) async {
    groupReads++;
    return await groupReading?.future ??
        RadioSettingsDocument(
          sessionToken: token,
          deviceId: deviceId ?? 'radio-a',
          groupId: groupId,
          fields: const [],
        );
  }

  @override
  Future<SettingsWriteResult> saveSettings(RadioSettingsChange change) async {
    writes++;
    return await saving?.future ??
        SettingsWriteResult(
          status: SettingsWriteStatus.verified,
          description: 'Bestätigt',
          settings: snapshot(name: 'Neuer Name'),
        );
  }
}

void main() {
  late AppController controller;
  late List<SettingsTestRadio> radios;
  late MemoryRadioPreferences preferences;

  setUp(() async {
    radios = [];
    preferences = MemoryRadioPreferences();
    controller = AppController(
      createRadio: (protocol) {
        final radio = SettingsTestRadio(protocol);
        radios.add(radio);
        return radio;
      },
      scanner: TestScanner(),
      preferences: preferences,
    );
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
  });
  tearDown(() => controller.dispose());

  test(
    'save stops bridge and blocks conflicting operations on its slot',
    () async {
      controller.bridge.configure(channelA: 0, channelB: 0);
      controller.bridge.setEnabled(true);
      radios[0].saving = Completer<SettingsWriteResult>();
      controller.setDraft('Warten');
      final save = controller.saveRadioSettings(
        0,
        RadioNameChange(sessionToken: radios[0].token, name: 'Neu'),
      );
      expect(controller.bridge.enabled, isFalse);
      expect(controller.slots[0].settingsBusy, isTrue);
      expect(controller.canSend, isFalse);
      await expectLater(controller.readRadioSettings(0), throwsStateError);
      // A different radio remains usable while this radio applies its settings.
      controller.selectSlot(1);
      controller.setDraft('Andere Seite');
      expect(controller.canSend, isTrue);
      expect(await controller.readRadioSettings(1), isA<RadioSettings>());
      controller.bridge.setEnabled(true);
      expect(controller.bridge.enabled, isFalse);
      radios[0].saving!.complete(
        SettingsWriteResult(
          status: SettingsWriteStatus.verified,
          description: 'Bestätigt',
          settings: radios[0].snapshot(name: 'Neu'),
        ),
      );
      await save;
      expect(controller.slots[0].settingsBusy, isFalse);
      expect(controller.bridge.enabled, isFalse);
      await controller.flushPreferences();
      expect((await preferences.load()).first.name, 'Neu');
    },
  );

  test('reading settings leaves an active bridge enabled', () async {
    controller.bridge.configure(channelA: 0, channelB: 0);
    controller.bridge.setEnabled(true);
    await controller.readRadioSettings(0);
    expect(controller.bridge.enabled, isTrue);
  });

  test(
    'reading a group locks only its slot and preserves the bridge',
    () async {
      controller.bridge.configure(channelA: 0, channelB: 0);
      controller.bridge.setEnabled(true);
      radios[0].reading = Completer<RadioSettings>();
      radios[0].groupReading = Completer<RadioSettingsDocument>();
      controller.setDraft('Warten');
      final read = controller.readRadioSettingsGroup(0, 'device');
      expect(controller.slots[0].settingsBusy, isTrue);
      expect(controller.canSend, isFalse);
      expect(controller.bridge.enabled, isTrue);
      await expectLater(controller.readRadioSettings(0), throwsStateError);
      await expectLater(
        controller.readRadioSettingsGroup(0, 'network'),
        throwsStateError,
      );
      await expectLater(
        controller.saveRadioSettings(
          0,
          RadioNameChange(sessionToken: radios[0].token, name: 'Neu'),
        ),
        throwsStateError,
      );
      controller.selectSlot(1);
      controller.setDraft('Andere Seite');
      expect(controller.canSend, isTrue);
      expect(
        await controller.readRadioSettingsGroup(1, 'device'),
        isA<RadioSettingsDocument>(),
      );
      final document = RadioSettingsDocument(
        sessionToken: radios[0].token,
        deviceId: deviceA.id.toUpperCase(),
        groupId: 'device',
        fields: const [],
      );
      radios[0].groupReading!.complete(document);
      expect(await read, same(document));
      expect(radios[0].groupReads, 1);
      expect(controller.slots[0].settingsBusy, isFalse);
      expect(controller.bridge.enabled, isTrue);
    },
  );

  test('late group after a manual disconnect is rejected', () async {
    final token = radios[0].token;
    radios[0].groupReading = Completer<RadioSettingsDocument>();
    final read = controller.readRadioSettingsGroup(0, 'device');
    final checked = expectLater(read, throwsStateError);
    await controller.disconnectSlot(0);
    radios[0].groupReading!.complete(
      RadioSettingsDocument(
        sessionToken: token,
        deviceId: deviceA.id,
        groupId: 'device',
        fields: const [],
      ),
    );
    await checked;
    expect(controller.slots[0].settingsBusy, isFalse);
  });

  for (final mismatch in ['device', 'group', 'session']) {
    test('a group document with a different $mismatch is rejected', () async {
      radios[0].groupReading = Completer<RadioSettingsDocument>();
      final read = controller.readRadioSettingsGroup(0, 'device');
      final checked = expectLater(read, throwsStateError);
      radios[0].groupReading!.complete(
        RadioSettingsDocument(
          sessionToken: mismatch == 'session' ? Object() : radios[0].token,
          deviceId: mismatch == 'device' ? deviceB.id : deviceA.id,
          groupId: mismatch == 'group' ? 'network' : 'device',
          fields: const [],
        ),
      );
      await checked;
      expect(controller.slots[0].settingsBusy, isFalse);
    });
  }

  test(
    'same device with a replaced settings session rejects late groups',
    () async {
      final token = radios[0].token;
      radios[0].groupReading = Completer<RadioSettingsDocument>();
      final read = controller.readRadioSettingsGroup(0, 'device');
      final checked = expectLater(read, throwsStateError);
      radios[0].token = Object();
      radios[0].groupReading!.complete(
        RadioSettingsDocument(
          sessionToken: token,
          deviceId: deviceA.id,
          groupId: 'device',
          fields: const [],
        ),
      );
      await checked;
      expect(controller.slots[0].settingsBusy, isFalse);
    },
  );

  test(
    'a device replacement rejects a document for the initial device',
    () async {
      radios[0].groupReading = Completer<RadioSettingsDocument>();
      final read = controller.readRadioSettingsGroup(0, 'device');
      final checked = expectLater(read, throwsStateError);
      radios[0].deviceId = deviceB.id;
      radios[0].groupReading!.complete(
        RadioSettingsDocument(
          sessionToken: radios[0].token,
          deviceId: deviceA.id,
          groupId: 'device',
          fields: const [],
        ),
      );
      await checked;
      expect(controller.slots[0].settingsBusy, isFalse);
    },
  );

  test('a missing settings session prevents any group request', () async {
    radios[0].sessionAvailable = false;
    await expectLater(
      controller.readRadioSettingsGroup(0, 'device'),
      throwsStateError,
    );
    expect(radios[0].groupReads, 0);
    expect(controller.slots[0].settingsBusy, isFalse);
  });

  test('a failed group read unlocks the slot without retrying', () async {
    radios[0].groupReading = Completer<RadioSettingsDocument>();
    final read = controller.readRadioSettingsGroup(0, 'device');
    final checked = expectLater(read, throwsStateError);
    radios[0].groupReading!.completeError(StateError('Abgelehnt'));
    await checked;
    expect(controller.slots[0].settingsBusy, isFalse);
    expect(radios[0].groupReads, 1);
  });

  test('late settings after a manual disconnect are rejected', () async {
    final previous = radios[0].snapshot();
    radios[0].reading = Completer<RadioSettings>();
    final read = controller.readRadioSettings(0);
    final checked = expectLater(read, throwsStateError);
    await controller.disconnectSlot(0);
    radios[0].reading!.complete(previous);
    await checked;
    expect(controller.slots[0].settingsBusy, isFalse);
  });

  test(
    'unconfirmed reboot result never becomes success or auto retry',
    () async {
      radios[0].saving = Completer<SettingsWriteResult>();
      final save = controller.saveRadioSettings(
        0,
        RadioNameChange(sessionToken: radios[0].token, name: 'Unbestätigt'),
      );
      radios[0].saving!.complete(
        const SettingsWriteResult(
          status: SettingsWriteStatus.pendingReconnect,
          description: 'Nach Wiederverbindung prüfen',
        ),
      );
      expect((await save).status, SettingsWriteStatus.pendingReconnect);
      await controller.flushPreferences();
      expect(radios[0].writes, 1);
      expect((await preferences.load()).first.name, 'Alpha');
      expect(controller.slots[0].settingsBusy, isFalse);
    },
  );

  for (final mismatch in [
    'device',
    'group',
    'session',
    'missing',
    'reconnected',
  ]) {
    test('verified group save rejects a mismatched $mismatch result', () async {
      final token = radios[0].token;
      radios[0].saving = Completer<SettingsWriteResult>();
      final save = controller.saveRadioSettings(
        0,
        RadioSettingsGroupChange(
          sessionToken: token,
          groupId: 'device',
          values: {},
        ),
      );
      final checked = expectLater(save, throwsStateError);
      if (mismatch == 'reconnected') radios[0].token = Object();
      radios[0].saving!.complete(
        SettingsWriteResult(
          status: SettingsWriteStatus.verified,
          description: 'Bestätigt',
          document: mismatch == 'missing'
              ? null
              : RadioSettingsDocument(
                  sessionToken: mismatch == 'session' ? Object() : token,
                  deviceId: mismatch == 'device' ? deviceB.id : deviceA.id,
                  groupId: mismatch == 'group' ? 'network' : 'device',
                  fields: const [],
                ),
        ),
      );
      await checked;
      expect(controller.slots[0].settingsBusy, isFalse);
      expect(radios[0].writes, 1);
    });
  }

  test('verified group save accepts a matching readback document', () async {
    final token = radios[0].token;
    radios[0].saving = Completer<SettingsWriteResult>();
    final save = controller.saveRadioSettings(
      0,
      RadioSettingsGroupChange(
        sessionToken: token,
        groupId: 'device',
        values: {},
      ),
    );
    final document = RadioSettingsDocument(
      sessionToken: token,
      deviceId: deviceA.id,
      groupId: 'device',
      fields: const [],
    );
    radios[0].saving!.complete(
      SettingsWriteResult(
        status: SettingsWriteStatus.verified,
        description: 'Bestätigt',
        document: document,
      ),
    );
    expect((await save).document, same(document));
    expect(controller.slots[0].settingsBusy, isFalse);
  });

  test('failed write unlocks the slot and keeps the bridge stopped', () async {
    radios[0].saving = Completer<SettingsWriteResult>();
    final save = controller.saveRadioSettings(
      0,
      RadioNameChange(sessionToken: radios[0].token, name: 'Neu'),
    );
    final checked = expectLater(save, throwsStateError);
    radios[0].saving!.completeError(StateError('Abgelehnt'));
    await checked;
    expect(controller.slots[0].settingsBusy, isFalse);
    expect(controller.bridge.enabled, isFalse);
    expect(radios[0].writes, 1);
  });

  test(
    'verified owner readback persists the actual device display name',
    () async {
      final token = radios[0].token;
      radios[0].saving = Completer<SettingsWriteResult>();
      final save = controller.saveRadioSettings(
        0,
        RadioSettingsGroupChange(
          sessionToken: token,
          groupId: 'owner',
          values: {'longName': 'Requested name'},
        ),
      );
      radios[0].displayName = 'Confirmed device name';
      radios[0].saving!.complete(
        SettingsWriteResult(
          status: SettingsWriteStatus.verified,
          description: 'Bestätigt',
          document: RadioSettingsDocument(
            sessionToken: token,
            deviceId: deviceA.id,
            groupId: 'owner',
            fields: const [],
          ),
        ),
      );
      await save;
      await controller.flushPreferences();
      expect((await preferences.load()).first.name, 'Confirmed device name');
      expect(controller.slots[0].savedRadio!.name, 'Confirmed device name');
    },
  );

  test('unconfirmed owner change preserves the saved radio name', () async {
    radios[0].saving = Completer<SettingsWriteResult>();
    final save = controller.saveRadioSettings(
      0,
      RadioSettingsGroupChange(
        sessionToken: radios[0].token,
        groupId: 'owner',
        values: {'longName': 'Requested name'},
      ),
    );
    radios[0].displayName = 'Unconfirmed name';
    radios[0].saving!.complete(
      const SettingsWriteResult(
        status: SettingsWriteStatus.pendingReconnect,
        description: 'Nach Wiederverbindung prüfen',
      ),
    );
    expect((await save).status, SettingsWriteStatus.pendingReconnect);
    await controller.flushPreferences();
    expect((await preferences.load()).first.name, 'Alpha');
    expect(controller.slots[0].savedRadio!.name, 'Alpha');
  });
}
