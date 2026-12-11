import 'dart:async';

import '../generated/meshtastic/admin.pb.dart' as pb;
import '../generated/meshtastic/mesh.pb.dart' as pb;
import '../generated/meshtastic/portnums.pbenum.dart' as pb;

/// Local BLE administration implemented from the official protobuf contract.
/// Nothing here addresses another mesh node or retains keys across connections.
class MeshtasticAdmin {
  MeshtasticAdmin({
    required this.localNode,
    required this.nextId,
    required this.write,
    this.timeout = const Duration(seconds: 20),
  });

  final int localNode;
  final int Function() nextId;

  /// The transport must recheck [isCurrent] immediately before a queued GATT
  /// write. A timeout must not leave an unwritten setter alive in that queue.
  final Future<void> Function(List<int> bytes, bool Function() isCurrent) write;
  final Duration timeout;
  final Map<int, _AdminRequest> _pending = {};
  List<int> _passkey = const [];
  bool _closed = false;

  Future<pb.AdminMessage?> request(
    pb.AdminMessage message, {
    bool Function(pb.AdminMessage)? responseMatches,
    bool mutation = false,
  }) async {
    if (_closed) throw StateError('Geräteverbindung wurde beendet.');
    final id = nextId();
    if (mutation) message.sessionPasskey = List.of(_passkey);
    final request = _AdminRequest(responseMatches);
    _pending[id] = request;
    final result = request.result.future.timeout(
      timeout,
      onTimeout: () {
        request.cancelled = true;
        throw TimeoutException(
          'Das Gerät hat die Einstellungsanfrage nicht bestätigt.',
        );
      },
    );
    // A reply or disconnect can precede the native GATT write completion.
    unawaited(result.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
    try {
      await write(
        pb.ToRadio(
          packet: pb.MeshPacket(
            id: id,
            from: 0,
            to: localNode,
            channel: 0,
            hopLimit: 0,
            wantAck: true,
            decoded: pb.Data(
              portnum: pb.PortNum.ADMIN_APP,
              payload: message.writeToBuffer(),
              wantResponse: responseMatches != null,
            ),
          ),
        ).writeToBuffer(),
        () =>
            !_closed && !request.cancelled && identical(_pending[id], request),
      ).timeout(
        timeout,
        onTimeout: () {
          request.cancelled = true;
          throw TimeoutException(
            'Der Einstellungsauftrag konnte nicht rechtzeitig übertragen werden.',
          );
        },
      );
      return await result;
    } finally {
      request.cancelled = true;
      _pending.remove(id);
      if (!request.result.isCompleted) {
        request.result.completeError(
          StateError('Einstellungsanfrage wurde beendet.'),
        );
      }
    }
  }

  void accept(pb.FromRadio incoming) {
    if (_closed) return;
    if (incoming.hasQueueStatus() && incoming.queueStatus.res != 0) {
      final request = _pending[incoming.queueStatus.meshPacketId];
      if (request != null && !request.result.isCompleted) {
        request.result.completeError(
          StateError('Das Gerät hat die Einstellungsanfrage abgelehnt.'),
        );
      }
    }
    if (!incoming.hasPacket()) return;
    final packet = incoming.packet;
    if (!packet.hasDecoded() ||
        packet.from != localNode ||
        (packet.to != 0 && packet.to != localNode) ||
        packet.viaMqtt) {
      return;
    }
    final data = packet.decoded;
    final request = _pending[data.requestId];
    if (request == null || request.result.isCompleted) return;
    try {
      if (data.portnum == pb.PortNum.ROUTING_APP) {
        final routing = pb.Routing.fromBuffer(data.payload);
        if (routing.errorReason != pb.Routing_Error.NONE) {
          request.result.completeError(
            StateError(
              'Geräteeinstellung abgelehnt: ${routing.errorReason.name}.',
            ),
          );
        } else if (request.responseMatches == null) {
          request.result.complete();
        }
      } else if (data.portnum == pb.PortNum.ADMIN_APP) {
        final response = pb.AdminMessage.fromBuffer(data.payload);
        if (request.responseMatches?.call(response) != true) return;
        if (response.sessionPasskey.length <= 8) {
          _passkey = List.of(response.sessionPasskey);
        }
        request.result.complete(response);
      }
    } catch (_) {
      // Ignore malformed or unrelated replies; the matching request can recover.
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _passkey = const [];
    for (final request in _pending.values) {
      request.cancelled = true;
      if (!request.result.isCompleted) {
        request.result.completeError(
          StateError('Verbindung während der Geräteeinstellung getrennt.'),
        );
      }
    }
    _pending.clear();
  }
}

class _AdminRequest {
  _AdminRequest(this.responseMatches);
  final bool Function(pb.AdminMessage)? responseMatches;
  final result = Completer<pb.AdminMessage?>();
  bool cancelled = false;
}
