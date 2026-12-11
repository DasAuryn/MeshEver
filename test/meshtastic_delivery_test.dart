import 'dart:async';
import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/portnums.pbenum.dart' as pb;
import 'package:meshever/radio/meshtastic_radio.dart';
import 'package:meshever/radio/meshtastic_transport.dart';
import 'package:meshever/radio/radio_endpoint.dart';

void main() {
  Future<(MeshtasticRadio, _Link, List<RadioDeliveryAck>)> connect() async {
    final link = _Link();
    final radio = MeshtasticRadio(transportFactory: () => link);
    final acks = <RadioDeliveryAck>[];
    final subscription = radio.deliveryAcks.listen(acks.add);
    addTearDown(subscription.cancel);
    addTearDown(radio.dispose);
    await radio.connect('one', name: 'One');
    return (radio, link, acks);
  }

  test(
    'queue and local text echo do not confirm; routing ACK emits once',
    () async {
      final (radio, link, acks) = await connect();
      final receipt = await radio.sendText(
        channel: 2,
        text: 'A channel message',
      );
      final packet = link.sent.last;
      expect(packet.wantAck, isTrue);
      link.enqueue(
        pb.FromRadio(queueStatus: pb.QueueStatus(meshPacketId: packet.id)),
      );
      link.enqueue(pb.FromRadio(packet: packet));
      await _flush();
      expect(acks, isEmpty);
      link.enqueue(_routing(packet.id, channel: 2));
      link.enqueue(_routing(packet.id, channel: 2));
      await _flush();
      expect(acks.map((ack) => ack.messageId), [receipt.messageId]);
    },
  );

  test(
    'DM requires recipient ACK and ignores local relay confirmation',
    () async {
      final (radio, link, acks) = await connect();
      final receipt = await radio.sendText(
        channel: 2,
        text: 'Direct',
        destination: '!00000007',
      );
      final id = link.sent.last.id;
      link.enqueue(_routing(id));
      link.enqueue(_routing(id, from: 8));
      await _flush();
      expect(acks, isEmpty);
      link.enqueue(_routing(id, from: 7));
      await _flush();
      expect(acks.single.messageId, receipt.messageId);
    },
  );

  test(
    'foreign ID, recipient, channel, port, MQTT and malformed payload cannot confirm',
    () async {
      final (radio, link, acks) = await connect();
      final receipt = await radio.sendText(channel: 2, text: 'Strict scope');
      final id = link.sent.last.id;
      for (final packet in [
        _routing(id == 1 ? 2 : 1, channel: 2),
        _routing(id, to: 7, channel: 2),
        _routing(id, channel: 1),
        _routing(id, from: 7, channel: 2),
        _routing(id, from: 0xffffffff, channel: 2),
        _routing(
          id,
          channel: 2,
          proof: pb.MeshPacket_AckProofStatus.ACK_PROOF_INVALID,
        ),
        _routing(
          id,
          channel: 2,
          proof: pb.MeshPacket_AckProofStatus.ACK_PROOF_NO_KEY,
        ),
        _routing(id, channel: 2, mqtt: true),
        _routing(
          id,
          channel: 2,
          transport: pb.MeshPacket_TransportMechanism.TRANSPORT_MQTT,
        ),
        _routing(id, channel: 2, port: pb.PortNum.ADMIN_APP),
        _routing(id, channel: 2, payload: []),
        _routing(id, channel: 2, payload: [0xff]),
      ]) {
        link.enqueue(packet);
      }
      await _flush();
      expect(acks, isEmpty);
      expect(radio.lastError, isNull);
      link.enqueue(_routing(id, channel: 2));
      await _flush();
      expect(acks.single.messageId, receipt.messageId);
    },
  );

  test(
    'ACK may arrive before write Future completes without losing correlation',
    () async {
      final (radio, link, acks) = await connect();
      final gate = Completer<void>();
      link.writeGate = gate.future;
      final sending = radio.sendText(channel: 0, text: 'Early ACK');
      await _flush();
      link.enqueue(_routing(link.sent.last.id));
      await _flush();
      expect(acks, hasLength(1));
      gate.complete();
      final receipt = await sending;
      expect(acks.single.messageId, receipt.messageId);
    },
  );

  test(
    'queue rejection and routing NAK remain unconfirmed despite later ACK',
    () async {
      final (radio, link, acks) = await connect();
      await radio.sendText(channel: 0, text: 'Rejected queue');
      final rejectedId = link.sent.last.id;
      link.enqueue(
        pb.FromRadio(
          queueStatus: pb.QueueStatus(meshPacketId: rejectedId, res: 1),
        ),
      );
      link.enqueue(_routing(rejectedId));
      await _flush();
      expect(radio.lastError, contains('abgelehnt'));
      expect(acks, isEmpty);
      await radio.sendText(
        channel: 0,
        text: 'No route',
        destination: '!00000007',
      );
      final noRouteId = link.sent.last.id;
      link.enqueue(_routing(noRouteId, reason: pb.Routing_Error.NO_ROUTE));
      link.enqueue(_routing(noRouteId, from: 7));
      await _flush();
      expect(radio.lastError, contains('NO_ROUTE'));
      expect(acks, isEmpty);
    },
  );

  test('unrelated NAK and queue errors leave current send eligible', () async {
    final (radio, link, acks) = await connect();
    final receipt = await radio.sendText(
      channel: 0,
      text: 'Direct',
      destination: '!00000007',
    );
    final id = link.sent.last.id;
    link.enqueue(_routing(id, from: 8, reason: pb.Routing_Error.NO_ROUTE));
    link.enqueue(
      _routing(id, from: 7, mqtt: true, reason: pb.Routing_Error.NO_ROUTE),
    );
    link.enqueue(
      pb.FromRadio(
        queueStatus: pb.QueueStatus(meshPacketId: id == 1 ? 2 : 1, res: 1),
      ),
    );
    await _flush();
    expect(radio.lastError, isNull);
    link.enqueue(_routing(id, from: 7));
    await _flush();
    expect(acks.single.messageId, receipt.messageId);
  });

  test(
    'reconnect clears correlation even with identical device and local node',
    () async {
      final first = _Link();
      final second = _Link();
      final links = Queue<_Link>.from([first, second]);
      final radio = MeshtasticRadio(transportFactory: links.removeFirst);
      final acks = <RadioDeliveryAck>[];
      final subscription = radio.deliveryAcks.listen(acks.add);
      addTearDown(subscription.cancel);
      addTearDown(radio.dispose);
      await radio.connect('one', name: 'One');
      await radio.sendText(channel: 0, text: 'Old session');
      final oldId = first.sent.last.id;
      await radio.disconnect();
      await radio.connect('one', name: 'One');
      second.enqueue(_routing(oldId));
      await _flush();
      expect(acks, isEmpty);
      final receipt = await radio.sendText(channel: 0, text: 'New session');
      second.enqueue(_routing(second.sent.last.id));
      await _flush();
      expect(acks.single.messageId, receipt.messageId);
    },
  );

  test(
    'two adapters never confirm each other and history remains bounded',
    () async {
      final (first, firstLink, firstAcks) = await connect();
      final (second, secondLink, secondAcks) = await connect();
      await first.sendText(channel: 0, text: 'Radio one');
      secondLink.enqueue(_routing(firstLink.sent.last.id));
      await _flush();
      expect(secondAcks, isEmpty);
      final oldId = firstLink.sent.last.id;
      for (var i = 0; i < 128; i++) {
        await first.sendText(channel: 0, text: 'Message $i');
      }
      firstLink.enqueue(_routing(oldId));
      await _flush();
      expect(firstAcks, isEmpty);
      firstLink.enqueue(_routing(firstLink.sent.last.id));
      await _flush();
      expect(firstAcks, hasLength(1));
      expect(second.isReady, isTrue);
    },
  );
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

pb.FromRadio _routing(
  int requestId, {
  int from = 42,
  int to = 42,
  int channel = 0,
  bool mqtt = false,
  pb.MeshPacket_TransportMechanism? transport,
  pb.MeshPacket_AckProofStatus? proof,
  pb.PortNum port = pb.PortNum.ROUTING_APP,
  pb.Routing_Error reason = pb.Routing_Error.NONE,
  List<int>? payload,
}) => pb.FromRadio(
  packet: pb.MeshPacket(
    from: from,
    to: to,
    channel: channel,
    viaMqtt: mqtt,
    transportMechanism: transport,
    ackProofStatus: proof,
    decoded: pb.Data(
      portnum: port,
      requestId: requestId,
      payload: payload ?? pb.Routing(errorReason: reason).writeToBuffer(),
    ),
  ),
);

class _Link implements MeshtasticTransport {
  final _available = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();
  final _queue = Queue<List<int>>();
  final sent = <pb.MeshPacket>[];
  Future<void>? writeGate;
  bool _closed = false;
  @override
  Stream<void> get dataAvailable => _available.stream;
  @override
  Stream<void> get disconnected => _lost.stream;
  @override
  Future<void> open(String deviceId, {bool persistent = false}) async {}
  @override
  Future<List<int>> read() async => _queue.isEmpty ? [] : _queue.removeFirst();
  @override
  Future<void> write(List<int> bytes) async {
    final command = pb.ToRadio.fromBuffer(bytes);
    if (command.hasWantConfigId()) {
      enqueue(pb.FromRadio(myInfo: pb.MyNodeInfo(myNodeNum: 42)));
      for (final index in [0, 2]) {
        enqueue(
          pb.FromRadio(
            channel: pb.Channel(
              index: index,
              role: index == 0
                  ? pb.Channel_Role.PRIMARY
                  : pb.Channel_Role.SECONDARY,
              settings: pb.ChannelSettings(name: 'Channel $index'),
            ),
          ),
        );
      }
      enqueue(pb.FromRadio(configCompleteId: command.wantConfigId));
    } else if (command.hasPacket()) {
      sent.add(command.packet);
      await writeGate;
    }
  }

  void enqueue(pb.FromRadio response) {
    _queue.add(response.writeToBuffer());
    _available.add(null);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _available.close();
    await _lost.close();
  }
}
