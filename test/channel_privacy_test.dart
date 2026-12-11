import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/radio/channel_privacy.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/meshtastic_session.dart';
import 'package:meshever/radio/radio_endpoint.dart';

List<int> hex(String value) => [
  for (var index = 0; index < value.length; index += 2)
    int.parse(value.substring(index, index + 2), radix: 16),
];

void main() {
  final private128 = hex('502efe8047e1abe98efccdf61b405a91');
  final private256 = hex(
    '502efe8047e1abe98efccdf61b405a91c1c278dd77f96ba0f6f4124aa7cb3be2',
  );
  final mtPrefix = hex('d4f1bb3a20290759f0bcffabcf4e69');
  final mcPublic = hex('8b3387e9c5cdea6ac9e5edbaa115cd72');

  test(
    'channel metadata defaults to unknown, never private by name or role',
    () {
      const channel = RadioChannel(index: 0, name: 'Private team');
      expect(channel.privacy, RadioChannelPrivacy.unknown);
      expect(ChannelPrivacy.meshtastic(null), RadioChannelPrivacy.unknown);
      expect(
        ChannelPrivacy.meshcore(name: 'Private team', key: null),
        RadioChannelPrivacy.unknown,
      );
    },
  );

  test(
    'Meshtastic no-key, all one-byte aliases and expanded public family are blocked',
    () {
      expect(ChannelPrivacy.meshtastic([]), RadioChannelPrivacy.public);
      for (var alias = 0; alias <= 255; alias++) {
        expect(
          ChannelPrivacy.meshtastic([alias]),
          RadioChannelPrivacy.public,
          reason: 'A one-byte alias is not a secret: $alias',
        );
        expect(
          ChannelPrivacy.meshtastic([...mtPrefix, alias]),
          RadioChannelPrivacy.public,
          reason: 'Expanded public alias $alias',
        );
      }
      for (final length in [16, 32]) {
        expect(
          ChannelPrivacy.meshtastic(List.filled(length, 0)),
          RadioChannelPrivacy.public,
        );
      }
    },
  );

  test('only valid nonpublic AES keys pass the Meshtastic assessment', () {
    expect(ChannelPrivacy.meshtastic(private128), RadioChannelPrivacy.private);
    expect(ChannelPrivacy.meshtastic(private256), RadioChannelPrivacy.private);
    for (final key in [
      List.filled(15, 8),
      List.filled(17, 8),
      List.filled(33, 8),
      [...private128.take(15), -1],
      [...private128.take(15), 256],
    ]) {
      expect(ChannelPrivacy.meshtastic(key), RadioChannelPrivacy.unknown);
    }
  });

  test('MeshCore Public key stays public under any display name', () {
    for (final name in ['Public', 'Secret rescue team', '#private', '']) {
      expect(
        ChannelPrivacy.meshcore(name: name, key: mcPublic),
        RadioChannelPrivacy.public,
      );
      expect(
        ChannelPrivacy.meshcore(name: name, key: List.filled(16, 0)),
        RadioChannelPrivacy.public,
      );
    }
    expect(
      ChannelPrivacy.meshcore(name: 'Empty', key: []),
      RadioChannelPrivacy.public,
    );
    expect(
      ChannelPrivacy.meshcore(name: 'Private', key: private256),
      RadioChannelPrivacy.unknown,
    );
  });

  test(
    'MeshCore hashtag keys use exact case-sensitive UTF-8 including hash sign',
    () {
      // First vector is published in the official companion protocol. Other
      // vectors were independently calculated using Python hashlib SHA-256.
      final vectors = {
        '#test': '9cd8fcf22a47333b591d96a2b848b73f',
        '#Test': 'a93ffb88d444ada6c8cee147a1310886',
        '#münchen': '16286485addb6bbe0ca9be00ab977f37',
      };
      for (final entry in vectors.entries) {
        expect(
          ChannelPrivacy.meshcore(name: entry.key, key: hex(entry.value)),
          RadioChannelPrivacy.public,
        );
      }
      // A label alone is not evidence that its configured key is public.
      for (final name in ['Public', '#test', 'Private team']) {
        expect(
          ChannelPrivacy.meshcore(name: name, key: private128),
          RadioChannelPrivacy.private,
        );
      }
    },
  );

  test(
    'copying known public keys between protocols does not make them private',
    () {
      expect(ChannelPrivacy.meshtastic(mcPublic), RadioChannelPrivacy.public);
      expect(
        ChannelPrivacy.meshcore(name: 'Custom', key: [...mtPrefix, 1]),
        RadioChannelPrivacy.public,
      );
    },
  );

  test(
    'Meshtastic maps true primary/secondary keys and updates authoritative readback',
    () {
      final session = MeshtasticSession(1);
      void channel(
        int index,
        String name,
        List<int>? key,
        pb.Channel_Role role,
      ) {
        session.accept(
          pb.FromRadio(
            channel: pb.Channel(
              index: index,
              role: role,
              settings: key == null
                  ? null
                  : pb.ChannelSettings(name: name, psk: key),
            ),
          ),
        );
      }

      channel(0, 'Public', private128, pb.Channel_Role.PRIMARY);
      channel(1, 'Secret team', [1], pb.Channel_Role.SECONDARY);
      channel(2, 'Missing', null, pb.Channel_Role.SECONDARY);
      channel(3, 'Inherited', [], pb.Channel_Role.SECONDARY);
      channel(4, 'Disabled', private256, pb.Channel_Role.DISABLED);
      expect(session.channels.map((channel) => channel.privacy), [
        RadioChannelPrivacy.private,
        RadioChannelPrivacy.public,
        RadioChannelPrivacy.unknown,
        RadioChannelPrivacy.public,
      ]);
      // An empty secondary PSK can inherit the primary in some firmware. The
      // strict bridge policy requires an explicit key instead of assuming that.
      channel(0, 'Renamed', [2], pb.Channel_Role.PRIMARY);
      expect(session.channels.first.privacy, RadioChannelPrivacy.public);
      channel(1, 'Secret team', private256, pb.Channel_Role.SECONDARY);
      expect(session.channels[1].privacy, RadioChannelPrivacy.private);
    },
  );

  test(
    'MeshCore discovery exposes only classified metadata from actual key bytes',
    () {
      MeshCoreChannel channel(String name, List<int> key) {
        final encodedName = utf8.encode(name);
        return MeshCoreProtocol.parseChannel([
          MeshCoreProtocol.channelInfo,
          0,
          ...encodedName,
          ...List.filled(32 - encodedName.length, 0),
          ...key,
        ]);
      }

      final public = channel('Private by name only', mcPublic);
      expect(public.privacy, RadioChannelPrivacy.public);
      expect(public.isConfigured, isTrue);
      expect(public.hasKey, isTrue);
      expect(
        channel('#test', hex('9cd8fcf22a47333b591d96a2b848b73f')).privacy,
        RadioChannelPrivacy.public,
      );
      final own = channel('Public', private128);
      expect(own.index, 0);
      expect(own.privacy, RadioChannelPrivacy.private);
      final empty = channel('', List.filled(16, 0));
      expect(empty.isConfigured, isFalse);
      expect(empty.privacy, RadioChannelPrivacy.public);
    },
  );
}
