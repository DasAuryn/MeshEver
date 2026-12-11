import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/bridge/bridge_network_guard.dart';
import 'package:meshever/bridge/message_bridge.dart';
import 'package:meshever/platform/background_execution.dart';
import 'package:meshever/radio/radio_endpoint.dart';

class _Radio extends RadioEndpoint {
  _Radio(this.deviceId, {this.protocol = MeshProtocol.meshtastic});
  @override
  final String deviceId;
  @override
  final MeshProtocol protocol;
  @override
  RadioStatus status = RadioStatus.ready;
  @override
  String get displayName => deviceId;
  @override
  String? get lastError => null;
  @override
  String? get radioSummary => null;
  @override
  int maxTextBytes = 230;
  @override
  List<RadioNode> get nodes => const [];
  @override
  List<RadioChannel> get channels => const [
    RadioChannel(
      index: 0,
      name: 'Private',
      privacy: RadioChannelPrivacy.private,
    ),
    RadioChannel(
      index: 1,
      name: 'Other private',
      privacy: RadioChannelPrivacy.private,
    ),
  ];
  final incoming = StreamController<RadioMessage>.broadcast(sync: true);
  @override
  Stream<RadioMessage> get messages => incoming.stream;
  final sent = <({int channel, String text})>[];
  Completer<void>? writeGate;
  Completer<void>? completionGate;
  @override
  Future<void> connect(String deviceId, {required String name}) async {}
  @override
  Future<void> disconnect() async {
    status = RadioStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  }) async {
    sent.add((channel: channel, text: text));
    final completion = completionGate;
    completionGate = null;
    if (completion != null) await completion.future;
    return SendReceipt('Local', messageId: '$deviceId-${sent.length}');
  }

  @override
  Future<SendReceipt> sendBridgedText({
    required int channel,
    required String text,
    required bool Function() isCurrent,
  }) async {
    final gate = writeGate;
    writeGate = null;
    if (gate != null) await gate.future;
    if (!isCurrent()) throw StateError('Bridge-Weiterleitung abgebrochen.');
    return sendText(channel: channel, text: text);
  }

  @override
  void dispose() {
    unawaited(incoming.close());
    super.dispose();
  }
}

class _Native implements BackgroundExecution {
  final expiredEvents = StreamController<void>.broadcast(sync: true);
  final calls = <String>[];
  Completer<bool>? beginGate;
  @override
  Stream<void> get expired => expiredEvents.stream;
  @override
  Future<bool> begin() async {
    calls.add('begin');
    final gate = beginGate;
    beginGate = null;
    return gate == null ? true : gate.future;
  }

  @override
  Future<void> end() async {
    calls.add('end');
  }
}

RadioMessage _message(
  String id, {
  String text = 'Exact body',
  String sender = 'Anna',
  String senderId = '!12345678',
  int channel = 0,
}) => RadioMessage(
  id: id,
  sender: sender,
  senderId: senderId,
  channel: channel,
  text: text,
  receivedAt: DateTime.utc(2026),
);

