import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'radio_endpoint.dart';

/// Key assessment for the bridge's private-channel requirement. No keys are
/// retained, and neither a channel's role nor its display name proves secrecy.
/// "Private" means a supported nonzero key not recognized as publicly known;
/// it cannot detect a custom key that was published or a renamed hashtag key.
///
/// Protocol facts (not client implementation):
/// https://github.com/meshtastic/protobufs/blob/master/meshtastic/channel.proto
/// https://meshtastic.org/docs/configuration/radio/channels/#psk
/// https://github.com/meshcore-dev/MeshCore/blob/main/docs/companion_protocol.md#channel-types
abstract final class ChannelPrivacy {
  // Meshtastic's one-byte aliases expand to this fixed 15-byte prefix and an
  // index byte. Reject the complete predictable family, including suffix zero.
  static const _meshtasticPublicPrefix = [
    0xd4,
    0xf1,
    0xbb,
    0x3a,
    0x20,
    0x29,
    0x07,
    0x59,
    0xf0,
    0xbc,
    0xff,
    0xab,
    0xcf,
    0x4e,
    0x69,
  ];
  static const _meshcorePublicKey = [
    0x8b,
    0x33,
    0x87,
    0xe9,
    0xc5,
    0xcd,
    0xea,
    0x6a,
    0xc9,
    0xe5,
    0xed,
    0xba,
    0xa1,
    0x15,
    0xcd,
    0x72,
  ];

  static RadioChannelPrivacy meshtastic(List<int>? key) {
    if (key == null || !_validBytes(key)) return RadioChannelPrivacy.unknown;
    if (key.isEmpty || key.length == 1 || _allZero(key)) {
      return RadioChannelPrivacy.public;
    }
    if (key.length != 16 && key.length != 32) {
      return RadioChannelPrivacy.unknown;
    }
    return _knownPublic(key)
        ? RadioChannelPrivacy.public
        : RadioChannelPrivacy.private;
  }

  static RadioChannelPrivacy meshcore({
    required String name,
    required List<int>? key,
  }) {
    if (key == null || !_validBytes(key)) return RadioChannelPrivacy.unknown;
    if (key.isEmpty || _allZero(key)) return RadioChannelPrivacy.public;
    if (key.length != 16) return RadioChannelPrivacy.unknown;
    if (_knownPublic(key)) return RadioChannelPrivacy.public;
    // The wire convention hashes the complete, case-sensitive UTF-8 name,
    // including '#'. Hashing itself is performed by Dart's standard package.
    if (name.startsWith('#') &&
        _equal(key, sha256.convert(utf8.encode(name)).bytes.sublist(0, 16))) {
      return RadioChannelPrivacy.public;
    }
    return RadioChannelPrivacy.private;
  }

  static bool _validBytes(List<int> key) =>
      key.every((byte) => byte >= 0 && byte <= 255);
  static bool _allZero(List<int> key) => key.every((byte) => byte == 0);
  static bool _equal(List<int> first, List<int> second) =>
      first.length == second.length &&
      List.generate(
        first.length,
        (index) => index,
      ).every((index) => first[index] == second[index]);

  // A known public 128-bit key remains public when copied to the other
  // protocol. It is never rescued by a custom channel name or primary role.
  static bool _knownPublic(List<int> key) =>
      key.length == 16 &&
      (_equal(key, _meshcorePublicKey) ||
          _equal(key.sublist(0, 15), _meshtasticPublicPrefix));
}
