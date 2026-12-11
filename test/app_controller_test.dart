import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/app_controller.dart';
import 'package:meshever/radio/radio_endpoint.dart';
import 'package:meshever/radio/radio_scanner.dart';

class TestRadio extends RadioEndpoint {
  TestRadio(this.protocol);
  @override
  final MeshProtocol protocol;
  @override
  RadioStatus status = RadioStatus.disconnected;
  @override
  String? deviceId;
  @override
  String displayName = 'Test radio';
  @override
  String? lastError;
  @override
  String? radioSummary;
  @override
  int maxTextBytes = 160;
  @override
  List<RadioChannel> channels = [
    const RadioChannel(
      privacy: RadioChannelPrivacy.private,
      index: 0,
      name: 'Public',
    ),
  ];
  @override
  List<RadioNode> nodes = [const RadioNode(id: 'peer', name: 'Peer')];
  final incoming = StreamController<RadioMessage>.broadcast(sync: true);
  @override
  Stream<RadioMessage> get messages => incoming.stream;
  final List<({int channel, String text, String? destination})> sends = [];
  Completer<void>? connection;
  Completer<SendReceipt>? sendResult;
  Completer<void>? disconnectResult;
  int disconnectCalls = 0;

  @override
  Future<void> connect(String deviceId, {required String name}) async {
    this.deviceId = deviceId;
    status = RadioStatus.connecting;
    notifyListeners();
    await connection?.future;
    status = RadioStatus.ready;
    notifyListeners();
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    await disconnectResult?.future;
    deviceId = null;
    status = RadioStatus.disconnected;
    notifyListeners();
  }

  @override
  Future<SendReceipt> sendText({
    required int channel,
    required String text,
    String? destination,
  }) async {
    sends.add((channel: channel, text: text, destination: destination));
    return await sendResult?.future ??
        const SendReceipt('An Funkgerät übergeben');
  }

  void receive(
    String text, {
    String id = '42',
    bool direct = false,
    int channel = 0,
  }) {
    incoming.add(
      RadioMessage(
        id: id,
        sender: 'Peer',
        senderId: 'peer',
        channel: channel,
        text: text,
        receivedAt: DateTime(2026, 9, 24),
        isDirect: direct,
      ),
    );
  }

  @override
  void dispose() {
    unawaited(incoming.close());
    super.dispose();
  }
}

class TestScanner extends RadioScanner {
  Object? stopFailure;
  @override
  bool isScanning = false;
  @override
  List<DiscoveredRadio> results = [];
  @override
  String? error;
  @override
  Future<void> start() async {
    isScanning = true;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    if (stopFailure case final failure?) throw failure;
    isScanning = false;
    notifyListeners();
  }
}

const deviceA = DiscoveredRadio(id: 'radio-a', name: 'Alpha', rssi: -42);
const deviceB = DiscoveredRadio(id: 'radio-b', name: 'Beta', rssi: -50);

