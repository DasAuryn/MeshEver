import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/bridge/message_bridge.dart';
import 'package:meshever/bridge/bridge_text.dart';
import 'package:meshever/platform/background_execution.dart';
import 'package:meshever/radio/radio_endpoint.dart';

class _BackgroundExecution implements BackgroundExecution {
  final expiration = StreamController<void>.broadcast(sync: true);
  final calls = <String>[];
  Completer<bool>? nextBegin;
  Completer<void>? nextEnd;
  bool allowed = true;
  Object? beginError;
  Object? endError;

  @override
  Stream<void> get expired => expiration.stream;

  @override
  Future<bool> begin() async {
    calls.add('begin');
    final pending = nextBegin;
    nextBegin = null;
    final error = beginError;
    beginError = null;
    if (error != null) throw error;
    return pending == null ? allowed : await pending.future;
  }

  @override
  Future<void> end() async {
    calls.add('end');
    final pending = nextEnd;
    nextEnd = null;
    final error = endError;
    endError = null;
    if (error != null) throw error;
    if (pending != null) await pending.future;
  }
}

class _Radio extends RadioEndpoint {
  _Radio(this.protocol, this.deviceId);

  @override
  final MeshProtocol protocol;
  @override
  String deviceId;
  RadioStatus _status = RadioStatus.ready;
  @override
  RadioStatus get status => _status;
  @override
  String get displayName => deviceId;
  @override
  String? get radioSummary => null;
  @override
  String? get lastError => null;
  @override
  List<RadioChannel> channels = const [
    RadioChannel(
      index: 0,
      name: 'Public',
      privacy: RadioChannelPrivacy.private,
    ),
    RadioChannel(
      index: 1,
      name: 'Private',
      privacy: RadioChannelPrivacy.private,
    ),
  ];
  @override
  List<RadioNode> get nodes => const [];
  final received = StreamController<RadioMessage>.broadcast(sync: true);
  @override
  Stream<RadioMessage> get messages => received.stream;
  @override
  int maxTextBytes = 230;
  final channelLimits = <int, int>{};
  final sent = <({int channel, String text, String? destination})>[];
  Completer<SendReceipt>? nextSend;
  Object? nextError;
  Completer<void>? nextBridgeWriteGate;

  @override
  int maxTextBytesFor({required int channel, String? destination}) =>
      channelLimits[channel] ?? maxTextBytes;

  void setReady(bool ready) {
    _status = ready ? RadioStatus.ready : RadioStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<void> connect(String deviceId, {required String name}) async =>
      setReady(true);

  @override
  Future<void> disconnect() async => setReady(false);

  @override
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  }) async {
    sent.add((channel: channel, text: text, destination: destination));
    final pending = nextSend;
    nextSend = null;
    if (pending != null) return await pending.future;
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
    return const SendReceipt('Accepted locally');
  }

  @override
  Future<SendReceipt> sendBridgedText({
    required int channel,
    required String text,
    required bool Function() isCurrent,
  }) async {
    final gate = nextBridgeWriteGate;
    nextBridgeWriteGate = null;
    if (gate != null) await gate.future;
    if (!isCurrent()) throw StateError('Bridge write cancelled');
    return sendText(channel: channel, text: text);
  }

  @override
  void dispose() {
    unawaited(received.close());
    super.dispose();
  }
}

RadioMessage _message({
  String id = 'packet-1',
  String sender = 'Alice',
  String senderId = 'sender-1',
  int channel = 0,
  String text = 'Hallo Mesh',
  bool isSelf = false,
  bool isDeviceOriginated = false,
  bool isDirect = false,
  bool viaMqtt = false,
}) => RadioMessage(
  id: id,
  sender: sender,
  senderId: senderId,
  channel: channel,
  text: text,
  receivedAt: DateTime.utc(2026, 9, 24),
  isSelf: isSelf,
  isDeviceOriginated: isDeviceOriginated,
  isDirect: isDirect,
  viaMqtt: viaMqtt,
);

