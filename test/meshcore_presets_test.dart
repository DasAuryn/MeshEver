import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/radio/meshcore_presets.dart';
import 'package:meshever/radio/meshcore_protocol.dart';
import 'package:meshever/radio/radio_settings.dart';

void main() {
  test('every offline community preset fits the companion wire format', () {
    expect(meshCoreRadioPresets, hasLength(26));
    expect(meshCoreRadioPresets.map((p) => p.id).toSet(), hasLength(26));
    for (final preset in meshCoreRadioPresets) {
      final frame = MeshCoreProtocol.setRadioParameters(
        frequency: preset.frequencyMhz,
        bandwidth: preset.bandwidthKhz,
        spreadingFactor: preset.spreadingFactor,
        codingRate: preset.codingRate,
      );
      final data = ByteData.sublistView(Uint8List.fromList(frame));
      expect(
        data.getUint32(1, Endian.little),
        (preset.frequencyMhz * 1000).round(),
      );
      expect(
        data.getUint32(5, Endian.little),
        (preset.bandwidthKhz * 1000).round(),
      );
      if (preset.pathHashSize != null) {
        expect(MeshCoreProtocol.setPathHashSize(preset.pathHashSize!), [
          61,
          0,
          preset.pathHashSize! - 1,
        ]);
      }
    }
  });

  test(
    'preset matching accepts readback rounding and requires hash settings',
    () {
      final canada = meshCoreRadioPresets.singleWhere(
        (p) => p.name == 'Canada',
      );
      RadioLoRaSettings values({int? hash, double frequency = 910.525}) =>
          RadioLoRaSettings(
            frequencyMhz: frequency,
            bandwidthKhz: 62.5,
            spreadingFactor: 7,
            codingRate: 5,
            pathHashSize: hash,
          );
      expect(canada.matches(values(hash: 3)), isTrue);
      expect(canada.matches(values(hash: 3, frequency: 910.524)), isTrue);
      expect(canada.matches(values(hash: 2)), isFalse);
      expect(canada.matches(values()), isFalse);
      expect(canada.matches(values(hash: 3, frequency: 910.520)), isFalse);
    },
  );

  test(
    'bandwidth choices encode fractional kHz and respect firmware limit',
    () {
      for (final bandwidth in meshCoreBandwidthsKhz) {
        final frame = MeshCoreProtocol.setRadioParameters(
          frequency: 869.618,
          bandwidth: bandwidth,
          spreadingFactor: 8,
          codingRate: 5,
        );
        expect(
          ByteData.sublistView(
            Uint8List.fromList(frame),
          ).getUint32(5, Endian.little),
          (bandwidth * 1000).round(),
        );
      }
      for (final bandwidth in [812.5, 1625.0]) {
        expect(
          () => MeshCoreProtocol.setRadioParameters(
            frequency: 869.618,
            bandwidth: bandwidth,
            spreadingFactor: 8,
            codingRate: 5,
          ),
          throwsFormatException,
        );
      }
    },
  );

  test('path hash capability requires complete valid v10 device info', () {
    final frame = List.filled(82, 0);
    frame[0] = MeshCoreProtocol.deviceInfo;
    frame[1] = 10;
    frame[81] = 2;
    expect(MeshCoreProtocol.parseDeviceInfo(frame).pathHashSize, 3);
    expect(
      MeshCoreProtocol.parseDeviceInfo(frame.sublist(0, 81)).pathHashSize,
      isNull,
    );
    frame[81] = 3;
    expect(MeshCoreProtocol.parseDeviceInfo(frame).pathHashSize, isNull);
    frame[81] = 1;
    frame[1] = 9;
    expect(MeshCoreProtocol.parseDeviceInfo(frame).pathHashSize, isNull);
    expect(() => MeshCoreProtocol.setPathHashSize(0), throwsFormatException);
    expect(() => MeshCoreProtocol.setPathHashSize(4), throwsFormatException);
  });
}
