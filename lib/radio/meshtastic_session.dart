import 'dart:convert';

import '../generated/meshtastic/channel.pb.dart' as pb;
import '../generated/meshtastic/config.pb.dart' as pb;
import '../generated/meshtastic/mesh.pb.dart' as pb;
import '../generated/meshtastic/portnums.pbenum.dart' as pb;
import 'channel_privacy.dart';
import 'radio_endpoint.dart';

/// Protocol state for one radio. It contains no Bluetooth or app lifecycle code.
class MeshtasticSession {
  MeshtasticSession(this.configurationId);

  final int configurationId;
  final Map<int, pb.NodeInfo> _nodes = {};
  final Map<int, pb.Channel> _channels = {};
  final Set<int> _unverifiedChannels = {};
  int? localNode;
  pb.Config_LoRaConfig? lora;
  String? firmwareVersion;
  bool configurationComplete = false;

  static String nodeId(int number) =>
      '!${number.toRadixString(16).padLeft(8, '0')}';

  pb.Position? get localPosition {
    final node = _nodes[localNode];
    return node?.hasPosition() == true
        ? pb.Position.fromBuffer(node!.position.writeToBuffer())
        : null;
  }

  /// Explicit local settings readback is authoritative even after removing a
  /// fixed position or when the saved position carries no recent timestamp.
  void updateLocalPosition(pb.Position? position) {
    final number = localNode;
    if (number == null) return;
    final old = _nodes[number];
    final node = old == null
        ? pb.NodeInfo(num: number)
        : pb.NodeInfo.fromBuffer(old.writeToBuffer());
    if (position == null) {
      node.clearPosition();
    } else {
      node.position = pb.Position.fromBuffer(position.writeToBuffer());
    }
    _nodes[number] = node;
  }

  List<int>? publicKeyFor(int number) {
    final key = _nodes[number]?.user.publicKey;
    return key?.length == 32 ? List<int>.of(key!) : null;
  }

  bool channelUsesAead(int index) =>
      _channels[index]?.settings.useAead ?? false;

  /// A mutating channel request can succeed even if its later readback fails.
  /// Keep bridge eligibility unknown until an authoritative channel arrives.
  void invalidateChannelPrivacy(int index) => _unverifiedChannels.add(index);

  /// Apply the authoritative result of a local owner settings read.
  void updateOwner(pb.User owner) {
    final number = localNode;
    if (number == null) return;
    final previous = _nodes[number];
    final node = previous == null
        ? pb.NodeInfo(num: number)
        : pb.NodeInfo.fromBuffer(previous.writeToBuffer());
    node.user = pb.User.fromBuffer(owner.writeToBuffer());
    _nodes[number] = node;
  }

