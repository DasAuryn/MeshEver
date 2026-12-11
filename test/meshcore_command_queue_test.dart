import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_command_queue.dart';
import 'package:meshever/radio/meshcore_protocol.dart';

void main() {
  test(
    'a response cannot advance the queue while native write is pending',
    () async {
      final firstWrite = Completer<void>();
      final writes = <List<int>>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) {
          writes.add(frame);
          return writes.length == 1 ? firstWrite.future : Future.value();
        },
      );
      addTearDown(queue.close);
      var completed = false;
      final first = queue.send([3, 1], responses: {0}).then((reply) {
        completed = true;
        return reply;
      });
      final second = queue.send([3, 2], responses: {0});
      queue.accept([0]);
      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);
      expect(writes, [
        [3, 1],
      ]);
      firstWrite.complete();
      expect(await first, [0]);
      await Future<void>.delayed(Duration.zero);
      expect(writes, [
        [3, 1],
        [3, 2],
      ]);
      queue.accept([0]);
      await second;
    },
  );

  test(
    'native write failure after firmware reply fails this and queued sends',
    () async {
      final write = Completer<void>();
      final writes = <List<int>>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) {
          writes.add(frame);
          return write.future;
        },
      );
      final first = queue.send([3, 1], responses: {0});
      final second = queue.send([3, 2], responses: {0});
      final checks = Future.wait([
        expectLater(first, throwsStateError),
        expectLater(second, throwsStateError),
      ]);
      queue.accept([0]);
      write.completeError(StateError('native write failed'));
      await checks;
      expect(writes, [
        [3, 1],
      ]);
    },
  );

  test(
    'commands wait for matching firmware reply, not just the BLE write',
    () async {
      final writes = <List<int>>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) async {
          writes.add(frame);
        },
      );
      addTearDown(queue.close);
      final first = queue.send([1], responses: {5});
      final second = queue.send([3], responses: {0});
      await Future<void>.delayed(Duration.zero);
      expect(writes, [
        [1],
      ]);
      queue.accept([MeshCoreProtocol.messageWaiting]);
      queue.accept([0]); // Unrelated OK must not acknowledge APP_START.
      expect(writes, [
        [1],
      ]);
      queue.accept([5]);
      expect(await first, [5]);
      await Future<void>.delayed(Duration.zero);
      expect(writes, [
        [1],
        [3],
      ]);
      queue.accept([0]);
      expect(await second, [0]);
    },
  );

  test('contact enumeration holds the queue until the end frame', () async {
    final writes = <List<int>>[];
    final contacts = <List<int>>[];
    final queue = MeshCoreCommandQueue(
      write: (frame) async {
        writes.add(frame);
      },
    );
    addTearDown(queue.close);
    final list = queue.send(
      [4],
      responses: {4},
      intermediate: {2, 3},
      onIntermediate: contacts.add,
    );
    final next = queue.send([0x0a], responses: {0x0a});
    queue.accept([2, 1, 0, 0, 0]);
    queue.accept([3, 42]);
    await Future<void>.delayed(Duration.zero);
    expect(writes, [
      [4],
    ]);
    expect(contacts.length, 2);
    queue.accept([4, 0, 0, 0, 0]);
    await list;
    await Future<void>.delayed(Duration.zero);
    expect(writes, [
      [4],
      [0x0a],
    ]);
    queue.accept([0x0a]);
    await next;
  });

  test(
    'firmware errors fail the operation and permit the next command',
    () async {
      final queue = MeshCoreCommandQueue(write: (_) async {});
      addTearDown(queue.close);
      final failed = queue.send([3], responses: {0});
      final expectation = expectLater(
        failed,
        throwsA(
          isA<MeshCoreCommandException>().having(
            (error) => error.code,
            'error code',
            3,
          ),
        ),
      );
      queue.accept([1, 3]);
      await expectation;
      final next = queue.send([3], responses: {0});
      queue.accept([0]);
      expect(await next, [0]);
    },
  );

  test(
    'timeout poisons the session so late OK cannot confirm another send',
    () async {
      final writes = <List<int>>[];
      final errors = <Object>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) async {
          writes.add(frame);
        },
        timeout: const Duration(milliseconds: 10),
        onFatalError: errors.add,
      );
      final first = queue.send([3, 1], responses: {0});
      final second = queue.send([3, 2], responses: {0});
      await Future.wait([
        expectLater(first, throwsA(isA<TimeoutException>())),
        expectLater(second, throwsA(isA<TimeoutException>())),
      ]);
      queue.accept([0]);
      expect(writes, [
        [3, 1],
      ]);
      expect(errors.single, isA<TimeoutException>());
      await expectLater(
        queue.send([3, 3], responses: {0}),
        throwsA(isA<TimeoutException>()),
      );
    },
  );

  test(
    'disconnect fails both active and queued operations without writing more',
    () async {
      final writes = <List<int>>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) async {
          writes.add(frame);
        },
      );
      final first = queue.send([3, 1], responses: {0});
      final second = queue.send([3, 2], responses: {0});
      final checks = Future.wait([
        expectLater(first, throwsStateError),
        expectLater(second, throwsStateError),
      ]);
      queue.close();
      await checks;
      expect(writes, [
        [3, 1],
      ]);
    },
  );

  test('a failed BLE write is never reported as a successful send', () async {
    final queue = MeshCoreCommandQueue(
      write: (_) async {
        throw StateError('Bluetooth write failed');
      },
    );
    await expectLater(queue.send([3], responses: {0}), throwsStateError);
    await expectLater(queue.send([3], responses: {0}), throwsStateError);
  });

  test(
    'expired queued bridge command is skipped without poisoning the session',
    () async {
      final writes = <List<int>>[];
      final fatal = <Object>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) async => writes.add(frame),
        onFatalError: fatal.add,
      );
      final first = queue.send([3, 1], responses: {0});
      var current = true;
      final bridge = queue.send(
        [3, 2],
        responses: {0},
        canWrite: () => current,
      );
      final cancelled = expectLater(bridge, throwsStateError);
      final after = queue.send([3, 3], responses: {0});
      current = false;
      queue.accept([0]);
      await first;
      await cancelled;
      await Future<void>.delayed(Duration.zero);
      expect(writes, [
        [3, 1],
        [3, 3],
      ]);
      expect(fatal, isEmpty);
      queue.accept([0]);
      await after;
      queue.close();
    },
  );

  test(
    'a throwing validity callback fails only the unwritten command',
    () async {
      final writes = <List<int>>[];
      final fatal = <Object>[];
      final queue = MeshCoreCommandQueue(
        write: (frame) async => writes.add(frame),
        onFatalError: fatal.add,
      );
      await expectLater(
        queue.send(
          [3, 1],
          responses: {0},
          canWrite: () => throw StateError('expired'),
        ),
        throwsStateError,
      );
      expect(writes, isEmpty);
      expect(fatal, isEmpty);
      final next = queue.send([3, 2], responses: {0}, canWrite: () => true);
      queue.accept([0]);
      await next;
      expect(writes, [
        [3, 2],
      ]);
      queue.close();
    },
  );
}
