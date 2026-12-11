import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';

import 'app_controller_test.dart' show TestScanner, deviceA, deviceB;
import 'app_settings_test.dart' show SettingsTestRadio;

const _peer = RadioNode(
  id: '0404040404040404040404040404040404040404040404040404040404040404',
  name: 'Peer',
);
const _self = RadioNode(
  id: '0101010101010101010101010101010101010101010101010101010101010101',
  name: 'Self',
  isSelf: true,
);

class _PathRadio extends SettingsTestRadio {
  _PathRadio(super.protocol);
  final resets = <String>[];
  Completer<void>? resetting;

  @override
  bool get supportsContactPathReset => protocol == MeshProtocol.meshcore;

  @override
  Future<void> resetContactPath(String publicKey) async {
    resets.add(publicKey);
    await resetting?.future;
  }
}

void main() {
  late AppController controller;
  late List<_PathRadio> radios;

  setUp(() async {
    radios = [];
    controller = AppController(
      scanner: TestScanner(),
      createRadio: (protocol) {
        final radio = _PathRadio(protocol)..nodes = [_self, _peer];
        radios.add(radio);
        return radio;
      },
    );
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
  });
  tearDown(() => controller.dispose());

  test(
    'path reset binds its slot and preserves an active channel bridge',
    () async {
      controller.bridge.configure(channelA: 0, channelB: 0);
      controller.bridge.setEnabled(true);
      controller.selectSlot(1);
      controller.setDraft('Warten');
      radios[1].resetting = Completer<void>();
      final reset = controller.resetPeerPath(1, _peer);
      expect(radios[1].resets, [_peer.id]);
      expect(radios[0].resets, isEmpty);
      expect(controller.slots[1].settingsBusy, isTrue);
      expect(controller.canSend, isFalse);
      expect(controller.bridge.enabled, isTrue);
      await expectLater(controller.resetPeerPath(1, _peer), throwsStateError);
      await expectLater(controller.readRadioSettings(1), throwsStateError);
      controller.selectSlot(0);
      controller.setDraft('Andere Seite');
      expect(controller.canSend, isTrue);
      radios[1].resetting!.complete();
      await reset;
      expect(controller.slots[1].settingsBusy, isFalse);
      expect(controller.bridge.enabled, isTrue);
      expect(controller.slots[1].draft, 'Warten');
    },
  );

  test('unsupported, unknown and self contacts never issue a reset', () async {
    await expectLater(controller.resetPeerPath(0, _peer), throwsStateError);
    await expectLater(controller.resetPeerPath(1, _self), throwsStateError);
    await expectLater(
      controller.resetPeerPath(
        1,
        const RadioNode(id: 'missing', name: 'Missing'),
      ),
      throwsStateError,
    );
    expect(radios.expand((radio) => radio.resets), isEmpty);
    expect(controller.slots[1].settingsBusy, isFalse);
  });

  test(
    'missing session prevents a path reset before any adapter call',
    () async {
      radios[1].sessionAvailable = false;
      await expectLater(controller.resetPeerPath(1, _peer), throwsStateError);
      expect(radios[1].resets, isEmpty);
      expect(controller.slots[1].settingsBusy, isFalse);
    },
  );

  test(
    'a late reset after a manual disconnect cannot report success',
    () async {
      radios[1].resetting = Completer<void>();
      final reset = controller.resetPeerPath(1, _peer);
      final checked = expectLater(reset, throwsStateError);
      await controller.disconnectSlot(1);
      radios[1].resetting!.complete();
      await checked;
      expect(controller.slots[1].settingsBusy, isFalse);
      expect(radios[1].resets, [_peer.id]);
      expect(controller.slots[1].reconnectEnabled, isFalse);
    },
  );

  for (final changed in ['device', 'session']) {
    test('a replaced $changed rejects the old path reset result', () async {
      radios[1].resetting = Completer<void>();
      final reset = controller.resetPeerPath(1, _peer);
      final checked = expectLater(reset, throwsStateError);
      if (changed == 'device') {
        radios[1].deviceId = deviceA.id;
      } else {
        radios[1].token = Object();
      }
      radios[1].resetting!.complete();
      await checked;
      expect(controller.slots[1].settingsBusy, isFalse);
      expect(radios[1].resets, [_peer.id]);
    });
  }

  test('an unconfirmed reset releases the slot without retrying', () async {
    radios[1].resetting = Completer<void>();
    final reset = controller.resetPeerPath(1, _peer);
    final checked = expectLater(
      reset,
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('nicht bestätigt'),
        ),
      ),
    );
    radios[1].resetting!.completeError(
      StateError('MeshCore-Kontaktpfad nicht bestätigt. Kontakt erneut laden.'),
    );
    await checked;
    expect(controller.slots[1].settingsBusy, isFalse);
    expect(radios[1].resets, [_peer.id]);
  });
}