void main() {
  late _Radio first;
  late _Radio second;
  late MessageBridge bridge;

  void setup(
    WidgetTester tester, {
    MeshProtocol firstProtocol = MeshProtocol.meshtastic,
    MeshProtocol secondProtocol = MeshProtocol.meshcore,
    int maxQueued = 20,
    int maxDedupe = 1000,
    Duration dedupeTtl = const Duration(minutes: 10),
    Duration wakeBudget = const Duration(seconds: 8),
    Duration Function()? contentionDelay,
    BackgroundExecution backgroundExecution = const NoopBackgroundExecution(),
  }) {
    first = _Radio(firstProtocol, 'DEVICE-A');
    second = _Radio(secondProtocol, 'DEVICE-B');
    bridge = MessageBridge(
      first: first,
      second: second,
      clock: tester.binding.clock.now,
      maxQueued: maxQueued,
      maxDedupe: maxDedupe,
      dedupeTtl: dedupeTtl,
      wakeBudget: wakeBudget,
      contentionDelay: contentionDelay,
      backgroundExecution: backgroundExecution,
    );
    bridge.configure(channelA: 0, channelB: 1);
    bridge.setEnabled(true);
    addTearDown(() {
      bridge.dispose();
      first.dispose();
      second.dispose();
    });
  }

  for (final privacy in [
    RadioChannelPrivacy.public,
    RadioChannelPrivacy.unknown,
  ]) {
    for (final unsafeFirst in [true, false]) {
      testWidgets('rejects $privacy on ${unsafeFirst ? "source" : "target"}', (
        tester,
      ) async {
        setup(tester);
        bridge.setEnabled(false);
        final unsafe = unsafeFirst ? first : second;
        unsafe.channels = [
          RadioChannel(
            index: unsafeFirst ? 0 : 1,
            name: 'Private-sounding name',
            privacy: privacy,
          ),
        ];
        expect(bridge.ready, isFalse);
        expect(
          () => bridge.setEnabled(true),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'private channel requirement',
              contains('privaten Kanal'),
            ),
          ),
        );
        first.received.add(_message());
        second.received.add(_message(channel: 1));
        await tester.pump();
        expect(first.sent, isEmpty);
        expect(second.sent, isEmpty);
      });
    }
  }

  testWidgets(
    'private primary channels are allowed irrespective of their names',
    (tester) async {
      setup(tester);
      bridge.setEnabled(false);
      for (final radio in [first, second]) {
        radio.channels = const [
          RadioChannel(
            index: 0,
            name: 'Public',
            nameKind: RadioChannelNameKind.primary,
            privacy: RadioChannelPrivacy.private,
          ),
        ];
      }
      bridge.configure(channelA: 0, channelB: 0);
      bridge.setEnabled(true);
      first.received.add(_message());
      second.received.add(_message(text: 'Answer'));
      await tester.pump();
      expect(bridge.ready, isTrue);
      expect(first.sent, hasLength(1));
      expect(second.sent, hasLength(1));
    },
  );

  testWidgets(
    'privacy revocation stops queued and adapter-blocked writes permanently',
    (tester) async {
      setup(tester);
      final gate = second.nextBridgeWriteGate = Completer<void>();
      first.received.add(_message());
      first.received.add(_message(id: 'queued', text: 'Later message'));
      second.channels = const [
        RadioChannel(
          index: 1,
          name: 'Still named Private',
          privacy: RadioChannelPrivacy.public,
        ),
      ];
      second.setReady(true);
      expect(bridge.enabled, isFalse);
      expect(bridge.blockedReason, contains('öffentlich oder ungeprüft'));
      gate.complete();
      await tester.pump(const Duration(seconds: 5));
      expect(second.sent, isEmpty);
      expect(bridge.forwardedAtoB, 0);
      second.channels = const [
        RadioChannel(
          index: 1,
          name: 'New private key',
          privacy: RadioChannelPrivacy.private,
        ),
      ];
      second.setReady(true);
      first.received.add(_message(id: 'after-private-return'));
      await tester.pump();
      expect(bridge.ready, isTrue);
      expect(bridge.enabled, isFalse);
      expect(second.sent, isEmpty);
    },
  );

  testWidgets(
    'temporary reconnect waits, then unverified privacy halts the bridge',
    (tester) async {
      setup(tester);
      second.setReady(false);
      second.channels = const [];
      second.setReady(false);
      expect(bridge.enabled, isTrue);
      second.channels = const [RadioChannel(index: 1, name: 'Saved channel')];
      second.setReady(true);
      expect(bridge.enabled, isFalse);
      expect(bridge.ready, isFalse);
      expect(bridge.blockedReason, contains('ungeprüft'));
    },
  );

  for (final protocols in [
    (MeshProtocol.meshtastic, MeshProtocol.meshcore),
    (MeshProtocol.meshtastic, MeshProtocol.meshtastic),
    (MeshProtocol.meshcore, MeshProtocol.meshcore),
  ]) {
    testWidgets('bridges ${protocols.$1.name}/${protocols.$2.name} both ways', (
      tester,
    ) async {
      setup(tester, firstProtocol: protocols.$1, secondProtocol: protocols.$2);
      first.received.add(_message());
      second.received.add(_message(channel: 1, text: 'Antwort'));
      await tester.pump();

      expect(second.sent.single.channel, 1);
      expect(
        second.sent.single.text,
        protocols.$1 == MeshProtocol.meshtastic &&
                protocols.$2 == MeshProtocol.meshtastic
            ? 'Hallo Mesh'
            : '[${protocols.$1.shortName}:Alice] Hallo Mesh',
      );
      expect(first.sent.single.channel, 0);
      expect(
        first.sent.single.text,
        protocols.$1 == MeshProtocol.meshtastic &&
                protocols.$2 == MeshProtocol.meshtastic
            ? 'Antwort'
            : '[${protocols.$2.shortName}:Alice] Antwort',
      );
      expect(first.sent.single.destination, isNull);
      expect(second.sent.single.destination, isNull);
      expect(bridge.forwardedAtoB, 1);
      expect(bridge.forwardedBtoA, 1);
      expect(
        bridge.events.every(
          (event) => event.status == BridgeEventStatus.forwarded,
        ),
        isTrue,
      );
      expect(bridge.events.first.detail, 'An Zielgerät übergeben.');
    });
  }

  for (final protocols in [
    (MeshProtocol.meshcore, MeshProtocol.meshtastic),
    (MeshProtocol.meshcore, MeshProtocol.meshcore),
    (MeshProtocol.meshtastic, MeshProtocol.meshtastic),
  ]) {
    testWidgets(
      'overheard first relay cancels the competing phone for $protocols',
      (tester) async {
        setup(
          tester,
          firstProtocol: protocols.$1,
          secondProtocol: protocols.$2,
          contentionDelay: () => const Duration(seconds: 1),
        );
        final otherSource = _Radio(protocols.$1, 'OTHER-SOURCE');
        final otherTarget = _Radio(protocols.$2, 'OTHER-TARGET');
        final otherBridge = MessageBridge(
          first: otherSource,
          second: otherTarget,
          clock: tester.binding.clock.now,
          contentionDelay: () => const Duration(seconds: 2),
        )..configure(channelA: 0, channelB: 1);
        otherBridge.setEnabled(true);
        addTearDown(() {
          otherBridge.dispose();
          otherSource.dispose();
          otherTarget.dispose();
        });
        first.received.add(_message());
        otherSource.received.add(
          _message(sender: 'Different local contact name'),
        );
        await tester.pump(const Duration(milliseconds: 999));
        expect(second.sent, isEmpty);
        expect(otherTarget.sent, isEmpty);
        await tester.pump(const Duration(milliseconds: 1));
        expect(second.sent, hasLength(1));
        otherTarget.received.add(
          _message(
            id: 'other-radio-relay',
            channel: 1,
            text: second.sent.single.text,
          ),
        );
        await tester.pump(const Duration(seconds: 4));
        expect(otherTarget.sent, isEmpty);
        expect(otherSource.sent, isEmpty);
        expect(second.sent, hasLength(1));
        expect(
          otherBridge.events.any(
            (event) =>
                event.detail?.startsWith('Andere Bridge bereits gehört') ==
                true,
          ),
          isTrue,
        );
      },
    );
  }

  testWidgets(
    'overhearing is scoped to destination, channel, origin and body',
    (tester) async {
      setup(tester, contentionDelay: () => const Duration(seconds: 1));
      first.received.add(_message());
      first.received.add(_message(id: 'source-side', text: '[MT] Hallo Mesh'));
      second.received.add(
        _message(id: 'wrong-channel', channel: 0, text: '[MT] Hallo Mesh'),
      );
      second.received.add(
        _message(id: 'wrong-origin', channel: 1, text: '[MC] Hallo Mesh'),
      );
      second.received.add(
        _message(id: 'wrong-body', channel: 1, text: '[MT] Hallo Mesh!'),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(second.sent.single.text, '[MT:Alice] Hallo Mesh');
      expect(first.sent, isEmpty);
      expect(bridge.forwardedAtoB, 1);
    },
  );

  for (final marker in [
    '[MT:Different sender] Hallo Mesh',
    'Relay radio: [MT:Renamed contact] Hallo Mesh',
    '[MT] Hallo Mesh',
    '[MeshEver MT:Legacy name] Hallo Mesh',
  ]) {
    testWidgets('overheard sender variants cancel the same body: $marker', (
      tester,
    ) async {
      setup(tester, contentionDelay: () => const Duration(seconds: 1));
      first.received.add(_message(sender: 'Anna'));
      second.received.add(_message(id: 'relay', channel: 1, text: marker));
      await tester.pump(const Duration(seconds: 2));
      expect(second.sent, isEmpty);
      expect(first.sent, isEmpty);
      expect(
        bridge.events.any(
          (event) =>
              event.detail?.startsWith('Andere Bridge bereits gehört') == true,
        ),
        isTrue,
      );
    });
  }

  testWidgets(
    'an earlier observed relay suppresses a late original for 30 seconds',
    (tester) async {
      setup(tester, contentionDelay: () => const Duration(seconds: 1));
      second.received.add(
        _message(id: 'overheard', channel: 1, text: '[MT] Hallo Mesh'),
      );
      first.received.add(_message());
      await tester.pump(const Duration(seconds: 2));
      expect(second.sent, isEmpty);
      await tester.pump(const Duration(seconds: 28));
      first.received.add(_message(id: 'new-after-window'));
      await tester.pump(const Duration(seconds: 1));
      expect(second.sent.single.text, '[MT:Alice] Hallo Mesh');
    },
  );

  testWidgets(
    'overheard copy invalidates a blocked adapter write before GATT',
    (tester) async {
      setup(tester);
      final gate = second.nextBridgeWriteGate = Completer<void>();
      final transmissions = <BridgeTransmission>[];
      final subscription = bridge.transmissions.listen(transmissions.add);
      addTearDown(subscription.cancel);
      first.received.add(_message());
      await tester.pump();
      expect(second.sent, isEmpty);
      second.received.add(
        _message(id: 'external-copy', channel: 1, text: '[MT] Hallo Mesh'),
      );
      gate.complete();
      await tester.pump();
      expect(second.sent, isEmpty);
      expect(bridge.forwardedAtoB, 0);
      expect(transmissions.map((item) => item.status), [
        BridgeTransmissionStatus.sending,
        BridgeTransmissionStatus.failed,
      ]);
      expect(
        transmissions.last.detail,
        startsWith('Andere Bridge bereits gehört'),
      );
      expect(transmissions.first.replacedByRelay, isFalse);
      expect(transmissions.last.replacedByRelay, isTrue);
    },
  );

  testWidgets(
    'overhearing cannot cancel a write already handed to the adapter',
    (tester) async {
      setup(tester);
      final receipt = second.nextSend = Completer<SendReceipt>();
      final transmissions = <BridgeTransmission>[];
      final subscription = bridge.transmissions.listen(transmissions.add);
      addTearDown(subscription.cancel);
      first.received.add(_message());
      await tester.pump();
      expect(second.sent, hasLength(1));
      second.received.add(
        _message(id: 'external-copy', channel: 1, text: '[MT] Hallo Mesh'),
      );
      receipt.complete(const SendReceipt('Accepted'));
      await tester.pump();
      expect(bridge.forwardedAtoB, 1);
      expect(transmissions.map((item) => item.status), [
        BridgeTransmissionStatus.sending,
        BridgeTransmissionStatus.handedOff,
      ]);
    },
  );

  testWidgets(
    'contention wait cannot outlive a denied background wake budget',
    (tester) async {
      final execution = _BackgroundExecution()..allowed = false;
      addTearDown(execution.expiration.close);
      setup(
        tester,
        contentionDelay: () => const Duration(seconds: 1),
        wakeBudget: const Duration(milliseconds: 500),
        backgroundExecution: execution,
      );
      bridge.setForeground(false);
      first.received.add(_message());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 2));
      expect(second.sent, isEmpty);
      expect(
        bridge.events.single.detail,
        startsWith('Bluetooth-Wachzeit abgelaufen'),
      );
    },
  );

  testWidgets(
    'overheard rate-limited copy leaves other queued traffic intact',
    (tester) async {
      setup(tester);
      first.received.add(_message(text: 'First'));
      await tester.pump();
      first.received.add(_message(id: 'cancel', text: 'Second'));
      first.received.add(_message(id: 'keep', text: 'Third'));
      second.received.add(
        _message(
          id: 'external-copy',
          channel: 1,
          text: 'Other radio: [MT] Second',
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(second.sent.map((item) => item.text), [
        '[MT:Alice] First',
        '[MT:Alice] Third',
      ]);
    },
  );

  testWidgets(
    'two independent phones may forward twice but never bounce marked copies',
    (tester) async {
      setup(
        tester,
        firstProtocol: MeshProtocol.meshcore,
        secondProtocol: MeshProtocol.meshtastic,
      );
      final otherCore = _Radio(MeshProtocol.meshcore, 'OTHER-CORE');
      final otherMt = _Radio(MeshProtocol.meshtastic, 'OTHER-MT');
      final otherBridge = MessageBridge(
        first: otherCore,
        second: otherMt,
        clock: tester.binding.clock.now,
      )..configure(channelA: 0, channelB: 1);
      otherBridge.setEnabled(true);
      addTearDown(() {
        otherBridge.dispose();
        otherCore.dispose();
        otherMt.dispose();
      });

      // Both phones receive the same original MeshCore transmission before
      // either can hear the other phone's Meshtastic transmission.
      first.received.add(_message());
      otherCore.received.add(_message());
      await tester.pump();
      expect(second.sent, hasLength(1));
      expect(otherMt.sent, hasLength(1));
      expect(second.sent.single.text, otherMt.sent.single.text);

      for (final receiver in [second, otherMt]) {
        for (final (index, sender) in [second, otherMt].indexed) {
          receiver.received.add(
            _message(
              id: 'distinct-radio-packet-$index',
              channel: 1,
              senderId: sender.deviceId,
              text: sender.sent.single.text,
            ),
          );
        }
      }
      // MeshCore prepends the sending radio's name; a marker is still caught.
      first.received.add(
        _message(
          id: 'prefix-echo',
          text: 'Other radio: [MeshEver MT:Alice] Hallo Mesh',
        ),
      );
      await tester.pump(const Duration(seconds: 10));
      expect(first.sent, isEmpty);
      expect(otherCore.sent, isEmpty);
      expect(second.sent, hasLength(1));
      expect(otherMt.sent, hasLength(1));
    },
  );

  testWidgets(
    'requires valid channels and distinct connected physical devices',
    (tester) async {
      setup(tester);
      bridge.setEnabled(false);
      bridge.configure(channelA: 5, channelB: 1);
      expect(bridge.ready, isFalse);
      expect(() => bridge.setEnabled(true), throwsStateError);
      bridge.configure(channelA: 0, channelB: 1);
      second.setReady(false);
      expect(() => bridge.setEnabled(true), throwsStateError);
      second.setReady(true);
      bridge.setEnabled(true);
      expect(
        () => bridge.configure(channelA: 1, channelB: 0),
        throwsStateError,
      );

      final duplicate = _Radio(MeshProtocol.meshcore, 'device-a');
      bridge.attach(first, duplicate);
      bridge.configure(channelA: 0, channelB: 1);
      expect(bridge.ready, isFalse);
      expect(() => bridge.setEnabled(true), throwsStateError);
      bridge.attach(first, second);
      duplicate.dispose();
    },
  );

  testWidgets('ignores local, direct, MQTT, other-channel and empty messages', (
    tester,
  ) async {
    setup(tester);
    for (final message in [
      _message(isSelf: true),
      _message(isDirect: true),
      _message(viaMqtt: true),
      _message(channel: 1),
      _message(text: ' \n '),
    ]) {
      first.received.add(message);
    }
    await tester.pump();
    expect(second.sent, isEmpty);
    first.received.add(_message());
    await tester.pump();
    expect(second.sent, hasLength(1));
  });

  for (final fromFirst in [true, false]) {
    for (final targetProtocol in MeshProtocol.values) {
      testWidgets(
        'bridges device-composed Meshtastic text to $targetProtocol from ${fromFirst ? "first" : "second"} endpoint',
        (tester) async {
          setup(
            tester,
            firstProtocol: fromFirst ? MeshProtocol.meshtastic : targetProtocol,
            secondProtocol: fromFirst
                ? targetProtocol
                : MeshProtocol.meshtastic,
          );
          final source = fromFirst ? first : second;
          final target = fromFirst ? second : first;
          final message = _message(
            isSelf: true,
            isDeviceOriginated: true,
            channel: fromFirst ? 0 : 1,
            text: 'Sent from keyboard',
          );
          source.received.add(message);
          source.received.add(message);
          await tester.pump();

          expect(target.sent.single.channel, fromFirst ? 1 : 0);
          expect(target.sent.single.text, contains('Sent from keyboard'));
          expect(source.sent, isEmpty);
          expect(bridge.dropped, 1);

          for (final excluded in [
            _message(id: 'app-echo', isSelf: true, channel: message.channel),
            _message(
              id: 'device-dm',
              isSelf: true,
              isDeviceOriginated: true,
              isDirect: true,
              channel: message.channel,
            ),
            _message(
              id: 'device-mqtt',
              isSelf: true,
              isDeviceOriginated: true,
              viaMqtt: true,
              channel: message.channel,
            ),
          ]) {
            source.received.add(excluded);
          }
          await tester.pump(const Duration(seconds: 3));
          expect(target.sent, hasLength(1));
        },
      );
    }
  }

  testWidgets('rejects bridge echoes even after a firmware sender prefix', (
    tester,
  ) async {
    setup(tester);
    first.received.add(_message());
    await tester.pump();
    second.received.add(_message(channel: 1, text: second.sent.single.text));
    second.received.add(
      _message(
        id: 'echo2',
        channel: 1,
        text: 'Radio: [meshever MT:Alice] Hallo',
      ),
    );
    await tester.pump();
    expect(first.sent, isEmpty);
    expect(bridge.dropped, 2);
  });

  testWidgets(
    'deduplication distinguishes source radios and sender collisions',
    (tester) async {
      setup(tester);
      first.received.add(_message());
      first.received.add(_message());
      first.received.add(_message(senderId: 'sender-2', sender: 'Bob'));
      second.received.add(_message(channel: 1));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(second.sent, hasLength(2));
      expect(first.sent, hasLength(1));
      expect(bridge.dropped, 1);
    },
  );

  testWidgets('deduplication expires after the configured TTL', (tester) async {
    setup(tester, maxDedupe: 2, dedupeTtl: const Duration(seconds: 4));
    for (final id in ['one', 'two', 'three']) {
      first.received.add(_message(id: id));
      await tester.pump(const Duration(seconds: 3));
    }
    first.received.add(_message(id: 'three'));
    expect(bridge.dropped, 1);
    await tester.pump(const Duration(seconds: 2));
    first.received.add(_message(id: 'three'));
    await tester.pump();
    expect(second.sent, hasLength(4));
  });

  testWidgets('pending claims survive local deduplication cache eviction', (
    tester,
  ) async {
    setup(tester, maxDedupe: 2);
    for (final id in ['one', 'two', 'three', 'one']) {
      first.received.add(_message(id: id));
    }
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 3));
    }
    expect(second.sent, hasLength(3));
    expect(bridge.dropped, 1);
  });

  testWidgets('queued sends recheck a changed target length limit', (
    tester,
  ) async {
    setup(tester);
    first.received.add(_message());
    first.received.add(_message(id: 'queued'));
    await tester.pump();
    second.channelLimits[1] = 1;
    await tester.pump(const Duration(seconds: 3));
    expect(second.sent, hasLength(1));
    expect(bridge.dropped, 1);
  });

  testWidgets(
    'stream errors are handled on both endpoints and invalidate queued work',
    (tester) async {
      setup(tester);
      first.received.add(_message());
      await tester.pump();
      first.received.add(_message(id: 'queued'));
      first.received.addError(StateError('receive error A'));
      second.received.addError(StateError('receive error B'));
      await tester.pump(const Duration(seconds: 3));
      expect(second.sent, hasLength(1));
      expect(bridge.dropped, 1);
      first.received.add(_message(id: 'after-error'));
      await tester.pump();
      expect(second.sent, hasLength(2));
    },
  );

  testWidgets(
    'changing physical identity on the same endpoint disables the bridge',
    (tester) async {
      setup(tester);
      first.received.add(_message());
      await tester.pump();
      first.received.add(_message(id: 'queued'));
      first.deviceId = 'DIFFERENT-DEVICE';
      first.setReady(true);
      await tester.pump(const Duration(seconds: 3));
      expect(bridge.enabled, isFalse);
      expect(second.sent, hasLength(1));
      expect(bridge.dropped, 1);
    },
  );

  testWidgets('queue limits and rate limits are independent per destination', (
    tester,
  ) async {
    setup(tester, maxQueued: 2);
    for (var i = 0; i < 4; i++) {
      first.received.add(_message(id: '$i'));
    }
    second.received.add(_message(channel: 1));
    await tester.pump();
    expect(second.sent, hasLength(1));
    expect(first.sent, hasLength(1));
    expect(bridge.dropped, 1);
    await tester.pump(const Duration(milliseconds: 2999));
    expect(second.sent, hasLength(1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(second.sent, hasLength(2));
    await tester.pump(const Duration(seconds: 3));
    expect(second.sent, hasLength(3));
  });

  testWidgets(
    'length checks count UTF-8 and the marker using the target channel limit',
    (tester) async {
      setup(tester);
      const expected = '[MT:Alice] ä';
      second.channelLimits[1] = utf8.encode(expected).length;
      first.received.add(_message(text: 'ä'));
      first.received.add(_message(id: 'too-long', text: 'ää'));
      await tester.pump();
      expect(second.sent.single.text, expected);
      expect(bridge.dropped, 1);
      expect(
        bridge.events.any((event) => event.detail!.contains('zu lang')),
        isTrue,
      );
    },
  );

  testWidgets(
    'wire format carries a bounded sender without altering message text',
    (tester) async {
      setup(tester);
      first.received.add(
        _message(sender: '[A]:\n${'ü' * 80}', text: 'Original\nText'),
      );
      await tester.pump();
      final text = second.sent.single.text;
      expect(text, '[MT:(A): ${'ü' * 13}] Original\nText');
      final parsed = parseBridgeText(text)!;
      expect(parsed.body, 'Original\nText');
      expect(utf8.encode(parsed.sender!).length, lessThanOrEqualTo(32));
    },
  );

  for (final reason in ['disconnect', 'stop']) {
    testWidgets(
      '$reason cancels queued sends and invalidates in-flight completion',
      (tester) async {
        setup(tester);
        final pending = second.nextSend = Completer<SendReceipt>();
        first.received.add(_message());
        first.received.add(_message(id: 'queued'));
        await tester.pump();
        switch (reason) {
          case 'disconnect':
            second.setReady(false);
          case 'stop':
            bridge.setEnabled(false);
        }
        first.received.add(_message(id: 'while-inactive'));
        pending.complete(const SendReceipt('Late success'));
        await tester.pump(const Duration(seconds: 5));
        expect(second.sent, hasLength(1));
        expect(bridge.forwardedAtoB, 0);
        expect(bridge.dropped, 2);
        if (reason != 'stop') expect(bridge.enabled, isTrue);

        bridge.setForeground(true);
        second.setReady(true);
        bridge.setEnabled(true);
        first.received.add(_message(id: 'new-after-resume'));
        await tester.pump();
        expect(second.sent, hasLength(2));
        expect(bridge.forwardedAtoB, 1);
      },
    );
  }

  testWidgets('disconnect also cancels a rate-limit timer without a backlog', (
    tester,
  ) async {
    setup(tester);
    first.received.add(_message());
    await tester.pump();
    first.received.add(_message(id: 'waiting-for-timer'));
    first.setReady(false);
    first.setReady(true);
    await tester.pump(const Duration(seconds: 10));
    expect(second.sent, hasLength(1));
    expect(bridge.enabled, isTrue);
    expect(bridge.dropped, 1);
  });

  testWidgets(
    'endpoint replacement disables bridging and unsubscribes old devices',
    (tester) async {
      setup(tester);
      final pending = second.nextSend = Completer<SendReceipt>();
      first.received.add(_message());
      first.received.add(_message(id: 'queued'));
      await tester.pump();
      final replacement = _Radio(MeshProtocol.meshcore, 'DEVICE-C');
      bridge.attach(replacement, second);
      expect(bridge.enabled, isFalse);
      expect(bridge.channelA, isNull);
      pending.complete(const SendReceipt('Old completion'));
      await tester.pump(const Duration(seconds: 3));
      bridge.configure(channelA: 0, channelB: 1);
      bridge.setEnabled(true);
      first.received.add(_message(id: 'old-source'));
      replacement.received.add(_message(id: 'new-source'));
      await tester.pump();
      expect(second.sent, hasLength(2));
      expect(second.sent.last.text, startsWith('[MC:Alice] '));
      expect(bridge.forwardedAtoB, 1);
      bridge.attach(first, second);
      replacement.dispose();
    },
  );

  testWidgets('failed handoff is recorded once without an automatic retry', (
    tester,
  ) async {
    setup(tester);
    second.nextError = StateError('disconnected while writing');
    first.received.add(_message());
    await tester.pump(const Duration(seconds: 30));
    expect(second.sent, hasLength(1));
    expect(bridge.forwardedAtoB, 0);
    expect(bridge.events.single.status, BridgeEventStatus.failed);
    expect(bridge.dropped, 1);
  });

  testWidgets('event history is bounded and cannot be mutated by callers', (
    tester,
  ) async {
    setup(tester);
    for (var i = 0; i < 110; i++) {
      first.received.add(_message(id: '$i', text: '[MeshEver MT:Alice] $i'));
    }
    expect(bridge.events, hasLength(100));
    expect(bridge.events.first.message, endsWith('109'));
    expect(() => bridge.events.clear(), throwsUnsupportedError);
  });

  testWidgets('both directions and queued sends continue in the background', (
    tester,
  ) async {
    final execution = _BackgroundExecution();
    setup(tester, backgroundExecution: execution);
    final pending = second.nextSend = Completer<SendReceipt>();
    first.received.add(_message());
    first.received.add(_message(id: 'queued'));
    await tester.pump();
    bridge.setForeground(false);
    second.received.add(_message(channel: 1));
    await tester.pump();
    expect(second.sent, hasLength(1));
    expect(first.sent, hasLength(1));
    expect(execution.calls, ['begin']);
    pending.complete(const SendReceipt('Accepted'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(second.sent, hasLength(2));
    expect(bridge.forwardedAtoB, 2);
    expect(bridge.forwardedBtoA, 1);
    expect(bridge.dropped, 0);
    expect(execution.calls, ['begin', 'end']);
  });

  testWidgets('background wake can forward before additional lease returns', (
    tester,
  ) async {
    final execution = _BackgroundExecution();
    final begin = execution.nextBegin = Completer<bool>();
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    first.received.add(_message());
    second.received.add(_message(channel: 1));
    await tester.pump();
    expect(execution.calls, ['begin']);
    expect(first.sent, hasLength(1));
    expect(second.sent, hasLength(1));
    begin.complete(true);
    await tester.pump();
    expect(execution.calls, ['begin', 'end']);
    expect(bridge.forwardedAtoB, 1);
    expect(bridge.forwardedBtoA, 1);
  });

  for (final reason in ['refused', 'throws']) {
    testWidgets('foreground forwarding ignores a $reason optional lease', (
      tester,
    ) async {
      final execution = _BackgroundExecution()..allowed = false;
      if (reason == 'throws') {
        execution.beginError = MissingPluginException('not registered');
      }
      setup(tester, backgroundExecution: execution);
      first.received.add(_message());
      first.received.add(_message(id: 'queued'));
      second.received.add(_message(channel: 1));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(first.sent, hasLength(1));
      expect(second.sent, hasLength(2));
      expect(bridge.dropped, 0);
      expect(execution.calls, isEmpty);
      expect(
        bridge.events.every(
          (event) => event.status == BridgeEventStatus.forwarded,
        ),
        isTrue,
      );
    });
  }

  for (final reason in ['refused', 'missing plugin', 'platform error']) {
    testWidgets(
      'background $reason uses wake budget and expires delayed queue',
      (tester) async {
        final execution = _BackgroundExecution()..allowed = false;
        if (reason == 'missing plugin') {
          execution.beginError = MissingPluginException('not registered');
        } else if (reason == 'platform error') {
          execution.beginError = PlatformException(code: 'native-failure');
        }
        setup(tester, backgroundExecution: execution);
        bridge.setForeground(false);
        for (var i = 0; i < 4; i++) {
          first.received.add(_message(id: '$i'));
        }
        second.received.add(_message(channel: 1));
        await tester.pump();
        expect(first.sent, hasLength(1));
        expect(second.sent, hasLength(1));
        expect(bridge.dropped, 0);
        expect(
          bridge.events.every(
            (event) => event.status == BridgeEventStatus.forwarded,
          ),
          isTrue,
        );
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(seconds: 3));
        expect(second.sent, hasLength(3));
        await tester.pump(const Duration(seconds: 2));
        expect(bridge.dropped, 1);
        expect(
          bridge.events.first.detail,
          contains('Bluetooth-Wachzeit abgelaufen'),
        );
        if (reason == 'missing plugin') {
          expect(
            bridge.events.first.detail,
            contains('App vollständig neu bauen'),
          );
        } else if (reason == 'platform error') {
          expect(bridge.events.first.detail, contains('native-failure'));
        } else {
          expect(
            bridge.events.first.detail,
            contains('keine zusätzliche Hintergrundzeit'),
          );
        }
        await tester.pump(const Duration(minutes: 1));
        expect(second.sent, hasLength(3));
        expect(execution.calls, ['begin']);
        first.received.add(_message(id: 'new-ble-wake'));
        await tester.pump();
        expect(second.sent, hasLength(4));
        expect(execution.calls, ['begin', 'begin']);
      },
    );
  }

  for (final reason in ['stop', 'disconnect', 'device change', 'dispose']) {
    testWidgets('$reason while lease is pending releases it without writing', (
      tester,
    ) async {
      final execution = _BackgroundExecution();
      final begin = execution.nextBegin = Completer<bool>();
      setup(tester, backgroundExecution: execution);
      bridge.setForeground(false);
      final write = second.nextBridgeWriteGate = Completer<void>();
      first.received.add(_message());
      await tester.pump();
      switch (reason) {
        case 'stop':
          bridge.setEnabled(false);
        case 'disconnect':
          first.setReady(false);
        case 'device change':
          first.deviceId = 'NEW-DEVICE';
          first.setReady(true);
        case 'dispose':
          bridge.dispose();
      }
      write.complete();
      begin.complete(true);
      await tester.pump();
      expect(second.sent, isEmpty);
      expect(execution.calls, ['begin', 'end']);
      expect(bridge.forwardedAtoB, 0);
      expect(bridge.dropped, 1);
    });
  }

  testWidgets('background transition bounds an existing foreground queue', (
    tester,
  ) async {
    final execution = _BackgroundExecution()..allowed = false;
    setup(tester, backgroundExecution: execution);
    final write = second.nextBridgeWriteGate = Completer<void>();
    first.received.add(_message());
    first.received.add(_message(id: 'queued-before-background'));
    await tester.pump();
    expect(execution.calls, isEmpty);
    bridge.setForeground(false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    write.complete();
    await tester.pump();
    expect(second.sent, isEmpty);
    expect(bridge.dropped, 2);
    expect(
      bridge.events.first.detail,
      contains('Bluetooth-Wachzeit abgelaufen'),
    );
    expect(execution.calls, ['begin']);
    await tester.pump(const Duration(minutes: 1));
    expect(execution.calls, ['begin']);
  });

  testWidgets('foreground resume removes optional background deadline', (
    tester,
  ) async {
    final execution = _BackgroundExecution()..allowed = false;
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    final write = second.nextBridgeWriteGate = Completer<void>();
    first.received.add(_message());
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    bridge.setForeground(true);
    await tester.pump(const Duration(seconds: 20));
    write.complete();
    await tester.pump();
    expect(second.sent, hasLength(1));
    expect(bridge.forwardedAtoB, 1);
    expect(bridge.dropped, 0);
    expect(execution.calls, ['begin']);
  });

  testWidgets('a fresh BLE callback renews the bounded wake window', (
    tester,
  ) async {
    final execution = _BackgroundExecution()..allowed = false;
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    final write = second.nextBridgeWriteGate = Completer<void>();
    first.received.add(_message());
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    second.received.add(_message(id: 'fresh-wake', channel: 1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    write.complete();
    await tester.pump();
    expect(first.sent, hasLength(1));
    expect(second.sent, hasLength(1));
    expect(bridge.dropped, 0);
    expect(execution.calls, ['begin']);
  });

  testWidgets('cancelled lease cleanup cannot end a fresh wake window', (
    tester,
  ) async {
    final execution = _BackgroundExecution();
    final begin = execution.nextBegin = Completer<bool>();
    final end = execution.nextEnd = Completer<void>();
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    final write = second.nextBridgeWriteGate = Completer<void>();
    first.received.add(_message());
    await tester.pump();
    bridge.setEnabled(false);
    bridge.setEnabled(true);
    first.received.add(_message(id: 'new-batch'));
    write.complete();
    begin.complete(true);
    await tester.pump();
    expect(execution.calls, ['begin', 'end']);
    expect(second.sent, isEmpty);
    await tester.pump(const Duration(seconds: 3));
    expect(second.sent, hasLength(1));
    end.complete();
    await tester.pump();
    expect(execution.calls, ['begin', 'end']);
    expect(second.sent, hasLength(1));
    expect(bridge.forwardedAtoB, 1);
  });

  testWidgets('expiry invalidates pending writes and queues without retry', (
    tester,
  ) async {
    final execution = _BackgroundExecution();
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    final pending = second.nextSend = Completer<SendReceipt>();
    first.received.add(_message());
    first.received.add(_message(id: 'queued'));
    await tester.pump();
    execution.expiration.add(null);
    pending.complete(const SendReceipt('Late success'));
    await tester.pump(const Duration(seconds: 30));
    expect(second.sent, hasLength(1));
    expect(bridge.forwardedAtoB, 0);
    expect(bridge.dropped, 2);
    expect(bridge.events.first.detail, contains('abgelaufen'));
    // The native expiry has already ended this assertion.
    expect(execution.calls, ['begin']);
    expect(bridge.enabled, isTrue);
    first.received.add(_message(id: 'next-wakeup'));
    await tester.pump();
    expect(second.sent, hasLength(2));
    expect(bridge.forwardedAtoB, 1);
    expect(execution.calls, ['begin', 'begin', 'end']);
  });

  testWidgets('expiry during native begin cannot authorize a stale write', (
    tester,
  ) async {
    final execution = _BackgroundExecution();
    final begin = execution.nextBegin = Completer<bool>();
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    final write = second.nextBridgeWriteGate = Completer<void>();
    first.received.add(_message());
    await tester.pump();
    execution.expiration.add(null);
    write.complete();
    begin.complete(true);
    await tester.pump();
    expect(second.sent, isEmpty);
    expect(execution.calls, ['begin', 'end']);
    expect(bridge.dropped, 1);
  });

  testWidgets('rate-limit wait holds lease and a last rejected item ends it', (
    tester,
  ) async {
    final execution = _BackgroundExecution();
    setup(tester, backgroundExecution: execution);
    bridge.setForeground(false);
    first.received.add(_message());
    await tester.pump();
    expect(execution.calls, ['begin', 'end']);
    first.received.add(_message(id: 'waiting'));
    await tester.pump();
    expect(execution.calls, ['begin', 'end', 'begin']);
    second.channelLimits[1] = 1;
    await tester.pump(const Duration(seconds: 3));
    expect(second.sent, hasLength(1));
    expect(execution.calls, ['begin', 'end', 'begin', 'end']);
  });

  testWidgets('restored wake messages use normal filters and deduplication', (
    tester,
  ) async {
    setup(tester);
    bridge.receiveRestored(_message(), fromFirst: true);
    bridge.receiveRestored(_message(), fromFirst: true);
    bridge.receiveRestored(_message(isDirect: true), fromFirst: true);
    bridge.receiveRestored(
      _message(channel: 1, text: 'Reply'),
      fromFirst: false,
    );
    await tester.pump();
    expect(second.sent, hasLength(1));
    expect(first.sent, hasLength(1));
    expect(bridge.dropped, 1);
  });

  testWidgets('transmissions carry target text and update one stable ID', (
    tester,
  ) async {
    setup(tester);
    final transmissions = <BridgeTransmission>[];
    final subscription = bridge.transmissions.listen(transmissions.add);
    addTearDown(subscription.cancel);
    final pending = second.nextSend = Completer<SendReceipt>();
    first.received.add(_message());
    await tester.pump();
    expect(transmissions, hasLength(1));
    final started = transmissions.single;
    expect(started.status, BridgeTransmissionStatus.sending);
    expect(started.targetDeviceId, 'DEVICE-B');
    expect(started.channel, 1);
    expect(started.text, second.sent.single.text);
    pending.complete(const SendReceipt('Accepted'));
    await tester.pump();
    expect(transmissions, hasLength(2));
    expect(transmissions.last.id, started.id);
    expect(transmissions.last.status, BridgeTransmissionStatus.handedOff);
    expect(transmissions.last.detail, 'An Zielgerät übergeben.');
  });

  testWidgets('cancelled transmission fails once against its original device', (
    tester,
  ) async {
    setup(tester);
    final transmissions = <BridgeTransmission>[];
    final subscription = bridge.transmissions.listen(transmissions.add);
    addTearDown(subscription.cancel);
    final pending = second.nextSend = Completer<SendReceipt>();
    first.received.add(_message());
    first.received.add(_message(id: 'queued'));
    await tester.pump();
    second.deviceId = 'REPLACED-DEVICE';
    second.setReady(true);
    pending.complete(const SendReceipt('Old native result'));
    await tester.pump();
    expect(transmissions, hasLength(2));
    expect(transmissions.last.status, BridgeTransmissionStatus.failed);
    expect(transmissions.last.targetDeviceId, 'DEVICE-B');
    expect(transmissions.last.id, transmissions.first.id);
    expect(transmissions.last.detail, contains('nicht bestätigt'));
  });

  testWidgets('native send failure emits one failed chat update', (
    tester,
  ) async {
    setup(tester);
    final transmissions = <BridgeTransmission>[];
    final subscription = bridge.transmissions.listen(transmissions.add);
    addTearDown(subscription.cancel);
    second.nextError = StateError('write rejected');
    first.received.add(_message());
    first.received.add(_message(id: 'oversized', text: 'x' * 500));
    await tester.pump();
    expect(transmissions, hasLength(2));
    expect(transmissions.last.status, BridgeTransmissionStatus.failed);
    expect(transmissions.last.id, transmissions.first.id);
    expect(transmissions.last.detail, contains('write rejected'));
  });
}
