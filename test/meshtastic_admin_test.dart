import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/generated/meshtastic/admin.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/channel.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/mesh.pb.dart' as pb;
import 'package:meshever/generated/meshtastic/portnums.pbenum.dart' as pb;
import 'package:meshever/radio/meshtastic_admin.dart';

void main() {
  test(
    'admin addresses only the local node and binds replies to its request',
    () async {
      late pb.ToRadio command;
      final admin = MeshtasticAdmin(
        localNode: 42,
        nextId: () => 99,
        write: (bytes, _) async => command = pb.ToRadio.fromBuffer(bytes),
      );
      addTearDown(admin.close);
      var finished = false;
      final response = admin
          .request(
            pb.AdminMessage(getOwnerRequest: true),
            responseMatches: (value) => value.hasGetOwnerResponse(),
          )
          .then((value) {
            finished = true;
            return value;
          });
      await Future<void>.delayed(Duration.zero);
      expect(command.packet.from, 0);
      expect(command.packet.to, 42);
      expect(command.packet.hopLimit, 0);
      expect(command.packet.decoded.wantResponse, isTrue);
      final owner = pb.AdminMessage(
        getOwnerResponse: pb.User(longName: 'Radio'),
      );
      admin.accept(_reply(owner, from: 7));
      admin.accept(_reply(owner, requestId: 98));
      admin.accept(_reply(pb.AdminMessage(getChannelResponse: pb.Channel())));
      await Future<void>.delayed(Duration.zero);
      expect(finished, isFalse);
      admin.accept(_reply(owner));
      expect((await response)!.getOwnerResponse.longName, 'Radio');
    },
  );

  test(
    'fresh passkey is included only in setters; routing denial fails',
    () async {
      final commands = <pb.ToRadio>[];
      final admin = MeshtasticAdmin(
        localNode: 42,
        nextId: () => 99,
        write: (bytes, _) async => commands.add(pb.ToRadio.fromBuffer(bytes)),
      );
      addTearDown(admin.close);
      final get = admin.request(
        pb.AdminMessage(getOwnerRequest: true),
        responseMatches: (value) => value.hasGetOwnerResponse(),
      );
      admin.accept(
        _reply(
          pb.AdminMessage(
            getOwnerResponse: pb.User(),
            sessionPasskey: List.filled(8, 13),
          ),
        ),
      );
      await get;
      final set = admin.request(
        pb.AdminMessage(setOwner: pb.User(longName: 'New')),
        mutation: true,
      );
      final failed = expectLater(set, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(
        pb.AdminMessage.fromBuffer(
          commands.last.packet.decoded.payload,
        ).sessionPasskey,
        List.filled(8, 13),
      );
      expect(commands.last.packet.decoded.wantResponse, isFalse);
      expect(commands.last.packet.wantAck, isTrue);
      admin.accept(_routing(pb.Routing_Error.NOT_AUTHORIZED));
      await failed;
    },
  );

  test(
    'setter waits for native write even after ACK, and propagates write failure',
    () async {
      final native = Completer<void>();
      final admin = MeshtasticAdmin(
        localNode: 42,
        nextId: () => 99,
        write: (_, _) => native.future,
      );
      addTearDown(admin.close);
      var finished = false;
      final result = admin
          .request(pb.AdminMessage(setOwner: pb.User()), mutation: true)
          .then((_) {
            finished = true;
          });
      final failed = expectLater(result, throwsStateError);
      admin.accept(_routing(pb.Routing_Error.NONE));
      await Future<void>.delayed(Duration.zero);
      expect(finished, isFalse);
      native.completeError(StateError('GATT failed'));
      await failed;
    },
  );

  test('disconnect cancels matching request and destroys session', () async {
    final admin = MeshtasticAdmin(
      localNode: 42,
      nextId: () => 99,
      write: (_, _) async {},
    );
    final result = admin.request(
      pb.AdminMessage(getOwnerRequest: true),
      responseMatches: (value) => value.hasGetOwnerResponse(),
    );
    final failed = expectLater(result, throwsStateError);
    admin.close();
    await failed;
    await expectLater(
      admin.request(pb.AdminMessage(getOwnerRequest: true)),
      throwsStateError,
    );
  });

  test('unanswered query expires and cannot be completed by a late reply', () {
    fakeAsync((async) {
      final admin = MeshtasticAdmin(
        localNode: 42,
        nextId: () => 99,
        write: (_, _) async {},
        timeout: const Duration(seconds: 2),
      );
      Object? error;
      unawaited(
        admin
            .request(
              pb.AdminMessage(getOwnerRequest: true),
              responseMatches: (value) => value.hasGetOwnerResponse(),
            )
            .then<void>(
              (_) {},
              onError: (Object value) {
                error = value;
              },
            ),
      );
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 2));
      expect(error, isA<TimeoutException>());
      admin.accept(_reply(pb.AdminMessage(getOwnerResponse: pb.User())));
      admin.close();
      async.flushMicrotasks();
    });
  });
}

pb.FromRadio _reply(
  pb.AdminMessage payload, {
  int from = 42,
  int requestId = 99,
}) => pb.FromRadio(
  packet: pb.MeshPacket(
    from: from,
    to: 0,
    decoded: pb.Data(
      portnum: pb.PortNum.ADMIN_APP,
      requestId: requestId,
      payload: payload.writeToBuffer(),
    ),
  ),
);

pb.FromRadio _routing(pb.Routing_Error error) => pb.FromRadio(
  packet: pb.MeshPacket(
    from: 42,
    to: 0,
    decoded: pb.Data(
      portnum: pb.PortNum.ROUTING_APP,
      requestId: 99,
      payload: pb.Routing(errorReason: error).writeToBuffer(),
    ),
  ),
);