  List<RadioChannel> get channels {
    final result =
        _channels.values
            .where((value) => value.role != pb.Channel_Role.DISABLED)
            .map(
              (value) => RadioChannel(
                index: value.index,
                privacy: _unverifiedChannels.contains(value.index)
                    ? RadioChannelPrivacy.unknown
                    : ChannelPrivacy.meshtastic(
                        value.hasSettings() ? value.settings.psk : null,
                      ),
                name: value.settings.name.trim().isNotEmpty
                    ? value.settings.name
                    : value.role == pb.Channel_Role.PRIMARY
                    ? 'Primärkanal'
                    : 'Kanal ${value.index}',
                nameKind: value.settings.name.trim().isNotEmpty
                    ? RadioChannelNameKind.custom
                    : value.role == pb.Channel_Role.PRIMARY
                    ? RadioChannelNameKind.primary
                    : RadioChannelNameKind.fallback,
              ),
            )
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));
    return List.unmodifiable(result);
  }

  List<RadioNode> get nodes {
    final result =
        _nodes.values.map((value) {
          final position = value.hasPosition() ? value.position : null;
          final latitude = (position?.latitudeI ?? 0) / 1e7;
          final longitude = (position?.longitudeI ?? 0) / 1e7;
          final located =
              position != null &&
              position.hasLatitudeI() &&
              position.hasLongitudeI() &&
              latitude.abs() <= 90 &&
              longitude.abs() <= 180;
          return RadioNode(
            id: nodeId(value.num),
            name: _name(value.num),
            shortName: value.user.shortName.isEmpty
                ? null
                : value.user.shortName,
            lastSeen: value.lastHeard == 0
                ? null
                : DateTime.fromMillisecondsSinceEpoch(value.lastHeard * 1000),
            latitude: located ? latitude : null,
            longitude: located ? longitude : null,
            isSelf: value.num == localNode,
          );
        }).toList()..sort((a, b) {
          if (a.isSelf != b.isSelf) return a.isSelf ? -1 : 1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    return List.unmodifiable(result);
  }

  String? get summary {
    final config = lora;
    if (config == null) return null;
    final mode = config.usePreset
        ? config.modemPreset.name.replaceAll('_', ' ')
        : 'SF${config.spreadFactor} · BW ${config.bandwidth}';
    return '${config.region.name} · $mode';
  }

  /// Returns text messages only. Other packet types update local node state.
  RadioMessage? accept(
    pb.FromRadio incoming, {
    DateTime? now,
    bool isAppEcho = false,
  }) {
    if (incoming.hasMetadata()) {
      firmwareVersion = incoming.metadata.firmwareVersion;
    }
    if (incoming.hasMyInfo()) {
      final number = incoming.myInfo.myNodeNum;
      if (_validNode(number)) localNode = number;
    }
    if (incoming.hasNodeInfo()) _mergeNode(incoming.nodeInfo);
    if (incoming.hasChannel()) {
      final value = incoming.channel;
      if (value.index >= 0 && value.index < 8) {
        _channels[value.index] = value;
        _unverifiedChannels.remove(value.index);
      }
    }
    if (incoming.hasConfig() && incoming.config.hasLora()) {
      lora = incoming.config.lora;
    }
    if (incoming.hasConfigCompleteId() &&
        incoming.configCompleteId == configurationId) {
      configurationComplete = true;
    }
    if (!incoming.hasPacket()) return null;
    final packet = incoming.packet;
    if (!packet.hasDecoded() || !_validNode(packet.from)) return null;

    // Parse before mutating state: a malformed payload cannot damage the NodeDB.
    final data = packet.decoded;
    String? text;
    pb.User? user;
    pb.Position? position;
    try {
      if (data.portnum == pb.PortNum.TEXT_MESSAGE_APP) {
        text = utf8.decode(data.payload);
        if (text.trim().isEmpty ||
            data.payload.length > pb.Constants.DATA_PAYLOAD_LEN.value ||
            // Canned Messages can append BEL to trigger external notifications.
            text.runes.any(
              (r) => r < 32 && r != 7 && r != 9 && r != 10 && r != 13,
            )) {
          return null;
        }
      } else if (data.portnum == pb.PortNum.NODEINFO_APP) {
        user = pb.User.fromBuffer(data.payload);
      } else if (data.portnum == pb.PortNum.POSITION_APP) {
        position = pb.Position.fromBuffer(data.payload);
        if (!_validPosition(position)) position = null;
      }
    } on FormatException {
      return null;
    } catch (_) {
      return null;
    }
    final old = _nodes[packet.from];
    if (old != null || text != null || user != null || position != null) {
      final node = old == null
          ? pb.NodeInfo(num: packet.from)
          : pb.NodeInfo.fromBuffer(old.writeToBuffer());
      if (packet.rxTime >= node.lastHeard) {
        node.lastHeard = packet.rxTime;
      }
      if (packet.rxTime == 0 || packet.rxTime >= (old?.lastHeard ?? 0)) {
        if (user != null) {
          final mergedUser = pb.User.fromBuffer(node.user.writeToBuffer());
          mergedUser.mergeFromMessage(user);
          node.user = mergedUser;
        }
        if (position != null &&
            (position.time == 0 || position.time >= node.position.time)) {
          node.position = position;
        }
      }
      _nodes[packet.from] = node;
    }
    if (text == null) return null;
    return RadioMessage(
      id: '${packet.from}:${packet.id}',
      sender: _name(packet.from),
      senderId: nodeId(packet.from),
      recipientId: packet.to == 0xffffffff ? null : nodeId(packet.to),
      channel: packet.channel,
      text: text,
      receivedAt: packet.rxTime == 0
          ? now ?? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(packet.rxTime * 1000),
      isDirect: packet.to != 0xffffffff,
      isSelf: packet.from == localNode,
      isDeviceOriginated: packet.from == localNode && !isAppEcho,
      viaMqtt: packet.viaMqtt,
      radioMessageId: packet.id == 0 ? null : packet.id,
      replyId: data.replyId == 0 ? null : data.replyId,
    );
  }

  void _mergeNode(pb.NodeInfo value) {
    if (!_validNode(value.num)) return;
    final old = _nodes[value.num];
    if (old == null) {
      _nodes[value.num] = pb.NodeInfo.fromBuffer(value.writeToBuffer());
      return;
    }
    final update = pb.NodeInfo.fromBuffer(value.writeToBuffer());
    if (update.hasPosition() && !_validPosition(update.position)) {
      update.clearPosition();
    }
    if (update.hasPosition() &&
        old.hasPosition() &&
        old.position.time > update.position.time) {
      update.clearPosition();
    }
    if (old.lastHeard > value.lastHeard) {
      update.clearLastHeard();
      if (old.hasUser()) update.clearUser();
      if (old.hasPosition()) update.clearPosition();
    }
    final merged = pb.NodeInfo.fromBuffer(old.writeToBuffer());
    if (update.hasPosition()) merged.clearPosition();
    merged.mergeFromMessage(update);
    _nodes[value.num] = merged;
  }

  String _name(int number) {
    final user = _nodes[number]?.user;
    if (user != null && user.longName.trim().isNotEmpty) return user.longName;
    if (user != null && user.shortName.trim().isNotEmpty) return user.shortName;
    return nodeId(number);
  }

  static bool _validNode(int value) => value > 0 && value < 0xffffffff;

  static bool _validPosition(pb.Position value) =>
      value.hasLatitudeI() &&
      value.hasLongitudeI() &&
      value.latitudeI.abs() <= 900000000 &&
      value.longitudeI.abs() <= 1800000000;
}