void main() {
  late BridgeNetworkGuard guard;
  late _Radio a, b, c;
  final bridges = <MessageBridge>[];
  void setup(WidgetTester tester) {
    guard = BridgeNetworkGuard(clock: tester.binding.clock.now);
    a = _Radio('A');
    b = _Radio('B');
    c = _Radio('C');
    addTearDown(() {
      for (final bridge in bridges) {
        bridge.dispose();
      }
      bridges.clear();
      unawaited(guard.dispose());
      for (final radio in [a, b, c]) {
        radio.dispose();
      }
    });
  }

  MessageBridge route(
    WidgetTester tester,
    _Radio first,
    _Radio second, {
    int sourceChannel = 0,
    int targetChannel = 0,
    Duration interval = Duration.zero,
    bool preserve = true,
    BackgroundExecution native = const NoopBackgroundExecution(),
  }) {
    final bridge = MessageBridge(
      first: first,
      second: second,
      networkGuard: guard,
      clock: tester.binding.clock.now,
      minInterval: interval,
      preserveMeshtasticText: preserve,
      backgroundExecution: native,
    )..configure(channelA: sourceChannel, channelB: targetChannel);
    bridge.setEnabled(true);
    bridges.add(bridge);
    return bridge;
  }

  testWidgets(
    'triangle fans out once and rejects changed-ID marker-free returns',
    (tester) async {
      setup(tester);
      route(tester, a, b);
      route(tester, a, c);
      route(tester, b, c);
      a.incoming.add(_message('original', text: '  Grüße\nexact 🙂  '));
      await tester.pump();
      expect(b.sent.single.text, '  Grüße\nexact 🙂  ');
      expect(c.sent.single.text, b.sent.single.text);
      b.incoming.add(
        _message('b-copy', senderId: '!bbbbbbbb', text: b.sent.single.text),
      );
      c.incoming.add(
        _message('c-copy', senderId: '!cccccccc', text: c.sent.single.text),
      );
      a.incoming.add(
        _message('returned', senderId: '!bbbbbbbb', text: b.sent.single.text),
      );
      await tester.pump(const Duration(seconds: 20));
      expect(a.sent, isEmpty);
      expect(b.sent, hasLength(1));
      expect(c.sent, hasLength(1));
    },
  );

  testWidgets(
    'same MT original heard by two sources reserves a target only once',
    (tester) async {
      setup(tester);
      route(tester, a, c);
      route(tester, b, c);
      a.incoming.add(_message('same-id'));
      b.incoming.add(_message('same-id', sender: 'Different contact label'));
      await tester.pump();
      expect(c.sent, hasLength(1));
    },
  );

  testWidgets(
    'packet already heard on a pending destination cancels that write but allows fanout',
    (tester) async {
      setup(tester);
      route(tester, a, b);
      route(tester, b, c);
      a.incoming.add(_message('same-id'));
      b.incoming.add(_message('same-id'));
      await tester.pump();
      expect(b.sent, isEmpty);
      expect(c.sent, hasLength(1));
      expect(a.sent, isEmpty);
    },
  );

  testWidgets(
    'equal bodies and packet IDs on separate destination channels stay separate',
    (tester) async {
      setup(tester);
      route(tester, a, c);
      route(tester, b, c, sourceChannel: 1, targetChannel: 1);
      a.incoming.add(_message('original'));
      await tester.pump();
      b.incoming.add(_message('original', channel: 1));
      await tester.pump();
      expect(c.sent.map((entry) => entry.channel), [0, 1]);
    },
  );

  testWidgets(
    'body suppression expires but the same original stays deduplicated',
    (tester) async {
      setup(tester);
      route(tester, a, b);
      a.incoming.add(_message('first'));
      await tester.pump();
      a.incoming.add(_message('intentional-second'));
      await tester.pump(const Duration(seconds: 30));
      expect(b.sent, hasLength(1));
      a.incoming.add(_message('third'));
      await tester.pump();
      expect(b.sent, hasLength(2));
      await tester.pump(const Duration(seconds: 30));
      a.incoming.add(_message('first'));
      await tester.pump();
      expect(b.sent, hasLength(2));
    },
  );

  testWidgets(
    'two routes share completion-based target spacing and unique event IDs',
    (tester) async {
      setup(tester);
      final events = <BridgeTransmission>[];
      final ac = route(tester, a, c, interval: const Duration(seconds: 3));
      final bc = route(tester, b, c, interval: const Duration(seconds: 3));
      final subA = ac.transmissions.listen(events.add),
          subB = bc.transmissions.listen(events.add);
      addTearDown(subA.cancel);
      addTearDown(subB.cancel);
      final gate = c.completionGate = Completer<void>();
      a.incoming.add(_message('one', text: 'One'));
      b.incoming.add(_message('two', text: 'Two'));
      await tester.pump(const Duration(seconds: 20));
      expect(c.sent, hasLength(1));
      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2999));
      expect(c.sent, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(c.sent.map((entry) => entry.text), ['One', 'Two']);
      expect(
        events
            .where((event) => event.status == BridgeTransmissionStatus.sending)
            .map((event) => event.id)
            .toSet(),
        hasLength(2),
      );
    },
  );

  for (final disconnect in [false, true]) {
    testWidgets(
      'shared target queue rechecks ${disconnect ? "disconnect" : "stop"} before BLE',
      (tester) async {
        setup(tester);
        route(tester, a, c, interval: const Duration(seconds: 3));
        final bc = route(tester, b, c, interval: const Duration(seconds: 3));
        final gate = c.completionGate = Completer<void>();
        a.incoming.add(_message('one', text: 'One'));
        b.incoming.add(_message('two', text: 'Two'));
        await tester.pump();
        if (disconnect) {
          await b.disconnect();
        } else {
          bc.setEnabled(false);
        }
        gate.complete();
        await tester.pump(const Duration(seconds: 10));
        expect(c.sent.map((entry) => entry.text), ['One']);
      },
    );
  }

  testWidgets(
    'raw reception invalidates an adapter-blocked duplicate before BLE',
    (tester) async {
      setup(tester);
      route(tester, a, b);
      final gate = b.writeGate = Completer<void>();
      a.incoming.add(_message('one'));
      await tester.pump();
      b.incoming.add(_message('other-phone-copy', senderId: '!bbbbbbbb'));
      gate.complete();
      await tester.pump();
      expect(a.sent, isEmpty);
      expect(b.sent, isEmpty);
    },
  );

  testWidgets(
    'preserving MT text is explicit and byte checks include the actual wire format',
    (tester) async {
      setup(tester);
      b.maxTextBytes = 4;
      route(tester, a, b);
      route(tester, a, c, preserve: false);
      a.incoming.add(_message('one', text: 'äö'));
      await tester.pump();
      expect(b.sent.single.text, 'äö');
      expect(c.sent.single.text, '[MT:Anna] äö');
      a.incoming.add(_message('two', text: 'äöx'));
      await tester.pump();
      expect(b.sent, hasLength(1));
    },
  );

  testWidgets(
    'a completed route cannot end the native lease of another route',
    (tester) async {
      setup(tester);
      final native = _Native();
      addTearDown(() => unawaited(native.expiredEvents.close()));
      final ab = route(tester, a, b, native: native),
          ac = route(tester, a, c, native: native);
      ab.setForeground(false);
      ac.setForeground(false);
      final gate = c.completionGate = Completer<void>();
      a.incoming.add(_message('one'));
      await tester.pump();
      expect(b.sent, hasLength(1));
      expect(c.sent, hasLength(1));
      expect(native.calls, ['begin']);
      gate.complete();
      await tester.pump();
      expect(native.calls, ['begin', 'end']);
    },
  );

  testWidgets(
    'native expiration invalidates all three clients and fresh work gets a new lease',
    (tester) async {
      setup(tester);
      final native = _Native();
      addTearDown(() => unawaited(native.expiredEvents.close()));
      for (final pair in [(a, b), (a, c), (b, c)]) {
        route(tester, pair.$1, pair.$2, native: native).setForeground(false);
      }
      final bGate = b.writeGate = Completer<void>(),
          cGate = c.writeGate = Completer<void>();
      a.incoming.add(_message('one'));
      await tester.pump();
      native.expiredEvents.add(null);
      bGate.complete();
      cGate.complete();
      await tester.pump();
      expect(b.sent, isEmpty);
      expect(c.sent, isEmpty);
      a.incoming.add(_message('fresh', text: 'Fresh'));
      await tester.pump();
      expect(b.sent, hasLength(1));
      expect(c.sent, hasLength(1));
      expect(native.calls, ['begin', 'begin', 'end']);
    },
  );
  testWidgets('MeshCore origin is not confused with equal-body MT traffic', (
    tester,
  ) async {
    setup(tester);
    final mc = _Radio('MC', protocol: MeshProtocol.meshcore);
    addTearDown(mc.dispose);
    route(tester, a, c);
    route(tester, mc, c);
    a.incoming.add(_message('mt-packet'));
    await tester.pump();
    mc.incoming.add(_message('mc-packet'));
    await tester.pump();
    expect(c.sent.map((entry) => entry.text), [
      'Exact body',
      '[MC:Anna] Exact body',
    ]);
  });

  testWidgets(
    'cancelling one pending native begin preserves another route lease',
    (tester) async {
      setup(tester);
      final native = _Native();
      addTearDown(() => unawaited(native.expiredEvents.close()));
      final begin = native.beginGate = Completer<bool>();
      final ab = route(tester, a, b, native: native);
      final ac = route(tester, a, c, native: native);
      ab.setForeground(false);
      ac.setForeground(false);
      final bGate = b.writeGate = Completer<void>();
      final cGate = c.writeGate = Completer<void>();
      a.incoming.add(_message('original'));
      await tester.pump();
      ab.setEnabled(false);
      begin.complete(true);
      bGate.complete();
      await tester.pump();
      expect(native.calls, ['begin']);
      expect(b.sent, isEmpty);
      cGate.complete();
      await tester.pump();
      expect(c.sent, hasLength(1));
      expect(native.calls, ['begin', 'end']);
    },
  );
}
