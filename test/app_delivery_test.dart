import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class _DeliveryRadio extends TestRadio {
  _DeliveryRadio(super.protocol);
  final acks = StreamController<RadioDeliveryAck>.broadcast(sync: true);
  final evidence = StreamController<RadioReceptionEvidence>.broadcast(
    sync: true,
  );
  final timeouts = StreamController<RadioDeliveryTimeout>.broadcast(sync: true);
  @override
  Stream<RadioDeliveryAck> get deliveryAcks => acks.stream;
  @override
  Stream<RadioReceptionEvidence> get receptionEvidence => evidence.stream;
  @override
  Stream<RadioDeliveryTimeout> get deliveryTimeouts => timeouts.stream;
  void timeout(String id) => timeouts.add(RadioDeliveryTimeout(messageId: id));
  void heard(String id, int repeats) =>
      evidence.add(RadioReceptionEvidence(messageId: id, repeatCount: repeats));
  void ack(String id) => acks.add(RadioDeliveryAck(messageId: id));
  void loseConnection() {
    status = RadioStatus.disconnected;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(acks.close());
    unawaited(evidence.close());
    unawaited(timeouts.close());
    super.dispose();
  }
}

void main() {
  late AppController controller;
  late MemoryChatPreferences preferences;
  late List<_DeliveryRadio> radios;
  setUp(() async {
    radios = [];
    preferences = MemoryChatPreferences();
    controller = AppController(
      createRadio: (protocol) {
        final radio = _DeliveryRadio(protocol);
        radios.add(radio);
        return radio;
      },
      scanner: TestScanner(),
      chatPreferences: preferences,
    );
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
  });
  tearDown(() => controller.dispose());

  Future<void> send(int slot, String id, {String text = 'Text'}) async {
    controller.selectSlot(slot);
    controller.setDraft(text);
    radios[slot].sendResult = Completer<SendReceipt>()
      ..complete(SendReceipt('An Funkgerät übergeben', messageId: id));
    await controller.sendMessage();
  }

  test(
    'missing DM ACK is distinct from failed handoff and late ACK resolves it',
    () async {
      controller.selectSlot(1);
      controller.selectPeer(radios[1].nodes.single);
      await send(1, 'direct');
      radios[1].timeout('other');
      expect(controller.active.history.single.deliveryTimedOut, isFalse);
      radios[1].timeout('direct');
      final missing = controller.active.history.single;
      expect(missing.deliveryTimedOut, isTrue);
      expect(missing.failed, isFalse);
      expect(missing.pending, isFalse);
      expect(missing.delivery, ChatDelivery.unconfirmed);
      expect(radios[1].sends, hasLength(1));
      radios[1].ack('direct');
      final received = controller.active.history.single;
      expect(received.delivery, ChatDelivery.confirmed);
      expect(received.deliveryTimedOut, isFalse);
      radios[1].timeout('direct');
      expect(controller.active.history.single.deliveryTimedOut, isFalse);
    },
  );

  test(
    'early DM timeout survives receipt race and cannot mark channel sends',
    () async {
      controller.selectSlot(1);
      controller.selectPeer(radios[1].nodes.single);
      final pending = radios[1].sendResult = Completer<SendReceipt>();
      controller.setDraft('Race');
      final sending = controller.sendMessage();
      radios[1].timeout('early-timeout');
      pending.complete(
        const SendReceipt('Accepted', messageId: 'early-timeout'),
      );
      await sending;
      expect(controller.active.history.single.deliveryTimedOut, isTrue);
      controller.selectChannel(0);
      await send(1, 'channel');
      radios[1].timeout('channel');
      expect(controller.active.history.last.deliveryTimedOut, isFalse);
    },
  );

  test(
    'MeshCore channel repeats update evidence without confirming delivery',
    () async {
      await send(1, 'group');
      radios[0].heard('group', 9);
      radios[1].heard('foreign', 4);
      expect(controller.slots[1].history.single.heardRepeats, 0);
      radios[1].heard('group', 2);
      radios[1].heard('group', 1);
      final entry = controller.slots[1].history.single;
      expect(entry.heardRepeats, 2);
      expect(entry.delivery, ChatDelivery.unconfirmed);
      expect(entry.pending, isFalse);
      await Future<void>.delayed(Duration.zero);
      final saved = await preferences.load(radios[1].protocol, deviceB.id);
      expect(saved.single.heardRepeats, 2);
      expect(saved.single.delivery, ChatDelivery.unconfirmed);
    },
  );

  test('early channel evidence survives SendReceipt completion', () async {
    controller.selectSlot(1);
    final pending = radios[1].sendResult = Completer<SendReceipt>();
    controller.setDraft('Early echo');
    final sending = controller.sendMessage();
    radios[1].heard('early', 3);
    pending.complete(const SendReceipt('Accepted', messageId: 'early'));
    await sending;
    expect(controller.active.history.single.heardRepeats, 3);
    expect(controller.active.history.single.delivery, ChatDelivery.unconfirmed);
  });

  test(
    'retry clears old channel evidence and rejects an old attempt',
    () async {
      await send(1, 'first');
      radios[1].heard('first', 2);
      final original = controller.active.history.single;
      radios[1].sendResult = Completer<SendReceipt>()
        ..complete(const SendReceipt('Accepted', messageId: 'second'));
      await controller.retryMessage(original);
      expect(controller.active.history.single.heardRepeats, 0);
      radios[1].heard('first', 7);
      expect(controller.active.history.single.heardRepeats, 0);
      radios[1].heard('second', 1);
      expect(controller.active.history.single.heardRepeats, 1);
    },
  );

  test(
    'handoff remains unconfirmed; RF ACK updates only matching device and send',
    () async {
      await send(0, 'same-id', text: 'First radio');
      await send(1, 'same-id', text: 'Second radio');
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      expect(
        controller.slots[1].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      radios[1].ack('foreign');
      expect(
        controller.slots[1].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      radios[1].ack('same-id');
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      expect(
        controller.slots[1].history.single.delivery,
        ChatDelivery.confirmed,
      );
      radios[1].ack('same-id');
      expect(controller.slots[1].history, hasLength(1));
    },
  );

  test(
    'RF ACK before SendReceipt completion is retained and persisted',
    () async {
      final pending = radios[0].sendResult = Completer<SendReceipt>();
      controller.setDraft('Race');
      final sending = controller.sendMessage();
      radios[0].ack('racing');
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      pending.complete(const SendReceipt('Accepted', messageId: 'racing'));
      await sending;
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.confirmed,
      );
      await Future<void>.delayed(Duration.zero);
      final saved = await preferences.load(radios[0].protocol, deviceA.id);
      expect(saved.single.delivery, ChatDelivery.confirmed);
      expect(saved.single.pending, isFalse);
    },
  );

  test('old unmatched ACK cannot confirm a later receipt', () async {
    radios[0].ack('old');
    await Future<void>.delayed(const Duration(milliseconds: 1));
    await send(0, 'old');
    expect(
      controller.slots[0].history.single.delivery,
      ChatDelivery.unconfirmed,
    );
  });

  test(
    'disconnect invalidates receipts still completing from the old session',
    () async {
      final pending = radios[0].sendResult = Completer<SendReceipt>();
      controller.setDraft('Old session');
      final sending = controller.sendMessage();
      radios[0].ack('old');
      radios[0].loseConnection();
      await radios[0].connect(deviceA.id, name: deviceA.name);
      pending.complete(const SendReceipt('Accepted', messageId: 'old'));
      await sending;
      radios[0].ack('old');
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
    },
  );

  test(
    'new physical device in same slot cannot receive a previous device ACK',
    () async {
      await send(0, 'previous');
      await controller.disconnectSlot(0);
      await controller.connectDevice(
        0,
        const DiscoveredRadio(id: 'radio-c', name: 'Charlie', rssi: -40),
      );
      await send(0, 'new');
      radios[0].ack('previous');
      expect(controller.slots[0].history.single.text, 'Text');
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      radios[0].ack('new');
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.confirmed,
      );
    },
  );

  test(
    'failed native send and channel receipt without ID remain unconfirmed',
    () async {
      radios[0].sendResult = Completer<SendReceipt>();
      controller.setDraft('Unknown');
      final sending = controller.sendMessage();
      radios[0].sendResult!.completeError(StateError('Native write failed'));
      await sending;
      expect(
        controller.slots[0].history.single.delivery,
        ChatDelivery.unconfirmed,
      );
      expect(controller.slots[0].history.single.failed, isTrue);
      radios[0].sendResult = null;
      controller.setDraft('Group');
      await controller.sendMessage();
      radios[0].ack('unsolicited');
      expect(
        controller.slots[0].history.last.delivery,
        ChatDelivery.unconfirmed,
      );
    },
  );

  test(
    'bridge receipt also correlates an ACK arriving before handoff event',
    () async {
      controller.bridge.configure(channelA: 0, channelB: 0);
      controller.bridge.setEnabled(true);
      final pending = radios[1].sendResult = Completer<SendReceipt>();
      radios[0].receive('Bridge', id: 'incoming');
      await Future<void>.delayed(Duration.zero);
      radios[1].ack('bridged');
      pending.complete(const SendReceipt('Accepted', messageId: 'bridged'));
      await Future<void>.delayed(Duration.zero);
      final outgoing = controller.slots[1].history.single;
      expect(outgoing.outgoing, isTrue);
      expect(outgoing.delivery, ChatDelivery.confirmed);
      expect(outgoing.pending, isFalse);
    },
  );
}
