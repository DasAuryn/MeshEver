import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/bridge/bridge_text.dart';
import 'package:meshever/chat/chat_preferences.dart';
import 'package:meshever/radio/radio_endpoint.dart';

import 'app_controller_test.dart' show TestRadio, TestScanner, deviceA, deviceB;

class _ReplyRadio extends TestRadio {
  _ReplyRadio(super.protocol);

  final acks = StreamController<RadioDeliveryAck>.broadcast(sync: true);
  final replyIds = <int?>[];
  @override
  bool get supportsNativeReplies => protocol == MeshProtocol.meshtastic;
  @override
  Stream<RadioDeliveryAck> get deliveryAcks => acks.stream;

  @override
  Future<SendReceipt> sendReply({
    required int channel,
    required String text,
    required String quotedSender,
    required String quotedText,
    String? destination,
    int? replyId,
  }) {
    replyIds.add(replyId);
    if (supportsNativeReplies && replyId != null) {
      return sendText(channel: channel, text: text, destination: destination);
    }
    return super.sendReply(
      channel: channel,
      text: text,
      quotedSender: quotedSender,
      quotedText: quotedText,
      destination: destination,
      replyId: replyId,
    );
  }

  void message(
    int id,
    String text, {
    int? replyId,
    int channel = 0,
    bool direct = false,
  }) {
    incoming.add(
      RadioMessage(
        id: 'peer:$id',
        radioMessageId: supportsNativeReplies ? id : null,
        replyId: replyId,
        sender: 'Anna',
        senderId: 'peer',
        channel: channel,
        text: text,
        receivedAt: DateTime.now(),
        isDirect: direct,
      ),
    );
  }

  @override
  void dispose() {
    unawaited(acks.close());
    super.dispose();
  }
}

