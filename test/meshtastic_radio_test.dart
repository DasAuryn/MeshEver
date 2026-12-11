import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/bridge/message_bridge.dart';
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/config.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/portnums.pbenum.dart' as pb;
import 'package:meshever/radio/meshtastic_radio.dart';
import 'package:meshever/radio/meshtastic_session.dart';
import 'package:meshever/radio/meshtastic_transport.dart';
import 'package:meshever/radio/radio_endpoint.dart';

void main() {
  test(
    'native replies encode reply_id and preserve payload and packet identity',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      await radio.connect('radio', name: 'Radio');
      final receipt = await radio.sendReply(
        channel: 0,
        text: 'Answer 🌍',
        quotedSender: 'Anna',
        quotedText: 'Question',
        replyId: 1234,
      );
      final packet = link.commands.last.packet;
      expect(packet.decoded.replyId, 1234);
      expect(utf8.decode(packet.decoded.payload), 'Answer 🌍');
      expect(packet.wantAck, isTrue);
      expect(receipt.radioMessageId, packet.id);
      expect(receipt.messageId, '42:${packet.id}');

      final session = MeshtasticSession(1);
      final received = _text(from: 7, text: 'Follow-up');
      received.packet.id = 4567;
      received.packet.decoded.replyId = packet.id;
      final parsed = session.accept(received)!;
      expect(parsed.radioMessageId, 4567);
      expect(parsed.replyId, packet.id);
      expect(parsed.text, 'Follow-up');

      final before = link.commands.length;
      await expectLater(
        radio.sendReply(
          channel: 0,
          text: 'x' * (radio.maxTextBytes - 4),
          quotedSender: 'Anna',
          quotedText: 'Question',
          replyId: 1234,
        ),
        throwsArgumentError,
      );
      expect(link.commands.length, before);
      radio.dispose();
    },
  );

  test(
    'replying to older history without packet id uses an interoperable quote',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      await radio.connect('radio', name: 'Radio');
      await radio.sendReply(
        channel: 0,
        text: 'Answer',
        quotedSender: 'Anna',
        quotedText: 'Old message',
      );
      final packet = link.commands.last.packet;
      expect(packet.decoded.hasReplyId(), isFalse);
      expect(
        utf8.decode(packet.decoded.payload),
        quotedReplyText('Anna', 'Old message', 'Answer'),
      );
      radio.dispose();
    },
  );

  test(
    'background reception uses notifications without polling and drains on resume',
    () {
      fakeAsync((async) {
        final link = _FakeTransport(42);
        final radio = MeshtasticRadio(transportFactory: () => link);
        final messages = <RadioMessage>[];
        radio.messages.listen(messages.add);
        unawaited(radio.reconnect('a', name: 'A'));
        async.flushMicrotasks();
        expect(radio.isReady, isTrue);
        expect(link.openPersistent, isTrue);
        radio.setAppBackground(true);
        final initialReads = link.readCalls;
        async.elapse(const Duration(minutes: 10));
        expect(link.readCalls, initialReads);
        link.enqueue(_text(from: 7, text: 'Background notify'));
        async.flushMicrotasks();
        expect(messages.single.text, 'Background notify');
        // A missed notification is recovered immediately on returning to the
        // foreground, before the periodic fallback gets another turn.
        link.queue.add(_text(from: 8, text: 'Missed notify').writeToBuffer());
        radio.setAppBackground(false);
        async.flushMicrotasks();
        expect(messages.last.text, 'Missed notify');
        final resumedReads = link.readCalls;
        async.elapse(const Duration(seconds: 2));
        expect(link.readCalls, greaterThan(resumedReads));
        radio.dispose();
        async.flushMicrotasks();
      });
    },
  );

  test('configuration requires the requested nonce and keeps LoRa section', () {
    final session = MeshtasticSession(91);
    session.accept(pb.FromRadio(configCompleteId: 90));
    expect(session.configurationComplete, isFalse);
    session.accept(
      pb.FromRadio(
        config: pb.Config(
          lora: pb.Config_LoRaConfig(
            usePreset: true,
            modemPreset: pb.Config_LoRaConfig_ModemPreset.MEDIUM_FAST,
            region: pb.Config_LoRaConfig_RegionCode.EU_868,
          ),
        ),
      ),
    );
    session.accept(
      pb.FromRadio(config: pb.Config(device: pb.Config_DeviceConfig())),
    );
    session.accept(pb.FromRadio(configCompleteId: 91));
    expect(session.configurationComplete, isTrue);
    expect(session.summary, 'EU_868 · MEDIUM FAST');
  });

  test(
    'session parses channel and direct messages without rewriting content',
    () {
      final session = MeshtasticSession(1);
      session.accept(pb.FromRadio(myInfo: pb.MyNodeInfo(myNodeNum: 42)));
      session.accept(
        pb.FromRadio(
          nodeInfo: pb.NodeInfo(
            num: 7,
            user: pb.User(longName: 'Sender', shortName: 'S'),
          ),
        ),
      );
      final broadcast = session.accept(_text(from: 7, text: 'Grüße 🌍'))!;
      expect(broadcast.sender, 'Sender');
      expect(broadcast.text, 'Grüße 🌍');
      expect(broadcast.isDirect, isFalse);
      final direct = session.accept(_text(from: 7, to: 42, mqtt: true))!;
      expect(direct.isDirect, isTrue);
      expect(direct.recipientId, '!0000002a');
      expect(direct.viaMqtt, isTrue);
      final deviceMessage = session.accept(_text(from: 42))!;
      expect(deviceMessage.isSelf, isTrue);
      expect(deviceMessage.isDeviceOriginated, isTrue);
      expect(broadcast.isDeviceOriginated, isFalse);
      final appEcho = session.accept(_text(from: 42), isAppEcho: true)!;
      expect(appEcho.isSelf, isTrue);
      expect(appEcho.isDeviceOriginated, isFalse);
    },
  );

  test(
    'device keyboard text bridges once without returning app echoes',
    () async {
      final firstLink = _FakeTransport(42);
      final secondLink = _FakeTransport(43);
      final first = MeshtasticRadio(transportFactory: () => firstLink);
      final second = MeshtasticRadio(transportFactory: () => secondLink);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await first.connect('a', name: 'A');
      await second.connect('b', name: 'B');
      for (final link in [firstLink, secondLink]) {
        link.enqueue(
          pb.FromRadio(
            channel: pb.Channel(
              index: 0,
              role: pb.Channel_Role.PRIMARY,
              settings: pb.ChannelSettings(psk: List.filled(32, 42)),
            ),
          ),
        );
      }
      await Future<void>.delayed(Duration.zero);
      final bridge = MessageBridge(
        first: first,
        second: second,
        preserveMeshtasticText: true,
      );
      addTearDown(bridge.dispose);
      bridge.configure(channelA: 0, channelB: 0);
      bridge.setEnabled(true);

      final hardwareText = _text(from: 42, text: 'Sent from keyboard\u0007');
      firstLink.enqueue(hardwareText);
      firstLink.enqueue(hardwareText);
      await Future<void>.delayed(Duration.zero);
      final forwarded = secondLink.commands.where((c) => c.hasPacket()).single;
      expect(
        utf8.decode(forwarded.packet.decoded.payload),
        'Sent from keyboard\u0007',
      );
      expect(bridge.forwardedAtoB, 1);

      // A marker-free forwarded text must still be recognized as an app echo.
      secondLink.enqueue(pb.FromRadio(packet: forwarded.packet));
      final gate = Completer<void>();
      firstLink.sendGate = gate.future;
      final sending = first.sendText(channel: 0, text: 'Sent from app');
      await Future<void>.delayed(Duration.zero);
      final appSend = firstLink.commands.last.packet;
      firstLink.enqueue(pb.FromRadio(packet: appSend));
      await Future<void>.delayed(Duration.zero);
      expect(bridge.forwardedBtoA, 0);
      expect(secondLink.commands.where((c) => c.hasPacket()), hasLength(1));
      gate.complete();
      await sending;
    },
  );

  test(
    'app echo identities survive ACK cache eviction and reconnect, scoped to device',
    () async {
      final links = [
        _FakeTransport(42),
        _FakeTransport(42),
        _FakeTransport(42),
      ];
      var nextLink = 0;
      final radio = MeshtasticRadio(transportFactory: () => links[nextLink++]);
      addTearDown(radio.dispose);
      final received = <RadioMessage>[];
      final sub = radio.messages.listen(received.add);
      addTearDown(sub.cancel);
      await radio.connect('a', name: 'A');
      await radio.sendText(channel: 0, text: 'Old app message');
      final oldPacket = links.first.commands.last.packet;
      for (var i = 0; i < 128; i++) {
        await radio.sendText(channel: 0, text: 'App message $i');
      }
      links.first.enqueue(pb.FromRadio(packet: oldPacket));
      await Future<void>.delayed(Duration.zero);
      expect(received.single.isDeviceOriginated, isFalse);

      await radio.disconnect();
      await radio.connect('a', name: 'A');
      links[1].enqueue(pb.FromRadio(packet: oldPacket));
      await Future<void>.delayed(Duration.zero);
      expect(received.last.isSelf, isTrue);
      expect(received.last.isDeviceOriginated, isFalse);

      await radio.disconnect();
      await radio.connect('b', name: 'B');
      links[2].enqueue(pb.FromRadio(packet: oldPacket));
      await Future<void>.delayed(Duration.zero);
      expect(received.last.isSelf, isTrue);
      expect(received.last.isDeviceOriginated, isTrue);
    },
  );

  test('canned message bells are preserved for local and remote senders', () {
    final session = MeshtasticSession(1);
    session.accept(pb.FromRadio(myInfo: pb.MyNodeInfo(myNodeNum: 42)));
    for (final from in [42, 7]) {
      final message = session.accept(_text(from: from, text: 'Alert\u0007'))!;
      expect(message.text, 'Alert\u0007');
      expect(message.isDeviceOriginated, from == 42);
    }
  });

  test('malformed text and non-text apps never become chat messages', () {
    final session = MeshtasticSession(1);
    expect(
      session.accept(
        pb.FromRadio(
          packet: pb.MeshPacket(
            from: 7,
            decoded: pb.Data(
              portnum: pb.PortNum.TEXT_MESSAGE_APP,
              payload: [0xff],
            ),
          ),
        ),
      ),
      isNull,
    );
    expect(session.accept(_text(text: '\u0000bad')), isNull);
    expect(session.accept(_text(text: 'ü' * 117)), isNull);
    expect(
      session.accept(
        pb.FromRadio(
          packet: pb.MeshPacket(
            from: 7,
            decoded: pb.Data(portnum: pb.PortNum.ADMIN_APP, payload: [1]),
          ),
        ),
      ),
      isNull,
    );
  });

  test('stale NodeDB cannot replace live identity or position', () {
    final session = MeshtasticSession(1);
    session.accept(
      pb.FromRadio(
        packet: pb.MeshPacket(
          from: 7,
          rxTime: 20,
          decoded: pb.Data(
            portnum: pb.PortNum.POSITION_APP,
            payload: pb.Position(
              latitudeI: 500000000,
              longitudeI: 70000000,
            ).writeToBuffer(),
          ),
        ),
      ),
    );
    session.accept(
      pb.FromRadio(
        nodeInfo: pb.NodeInfo(
          num: 7,
          lastHeard: 10,
          position: pb.Position(latitudeI: 0, longitudeI: 0),
        ),
      ),
    );
    expect(session.nodes.single.latitude, 50);
    expect(session.nodes.single.longitude, 7);
  });

  test(
    'two radios keep independent readiness, nodes and message mailboxes',
    () async {
      final firstLink = _FakeTransport(42);
      final secondLink = _FakeTransport(88);
      final first = MeshtasticRadio(transportFactory: () => firstLink);
      final second = MeshtasticRadio(transportFactory: () => secondLink);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await Future.wait([
        first.connect('first', name: 'First'),
        second.connect('second', name: 'Second'),
      ]);
      expect(first.isReady, isTrue);
      expect(second.isReady, isTrue);
      expect(first.nodes.single.id, '!0000002a');
      expect(second.nodes.single.id, '!00000058');
      final received = first.messages.first;
      firstLink.enqueue(_text());
      expect((await received).text, 'Test');
      await first.disconnect();
      expect(second.isReady, isTrue);
      expect(first.channels, isEmpty);
    },
  );

  test('partial identity and GPS updates retain useful fields', () {
    final session = MeshtasticSession(1);
    session.accept(
      pb.FromRadio(
        nodeInfo: pb.NodeInfo(
          num: 7,
          user: pb.User(longName: 'Full name', publicKey: List.filled(32, 9)),
          position: pb.Position(latitudeI: 510000000, longitudeI: 80000000),
        ),
      ),
    );
    for (final data in [
      pb.Data(
        portnum: pb.PortNum.NODEINFO_APP,
        payload: pb.User(shortName: 'NEW').writeToBuffer(),
      ),
      pb.Data(
        portnum: pb.PortNum.POSITION_APP,
        payload: pb.Position(altitude: 20).writeToBuffer(),
      ),
    ]) {
      session.accept(
        pb.FromRadio(packet: pb.MeshPacket(from: 7, decoded: data)),
      );
    }
    expect(session.nodes.single.name, 'Full name');
    expect(session.nodes.single.shortName, 'NEW');
    expect(session.publicKeyFor(7), List.filled(32, 9));
    expect(session.nodes.single.latitude, 51);
  });

  test(
    'missing-key routing error is reported without a fallback send',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      await radio.sendText(channel: 0, text: 'Hello', destination: '!00000007');
      final command = link.commands.last;
      expect(command.packet.pkiEncrypted, isTrue);
      expect(command.packet.publicKey, isEmpty);
      final before = link.commands.length;
      link.enqueue(
        pb.FromRadio(
          packet: pb.MeshPacket(
            from: 42,
            to: 42,
            decoded: pb.Data(
              portnum: pb.PortNum.ROUTING_APP,
              requestId: command.packet.id,
              payload: pb.Routing(
                errorReason: pb.Routing_Error.PKI_SEND_FAIL_PUBLIC_KEY,
              ).writeToBuffer(),
            ),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(radio.lastError, contains('PKI_SEND_FAIL_PUBLIC_KEY'));
      expect(link.commands.length, before);
      expect(radio.isReady, isTrue);
    },
  );

  test('service reset terminates the session and requires reconnect', () async {
    final link = _FakeTransport(42);
    final radio = MeshtasticRadio(transportFactory: () => link);
    addTearDown(radio.dispose);
    await radio.connect('a', name: 'A');
    link._lost.addError(StateError('Services changed; reconnect required.'));
    await Future<void>.delayed(Duration.zero);
    expect(radio.status, RadioStatus.error);
    expect(radio.lastError, contains('reconnect'));
    expect(link.closed, isTrue);
    await expectLater(radio.sendText(channel: 0, text: 'No'), throwsStateError);
  });

  test('composer limits include authentication overhead', () async {
    final link = _FakeTransport(42);
    final radio = MeshtasticRadio(transportFactory: () => link);
    addTearDown(radio.dispose);
    await radio.connect('a', name: 'A');
    expect(radio.maxTextBytesFor(channel: 0), 233);
    expect(radio.maxTextBytesFor(channel: 0, destination: '!00000007'), 222);
    link.enqueue(
      pb.FromRadio(
        channel: pb.Channel(
          index: 0,
          role: pb.Channel_Role.PRIMARY,
          settings: pb.ChannelSettings(name: 'Authenticated', useAead: true),
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(radio.maxTextBytesFor(channel: 0), 222);
    await expectLater(
      radio.sendText(channel: 0, text: 'a' * 223),
      throwsArgumentError,
    );
  });

  test(
    'failed teardown retains ownership and retries before reconnect',
    () async {
      final link = _FakeTransport(42);
      var created = 0;
      final radio = MeshtasticRadio(
        transportFactory: () {
          created++;
          return link;
        },
      );
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      final sendGate = Completer<void>();
      link.sendGate = sendGate.future;
      final pendingSend = expectLater(
        radio.sendText(channel: 0, text: 'Pending'),
        throwsStateError,
      );
      await Future<void>.delayed(Duration.zero);
      link.closeFailures = 2;
      await expectLater(radio.disconnect(), throwsStateError);
      expect(radio.deviceId, 'a');
      expect(radio.status, RadioStatus.error);
      expect(radio.lastError, contains('native close failure'));
      expect(link.closed, isFalse);
      sendGate.complete();
      await pendingSend;
      await expectLater(radio.connect('b', name: 'B'), throwsStateError);
      expect(created, 1);
      expect(radio.deviceId, 'a');
      expect(link.closeCalls, 2);
      await radio.disconnect();
      expect(link.closeCalls, 3);
      expect(link.closed, isTrue);
      expect(radio.deviceId, isNull);
      expect(radio.status, RadioStatus.disconnected);
    },
  );

  test(
    'background loss catches failed cleanup and explicit retry succeeds',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      link.closeFailures = 1;
      link._lost.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(radio.status, RadioStatus.error);
      expect(radio.lastError, contains('native close failure'));
      expect(radio.deviceId, 'a');
      expect(link.closeCalls, 1);
      await radio.disconnect();
      expect(link.closeCalls, 2);
      expect(radio.status, RadioStatus.disconnected);
    },
  );

  test(
    'concurrent teardown callers observe the same failure before retry',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      final gate = Completer<void>();
      link.closeGate = gate.future;
      link.closeFailures = 1;
      final first = expectLater(radio.disconnect(), throwsStateError);
      final second = expectLater(radio.disconnect(), throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(link.closeCalls, 1);
      gate.complete();
      await Future.wait([first, second]);
      await radio.disconnect();
      expect(link.closeCalls, 2);
      expect(radio.status, RadioStatus.disconnected);
    },
  );

  test('configuration timeout cleans up without reporting ready', () async {
    final link = _FakeTransport(42, autoConfigure: false);
    final radio = MeshtasticRadio(
      transportFactory: () => link,
      configurationTimeout: const Duration(milliseconds: 20),
    );
    addTearDown(radio.dispose);
    await expectLater(
      radio.connect('a', name: 'A'),
      throwsA(isA<TimeoutException>()),
    );
    expect(radio.status, RadioStatus.error);
    expect(link.closed, isTrue);
    expect(radio.lastError, contains('Zeitüberschreitung'));
  });

  test(
    'malformed datagram is skipped and duplicate packets emit once',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      final received = <RadioMessage>[];
      final sub = radio.messages.listen(received.add);
      addTearDown(sub.cancel);
      link.queue.add([0xff]);
      link.enqueue(_text());
      link.enqueue(_text());
      await Future<void>.delayed(Duration.zero);
      expect(received, hasLength(1));
      expect(radio.isReady, isTrue);
    },
  );

  test(
    'send is UTF-8 bounded, scoped to channel, and requests radio ACK',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      final receipt = await radio.sendText(channel: 0, text: 'Hallo');
      expect(receipt.description, contains('Bluetooth'));
      expect(link.commands.last.packet.to, 0xffffffff);
      expect(link.commands.last.packet.wantAck, isTrue);
      expect(link.commands.last.packet.pkiEncrypted, isFalse);
      link.enqueue(
        pb.FromRadio(
          nodeInfo: pb.NodeInfo(
            num: 7,
            user: pb.User(publicKey: List.filled(32, 8)),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await radio.sendText(
        channel: 0,
        text: 'Privat',
        destination: '!00000007',
      );
      expect(link.commands.last.packet.to, 7);
      expect(link.commands.last.packet.wantAck, isTrue);
      expect(link.commands.last.packet.pkiEncrypted, isTrue);
      expect(link.commands.last.packet.publicKey, List.filled(32, 8));
      expect(link.commands.last.packet.channel, 0);
      await radio.sendText(
        channel: 0,
        text: 'a' * 222,
        destination: '!00000007',
      );
      await expectLater(
        radio.sendText(channel: 0, text: 'a' * 223, destination: '!00000007'),
        throwsArgumentError,
      );
      final count = link.commands.length;
      await expectLater(
        radio.sendText(channel: 0, text: 'ü' * 117),
        throwsArgumentError,
      );
      await expectLater(
        radio.sendText(channel: 3, text: 'No'),
        throwsArgumentError,
      );
      expect(link.commands.length, count);
    },
  );

  test(
    'send finishing after disconnect cannot report successful handoff',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      final gate = Completer<void>();
      link.sendGate = gate.future;
      final sending = radio.sendText(channel: 0, text: 'Waiting');
      final check = expectLater(sending, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      await radio.disconnect();
      gate.complete();
      await check;
      expect(radio.status, RadioStatus.disconnected);
    },
  );

  test(
    'expired bridge write waiting behind another send never reaches transport',
    () async {
      final link = _FakeTransport(42);
      final radio = MeshtasticRadio(transportFactory: () => link);
      addTearDown(radio.dispose);
      await radio.connect('a', name: 'A');
      final gate = Completer<void>();
      link.sendGate = gate.future;
      final first = radio.sendText(channel: 0, text: 'Already writing');
      var current = true;
      final bridge = radio.sendBridgedText(
        channel: 0,
        text: 'Expired bridge payload',
        isCurrent: () => current,
      );
      final cancelled = expectLater(bridge, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(
        link.commands.where((command) => command.hasPacket()),
        hasLength(1),
      );
      current = false;
      gate.complete();
      await first;
      await cancelled;
      expect(
        link.commands.where((command) => command.hasPacket()),
        hasLength(1),
      );
      expect(radio.isReady, isTrue);
      await radio.sendText(channel: 0, text: 'Subsequent user message');
      expect(
        link.commands.where((command) => command.hasPacket()),
        hasLength(2),
      );
    },
  );
}

pb.FromRadio _text({
  int from = 7,
  int to = 0xffffffff,
  String text = 'Test',
  bool mqtt = false,
}) => pb.FromRadio(
  packet: pb.MeshPacket(
    from: from,
    to: to,
    id: 100,
    channel: 0,
    viaMqtt: mqtt,
    decoded: pb.Data(
      portnum: pb.PortNum.TEXT_MESSAGE_APP,
      payload: utf8.encode(text),
    ),
  ),
);

class _FakeTransport implements MeshtasticTransport {
  _FakeTransport(this.localNode, {this.autoConfigure = true});
  final int localNode;
  final bool autoConfigure;
  final queue = Queue<List<int>>();
  final commands = <pb.ToRadio>[];
  final _available = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();
  Future<void>? sendGate;
  Future<void>? closeGate;
  int closeFailures = 0;
  int closeCalls = 0;
  int readCalls = 0;
  bool? openPersistent;
  bool closed = false;

  @override
  Stream<void> get dataAvailable => _available.stream;
  @override
  Stream<void> get disconnected => _lost.stream;
  @override
  Future<void> open(String deviceId, {bool persistent = false}) async {
    openPersistent = persistent;
  }

  @override
  Future<List<int>> read() async {
    readCalls++;
    return queue.isEmpty ? [] : queue.removeFirst();
  }

  @override
  Future<void> write(List<int> bytes) async {
    final command = pb.ToRadio.fromBuffer(bytes);
    commands.add(command);
    if (command.hasWantConfigId() && autoConfigure) {
      enqueue(pb.FromRadio(myInfo: pb.MyNodeInfo(myNodeNum: localNode)));
      enqueue(pb.FromRadio(nodeInfo: pb.NodeInfo(num: localNode)));
      enqueue(
        pb.FromRadio(
          channel: pb.Channel(
            index: 0,
            role: pb.Channel_Role.PRIMARY,
            settings: pb.ChannelSettings(name: 'Primary'),
          ),
        ),
      );
      enqueue(pb.FromRadio(configCompleteId: command.wantConfigId));
    }
    if (command.hasPacket()) await sendGate;
  }

  void enqueue(pb.FromRadio value) {
    queue.add(value.writeToBuffer());
    _available.add(null);
  }

  @override
  Future<void> close() async {
    if (closed) return;
    closeCalls++;
    await closeGate;
    if (closeFailures > 0) {
      closeFailures--;
      throw StateError('native close failure');
    }
    closed = true;
    await _available.close();
    await _lost.close();
  }
}