void main() {
  late AppController controller;
  late List<TestRadio> radios;
  late TestScanner scanner;

  setUp(() {
    radios = [];
    scanner = TestScanner();
    controller = AppController(
      createRadio: (protocol) {
        final radio = TestRadio(protocol);
        radios.add(radio);
        return radio;
      },
      scanner: scanner,
    );
  });
  tearDown(() => controller.dispose());

  test(
    'same native device cannot be claimed during another handshake',
    () async {
      radios[0].connection = Completer<void>();
      final connecting = controller.connectDevice(0, deviceA);
      await controller.connectDevice(
        1,
        const DiscoveredRadio(id: 'RADIO-A', name: 'Same device', rssi: -50),
      );
      expect(radios[1].deviceId, isNull);
      expect(controller.errorMessage, contains('anderen Platz'));
      radios[0].connection!.complete();
      await connecting;
      expect(radios[0].isReady, isTrue);
    },
  );

  test('equal packet ids on separate radios remain separate', () async {
    await controller.connectDevice(0, deviceA);
    await controller.connectDevice(1, deviceB);
    radios[0].receive('Netz A');
    radios[1].receive('Netz B');
    radios[0].receive('Netz A');
    expect(controller.visibleMessages.single.text, 'Netz A');
    controller.selectSlot(1);
    expect(controller.visibleMessages.single.text, 'Netz B');
    await controller.disconnectSlot(0);
    expect(radios[1].isReady, isTrue);
  });

  test('channel chat and direct conversation never mix', () async {
    await controller.connectDevice(0, deviceA);
    radios[0].receive('Öffentlich');
    radios[0].receive('Privat', direct: true);
    expect(controller.visibleMessages.single.text, 'Öffentlich');
    controller.selectPeer(radios[0].nodes.single);
    expect(controller.visibleMessages.single.text, 'Privat');
  });

  test(
    'switching radio while sending preserves captured destination and drafts',
    () async {
      await controller.connectDevice(0, deviceA);
      await controller.connectDevice(1, deviceB);
      radios[0].sendResult = Completer<SendReceipt>();
      controller.selectPeer(radios[0].nodes.single);
      controller.setDraft('Hallo A');
      final sending = controller.sendMessage();
      controller.selectSlot(1);
      controller.setDraft('Entwurf B');
      radios[0].sendResult!.complete(
        const SendReceipt('Vom Funkgerät angenommen'),
      );
      await sending;
      expect(radios[0].sends.single.destination, 'peer');
      expect(radios[1].sends, isEmpty);
      expect(controller.active.draft, 'Entwurf B');
      expect(controller.slots[0].draft, isEmpty);
      expect(
        controller.slots[0].history.single.status,
        'Vom Funkgerät angenommen',
      );
      expect(controller.slots[1].history, isEmpty);
    },
  );

  test('ambiguous send failure preserves draft without retry', () async {
    await controller.connectDevice(0, deviceA);
    radios[0].sendResult = Completer<SendReceipt>();
    controller.setDraft('Behalten');
    final sending = controller.sendMessage();
    radios[0].sendResult!.completeError(TimeoutException('Funkgerät'));
    await sending;
    expect(controller.active.draft, 'Behalten');
    expect(controller.active.history.single.failed, isTrue);
    expect(radios[0].sends, hasLength(1));
    expect(controller.errorMessage, contains('Kein automatischer Neuversand'));
  });

  test('UTF-8 bytes limit and handshake gate sends', () async {
    radios[0].maxTextBytes = 4;
    controller.setDraft('Hi');
    expect(controller.canSend, isFalse);
    await controller.connectDevice(0, deviceA);
    controller.setDraft('🌐');
    expect(controller.canSend, isTrue);
    controller.setDraft('🌐a');
    expect(controller.canSend, isFalse);
  });

  test(
    'changing physical device clears previous history and dedup state',
    () async {
      await controller.connectDevice(0, deviceA);
      radios[0].receive('Alt');
      await controller.disconnectSlot(0);
      await controller.connectDevice(0, deviceB);
      expect(controller.active.history, isEmpty);
      radios[0].receive('Neu');
      expect(controller.visibleMessages.single.text, 'Neu');
    },
  );

  test('all three requested protocol pairings are selectable', () async {
    await controller.setProtocol(1, MeshProtocol.meshtastic);
    expect(
      controller.slots.map((s) => s.endpoint.protocol),
      everyElement(MeshProtocol.meshtastic),
    );
    await controller.setProtocol(0, MeshProtocol.meshcore);
    await controller.setProtocol(1, MeshProtocol.meshcore);
    await controller.setProtocol(2, MeshProtocol.meshcore);
    expect(
      controller.slots.map((s) => s.endpoint.protocol),
      everyElement(MeshProtocol.meshcore),
    );
  });

  test(
    'failed disconnect keeps native device reserved until retry succeeds',
    () async {
      await controller.connectDevice(0, deviceA);
      radios[0].disconnectResult = Completer<void>();
      final disconnecting = controller.disconnectSlot(0);
      radios[0].disconnectResult!.completeError(
        StateError('Native disconnect failed'),
      );
      await disconnecting;
      await controller.connectDevice(1, deviceA);
      expect(radios[1].deviceId, isNull);
      radios[0].disconnectResult = null;
      await controller.disconnectSlot(0);
      await controller.connectDevice(1, deviceA);
      expect(radios[1].deviceId, deviceA.id);
    },
  );

  test(
    'scan stop failure is visible and prevents a native connection',
    () async {
      scanner.stopFailure = StateError('Native stop failed');
      await controller.stopScan();
      expect(controller.errorMessage, contains('nicht beendet'));
      await controller.connectDevice(0, deviceA);
      expect(radios[0].deviceId, isNull);
      expect(controller.errorMessage, contains('Native stop failed'));
    },
  );

  test(
    'protocol switch reserves device until error cleanup finishes',
    () async {
      await controller.connectDevice(0, deviceA);
      radios[0].status = RadioStatus.error;
      radios[0].disconnectResult = Completer<void>();
      final switching = controller.setProtocol(0, MeshProtocol.meshcore);
      await controller.connectDevice(1, deviceA);
      expect(radios[1].deviceId, isNull);
      expect(controller.slots[0].busy, isTrue);
      radios[0].disconnectResult!.complete();
      await switching;
      await controller.connectDevice(1, deviceA);
      expect(radios[1].deviceId, deviceA.id);
    },
  );
}
