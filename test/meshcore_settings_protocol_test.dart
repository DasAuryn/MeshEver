import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_protocol.dart';

void main() {
  test(
    'fixed coordinates use signed microdegrees without an ignored altitude',
    () {
      final frame = MeshCoreProtocol.setAdvertPosition(
        latitude: -33.1234567,
        longitude: 151.6543214,
      );
      expect(frame.length, 9);
      expect(frame.first, 14);
      final values = ByteData.sublistView(Uint8List.fromList(frame));
      expect(values.getInt32(1, Endian.little), -33123457);
      expect(values.getInt32(5, Endian.little), 151654321);
      expect(MeshCoreProtocol.setAdvertPosition(latitude: 0, longitude: 0), [
        14,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
      ]);
      for (final latitude in [90.1, -90.1, double.infinity, double.nan]) {
        expect(
          () => MeshCoreProtocol.setAdvertPosition(
            latitude: latitude,
            longitude: 0,
          ),
          throwsFormatException,
        );
      }
      expect(
        () => MeshCoreProtocol.setAdvertPosition(latitude: 0, longitude: 180.1),
        throwsFormatException,
      );
    },
  );

  test(
    'GPS capability is discovered from exact reported custom-variable values',
    () {
      expect(MeshCoreProtocol.getCustomVariables(), [40]);
      expect(MeshCoreProtocol.setGpsEnabled(true), [41, 103, 112, 115, 58, 49]);
      expect(MeshCoreProtocol.setGpsEnabled(false), [
        41,
        103,
        112,
        115,
        58,
        48,
      ]);
      for (final (value, enabled) in [
        ('gps:1', true),
        ('battery:4.1,gps:0', false),
        ('', null),
        ('gps_interval:30', null),
        ('gps:on', null),
        ('gps:1,gps:0', null),
      ]) {
        expect(
          MeshCoreProtocol.parseGpsEnabled([21, ...utf8.encode(value)]),
          enabled,
        );
      }
      expect(
        () => MeshCoreProtocol.parseGpsEnabled([0]),
        throwsFormatException,
      );
    },
  );

  test('name command validates UTF-8 bytes before firmware truncation', () {
    expect(MeshCoreProtocol.setName('Fünk'), [8, 70, 195, 188, 110, 107]);
    expect(() => MeshCoreProtocol.setName('ä' * 16), throwsFormatException);
    expect(() => MeshCoreProtocol.setName(''), throwsFormatException);
    expect(() => MeshCoreProtocol.setName('A\u0000B'), throwsFormatException);
  });

  test(
    'LoRa wire units and preserved repeat flag match companion firmware',
    () {
      expect(
        MeshCoreProtocol.setRadioParameters(
          frequency: 869.525,
          bandwidth: 250,
          spreadingFactor: 11,
          codingRate: 5,
          repeatEnabled: true,
        ),
        [11, 0x95, 0x44, 0x0d, 0, 0x90, 0xd0, 3, 0, 11, 5, 1],
      );
      for (final frequency in [149.9, 2500.1, double.nan, double.infinity]) {
        expect(
          () => MeshCoreProtocol.setRadioParameters(
            frequency: frequency,
            bandwidth: 250,
            spreadingFactor: 11,
            codingRate: 5,
          ),
          throwsFormatException,
        );
      }
      expect(MeshCoreProtocol.setTxPower(-9, maximum: 22), [12, 247]);
      expect(
        () => MeshCoreProtocol.setTxPower(23, maximum: 22),
        throwsFormatException,
      );
    },
  );

  test('channel commands are fixed length and keys are validated', () {
    final key = List.generate(16, (index) => index);
    final frame = MeshCoreProtocol.setChannel(index: 2, name: 'Team', key: key);
    expect(frame.length, 50);
    expect(frame.take(6), [32, 2, 84, 101, 97, 109]);
    expect(frame.sublist(6, 34), everyElement(0));
    expect(frame.sublist(34), key);
    expect(
      () => MeshCoreProtocol.setChannel(index: 2, name: 'Team', key: [1]),
      throwsFormatException,
    );
    expect(
      () => MeshCoreProtocol.setChannel(index: 2, name: 'ä' * 16, key: key),
      throwsFormatException,
    );
    expect(
      MeshCoreProtocol.setChannel(
        index: 2,
        name: '',
        key: List.filled(16, 0),
      ).skip(2),
      everyElement(0),
    );
    final reply = [MeshCoreProtocol.channelInfo, ...frame.skip(1)];
    expect(MeshCoreProtocol.parseChannelKey(reply), key);
    expect(
      () => MeshCoreProtocol.parseChannelKey(reply).add(0),
      throwsUnsupportedError,
    );
    expect(
      () => MeshCoreProtocol.parseChannelKey(reply.sublist(0, 49)),
      throwsFormatException,
    );
  });

  test('settings self response includes signed power and own position', () {
    final bytes = Uint8List(58 + 4);
    final view = ByteData.sublistView(bytes);
    bytes[0] = MeshCoreProtocol.selfInfo;
    bytes[2] = 247;
    bytes[3] = 22;
    bytes[44] = 4;
    bytes[45] = 1;
    bytes[46] = 0x26;
    bytes[47] = 1;
    view.setInt32(36, 52520008, Endian.little);
    view.setInt32(40, 13404954, Endian.little);
    view.setUint32(48, 869525, Endian.little);
    view.setUint32(52, 250000, Endian.little);
    bytes[56] = 11;
    bytes[57] = 5;
    bytes.setRange(58, 62, utf8.encode('Test'));
    final self = MeshCoreProtocol.parseSelfInfo(bytes);
    expect(self.txPower, -9);
    expect(self.maxTxPower, 22);
    expect(self.latitude, 52.520008);
    expect(self.longitude, 13.404954);
    expect(self.name, 'Test');
    expect(
      MeshCoreProtocol.setAdvertLocationPolicy(
        current: self,
        sharePosition: false,
      ),
      [38, 1, 0x26, 0, 4],
    );
  });

  test(
    'repeat state is retained only when reported by v9 or newer firmware',
    () {
      final bytes = List.filled(81, 0);
      bytes[0] = MeshCoreProtocol.deviceInfo;
      bytes[1] = 9;
      bytes[3] = 8;
      bytes[80] = 1;
      expect(MeshCoreProtocol.parseDeviceInfo(bytes).repeatEnabled, isTrue);
      bytes[80] = 0;
      expect(MeshCoreProtocol.parseDeviceInfo(bytes).repeatEnabled, isFalse);
      bytes[1] = 8;
      expect(MeshCoreProtocol.parseDeviceInfo(bytes).repeatEnabled, isNull);
    },
  );
}