void main() {
  late AppController controller;
  late List<_ReplyRadio> radios;
  late MemoryChatPreferences preferences;
  setUp(() async {
    radios = [];
    preferences = MemoryChatPreferences();
    controller = AppController(
      createRadio: (protocol) {
        final radio = _ReplyRadio(protocol);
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

  void receipt(String id, {int? radioId}) {
    radios[controller.activeSlotIndex].sendResult = Completer<SendReceipt>()
      ..complete(
        SendReceipt('Accepted', messageId: id, radioMessageId: radioId),
      );
  }

  test(
    'native reply and reply to reply reference their immediate original',
    () async {
      radios[0].message(11, 'First question');
      controller.selectReply(controller.visibleMessages.single);
      controller.setDraft('First answer');
      receipt('42:22', radioId: 22);
      await controller.sendMessage();
      final answer = controller.visibleMessages.last;
      expect(answer.reply!.text, 'First question');
      expect(answer.reply!.radioMessageId, 11);
      expect(answer.radioMessageId, 22);
      expect(radios[0].replyIds, [11]);
      expect(radios[0].sends.single.text, 'First answer');
      expect(controller.active.replyTarget, isNull);
      expect(controller.active.draft, isEmpty);

      radios[0].message(33, 'Follow-up', replyId: 22);
      final incoming = controller.visibleMessages.last;
      expect(incoming.reply!.entryId, answer.id);
      expect(incoming.reply!.text, 'First answer');
      controller.selectReply(incoming);
      controller.setDraft('Second answer');
      receipt('42:44', radioId: 44);
      await controller.sendMessage();
      expect(radios[0].replyIds, [11, 33]);
      expect(controller.visibleMessages.last.reply!.text, 'Follow-up');
      await controller.flushPreferences();
      final persisted = await preferences.load(
        MeshProtocol.meshtastic,
        deviceA.id,
      );
      expect(persisted.last.reply!.radioMessageId, 33);
      expect(persisted.last.radioMessageId, 44);
    },
  );

  test('reply references cannot cross channels or direct peers', () {
    radios[0].message(11, 'Private channel', channel: 1);
    radios[0].message(22, 'Reply in other channel', replyId: 11);
    expect(controller.visibleMessages.single.reply!.text, isEmpty);
    expect(controller.visibleMessages.single.reply!.sender, isEmpty);
    controller.selectReply(controller.active.history.first);
    expect(controller.active.replyTarget, isNull);
    radios[0].message(33, 'Direct reply', direct: true, replyId: 22);
    final direct = controller.active.history.last;
    expect(direct.reply!.text, isEmpty);
  });

  test('a quote of bridged text cannot classify a fresh answer as a relay', () {
    for (final original in [
      '[MT:Anna] Question',
      '[MC:Anna] Question',
      '[MeshEver MC:Anna] Question',
      '[MeshEver] Question',
      '[MeshEver MC:Anna incomplete',
    ]) {
      for (final sender in ['Radio', 'X: [MT:Anna]', '[MeshEver MC:Anna]']) {
        final wire = quotedReplyText(sender, original, 'New answer');
        expect(containsBridgeMarker(wire), isFalse, reason: wire);
        expect(wire, endsWith('\n\nNew answer'));
      }
    }
  });

  test(
    'a native reply arriving before send receipt resolves after handoff',
    () async {
      controller.setDraft('Question');
      final pending = radios[0].sendResult = Completer<SendReceipt>();
      final sending = controller.sendMessage();
      radios[0].message(2, 'Answer', replyId: 1);
      expect(controller.visibleMessages.last.reply!.text, isEmpty);
      pending.complete(
        const SendReceipt('Accepted', messageId: '42:1', radioMessageId: 1),
      );
      await sending;
      expect(controller.visibleMessages.last.reply!.text, 'Question');
      expect(controller.visibleMessages.last.reply!.outgoing, isTrue);
    },
  );

  test(
    'a delayed original fills a missing reference without losing unread',
    () {
      radios[0].message(2, 'Answer', replyId: 1);
      radios[0].message(1, 'Delayed question');
      final answer = controller.active.history.first;
      expect(answer.reply!.text, 'Delayed question');
      expect(answer.unread, isTrue);
    },
  );

  test(
    'switching conversation cancels reply, switching radio preserves each draft',
    () {
      radios[0].message(1, 'Question');
      controller.selectReply(controller.visibleMessages.single);
      controller.setDraft('Typed response');
      controller.selectSlot(1);
      expect(controller.active.replyTarget, isNull);
      controller.selectSlot(0);
      expect(controller.active.replyTarget!.text, 'Question');
      controller.selectPeer(radios[0].nodes.single);
      expect(controller.active.replyTarget, isNull);
      expect(controller.active.draft, isEmpty);
      controller.showChannels();
      expect(controller.active.draft, 'Typed response');
      expect(controller.active.replyTarget, isNull);
    },
  );

  test(
    'MeshCore quote is included in budget without truncating the answer',
    () async {
      controller.selectSlot(1);
      radios[1].message(1, 'Meeting at the station 🌍');
      controller.selectReply(controller.visibleMessages.single);
      controller.setDraft('On my way');
      final wire = quotedReplyText(
        'Anna',
        'Meeting at the station 🌍',
        'On my way',
      );
      expect(controller.draftTextBytes, utf8.encode(wire).length);
      radios[1].maxTextBytes = controller.draftTextBytes - 1;
      expect(controller.canSend, isFalse);
      radios[1].maxTextBytes++;
      expect(controller.canSend, isTrue);
      await controller.sendMessage();
      expect(radios[1].sends.single.text, wire);
      expect(controller.visibleMessages.last.text, 'On my way');
    },
  );

  test('automatic channel fallback clears quote from the previous channel', () {
    radios[0].channels.add(const RadioChannel(index: 2, name: 'Private'));
    controller.selectChannel(2);
    radios[0].message(1, 'Private information', channel: 2);
    controller.selectReply(controller.visibleMessages.single);
    controller.setDraft('Answer');
    radios[0].channels.removeWhere((channel) => channel.index == 2);
    radios[0].notifyListeners();
    expect(controller.active.selectedChannel, 0);
    expect(controller.active.replyTarget, isNull);
    // Defend against a stale selection even when no endpoint notification fired.
    controller.active.replyTarget = controller.active.history.single;
    expect(controller.canSend, isFalse);
  });

  test('native reply reference reserves five bytes', () {
    radios[0].message(1, 'Original');
    controller.selectReply(controller.visibleMessages.single);
    controller.setDraft('ü' * 78);
    expect(controller.draftTextBytes, 161);
    expect(controller.canSend, isFalse);
    controller.cancelReply();
    expect(controller.canSend, isTrue);
  });

  test(
    'failed retry reuses bubble and successful retry clears matching draft',
    () async {
      controller.selectPeer(radios[0].nodes.single);
      controller.setDraft('Retry me');
      final pending = radios[0].sendResult = Completer<SendReceipt>();
      final sending = controller.sendMessage();
      expect(
        controller.canRetryMessage(controller.visibleMessages.single),
        isFalse,
      );
      pending.completeError(StateError('native details'));
      await sending;
      final failed = controller.visibleMessages.single;
      expect(controller.canRetryMessage(failed), isTrue);
      expect(failed.failed, isTrue);
      expect(controller.errorMessage, isNot(contains('native details')));
      receipt('42:2', radioId: 2);
      await controller.retryMessage(failed);
      expect(controller.visibleMessages, hasLength(1));
      final retried = controller.visibleMessages.single;
      expect(retried.id, failed.id);
      expect(retried.sendAttempts, 2);
      expect(retried.failed, isFalse);
      expect(retried.pending, isFalse);
      expect(controller.active.draft, isEmpty);
      expect(radios[0].sends.map((send) => send.destination), ['peer', 'peer']);
    },
  );

  test(
    'retry captures target and preserves a newer draft during chat/radio change',
    () async {
      radios[0].channels.add(const RadioChannel(index: 2, name: 'Other'));
      controller.selectChannel(2);
      controller.setDraft('Old text');
      receipt('old');
      await controller.sendMessage();
      final original = controller.visibleMessages.single;
      controller.setDraft('New draft');
      final pending = radios[0].sendResult = Completer<SendReceipt>();
      final retry = controller.retryMessage(original);
      controller.selectPeer(radios[0].nodes.single);
      controller.selectSlot(1);
      controller.setDraft('Other radio draft');
      pending.complete(const SendReceipt('Accepted', messageId: 'new'));
      await retry;
      expect(radios[0].sends.last, (
        channel: 2,
        text: 'Old text',
        destination: null,
      ));
      expect(radios[1].sends, isEmpty);
      expect(controller.slots[0].draft, isEmpty);
      expect(controller.active.draft, 'Other radio draft');
      expect(controller.slots[0].history, hasLength(1));
      controller.selectSlot(0);
      controller.selectChannel(2);
      expect(controller.active.draft, 'New draft');
    },
  );

  test('old attempt ACK cannot confirm retry, current early ACK can', () async {
    controller.setDraft('Repeat');
    receipt('old');
    await controller.sendMessage();
    final original = controller.visibleMessages.single;
    final pending = radios[0].sendResult = Completer<SendReceipt>();
    final retry = controller.retryMessage(original);
    radios[0].acks.add(const RadioDeliveryAck(messageId: 'old'));
    expect(
      controller.visibleMessages.single.delivery,
      ChatDelivery.unconfirmed,
    );
    radios[0].acks.add(const RadioDeliveryAck(messageId: 'new'));
    pending.complete(const SendReceipt('Accepted', messageId: 'new'));
    await retry;
    expect(controller.visibleMessages.single.delivery, ChatDelivery.confirmed);
    expect(controller.canRetryMessage(original), isFalse);
    await controller.retryMessage(original);
    expect(radios[0].sends, hasLength(2));
  });

  test(
    'retry keeps reply and rejects entry from another physical device',
    () async {
      radios[0].message(1, 'Question');
      controller.selectReply(controller.visibleMessages.single);
      controller.setDraft('Answer');
      receipt('one', radioId: 2);
      await controller.sendMessage();
      final original = controller.visibleMessages.last;
      receipt('two', radioId: 3);
      await controller.retryMessage(original);
      expect(radios[0].replyIds, [1, 1]);
      expect(controller.visibleMessages.last.reply!.text, 'Question');
      expect(controller.visibleMessages.last.previousRadioMessageIds, [2]);
      radios[0].message(4, 'Reply to first attempt', replyId: 2);
      expect(controller.visibleMessages.last.reply!.entryId, original.id);
      expect(controller.visibleMessages.last.reply!.radioMessageId, 2);
      expect(controller.visibleMessages.last.reply!.text, 'Answer');
      await controller.disconnectSlot(0);
      await controller.connectDevice(
        0,
        const DiscoveredRadio(id: 'other', name: 'Other', rssi: -40),
      );
      expect(controller.canRetryMessage(original), isFalse);
      await controller.retryMessage(original);
      expect(radios[0].sends, hasLength(2));
    },
  );
}
