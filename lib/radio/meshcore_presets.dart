import 'radio_settings.dart';

/// Community radio presets from https://api.meshcore.nz/api/v1/config,
/// retrieved 2026-09-24. Bundled for offline use; these are suggestions, not
/// hardware capabilities or guarantees about which local network is active.
class MeshCoreRadioPreset {
  const MeshCoreRadioPreset({
    required this.id,
    required this.name,
    required this.frequencyMhz,
    required this.bandwidthKhz,
    required this.spreadingFactor,
    required this.codingRate,
    this.pathHashSize,
  });
  final String id;
  final String name;
  final double frequencyMhz;
  final double bandwidthKhz;
  final int spreadingFactor;
  final int codingRate;
  final int? pathHashSize;

  bool matches(RadioLoRaSettings settings) =>
      settings.frequencyMhz != null &&
      (settings.frequencyMhz! - frequencyMhz).abs() <= 0.0011 &&
      (settings.bandwidthKhz - bandwidthKhz).abs() <= 0.0011 &&
      settings.spreadingFactor == spreadingFactor &&
      settings.codingRate == codingRate &&
      (pathHashSize == null || settings.pathHashSize == pathHashSize);
}

// Companion SET_RADIO_PARAMS accepts SF 5..12, CR 5..8 and BW <=500 kHz.
// SX128x-specific bandwidths require a positive hardware capability signal,
// which the companion response does not provide. RadioLib rejects these on
// SX126x even when the firmware saves/echoes the unsupported preference.
// Preserve a radio's existing unlisted value in the editor, but do not offer
// unsupported chip-specific alternatives as general choices.
const meshCoreBandwidthsKhz = <double>[
  7.8,
  10.4,
  15.6,
  20.8,
  31.25,
  41.7,
  62.5,
  125,
  250,
  500,
];
const meshCoreSpreadingFactors = <int>[5, 6, 7, 8, 9, 10, 11, 12];
const meshCoreCodingRates = <int>[5, 6, 7, 8];

const meshCoreRadioPresets = <MeshCoreRadioPreset>[
  MeshCoreRadioPreset(
    id: 'australia',
    name: 'Australia',
    frequencyMhz: 915.800,
    bandwidthKhz: 250,
    spreadingFactor: 10,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'australia-narrow',
    name: 'Australia (Narrow)',
    frequencyMhz: 916.575,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 7,
  ),
  MeshCoreRadioPreset(
    id: 'australia-mid',
    name: 'Australia (Mid)',
    frequencyMhz: 915.075,
    bandwidthKhz: 125,
    spreadingFactor: 9,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'australia-sa-wa',
    name: 'Australia: SA, WA',
    frequencyMhz: 923.125,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 8,
  ),
  MeshCoreRadioPreset(
    id: 'australia-qld',
    name: 'Australia: QLD',
    frequencyMhz: 923.125,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'brazil',
    name: 'Brazil',
    frequencyMhz: 923.125,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 8,
  ),
  MeshCoreRadioPreset(
    id: 'canada',
    name: 'Canada',
    frequencyMhz: 910.525,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: 3,
  ),
  MeshCoreRadioPreset(
    id: 'costa-rica',
    name: 'Costa Rica',
    frequencyMhz: 910.525,
    bandwidthKhz: 125,
    spreadingFactor: 11,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'eu-uk-narrow',
    name: 'EU/UK (Narrow)',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 8,
  ),
  MeshCoreRadioPreset(
    id: 'eu-uk-deprecated',
    name: 'EU/UK (Deprecated)',
    frequencyMhz: 869.525,
    bandwidthKhz: 250,
    spreadingFactor: 11,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'czech-republic-narrow',
    name: 'Czech Republic (Narrow)',
    frequencyMhz: 869.432,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: 2,
  ),
  MeshCoreRadioPreset(
    id: 'eu-433mhz-long-range',
    name: 'EU 433MHz (Long Range)',
    frequencyMhz: 433.650,
    bandwidthKhz: 250,
    spreadingFactor: 11,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'eu-433mhz-narrow',
    name: 'EU 433MHz (Narrow)',
    frequencyMhz: 433.650,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 8,
  ),
  MeshCoreRadioPreset(
    id: 'hungary',
    name: 'Hungary',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: 2,
  ),
  MeshCoreRadioPreset(
    id: 'netherlands',
    name: 'Netherlands',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'netherlands-limburg',
    name: 'Netherlands (Limburg)',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 8,
    pathHashSize: 2,
  ),
  MeshCoreRadioPreset(
    id: 'new-zealand-narrow',
    name: 'New Zealand (Narrow)',
    frequencyMhz: 917.375,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: 2,
  ),
  MeshCoreRadioPreset(
    id: 'new-zealand-gisborne',
    name: 'New Zealand (Gisborne)',
    frequencyMhz: 917.375,
    bandwidthKhz: 250,
    spreadingFactor: 11,
    codingRate: 5,
    pathHashSize: 1,
  ),
  MeshCoreRadioPreset(
    id: 'portugal-433',
    name: 'Portugal 433',
    frequencyMhz: 433.375,
    bandwidthKhz: 62.5,
    spreadingFactor: 9,
    codingRate: 6,
  ),
  MeshCoreRadioPreset(
    id: 'portugal-868',
    name: 'Portugal 868',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 6,
  ),
  MeshCoreRadioPreset(
    id: 'slovakia',
    name: 'Slovakia',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: 2,
  ),
  MeshCoreRadioPreset(
    id: 'switzerland',
    name: 'Switzerland',
    frequencyMhz: 869.618,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 8,
  ),
  MeshCoreRadioPreset(
    id: 'usa',
    name: 'USA',
    frequencyMhz: 910.525,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'usa-southern-california',
    name: 'USA - Southern California',
    frequencyMhz: 927.875,
    bandwidthKhz: 62.5,
    spreadingFactor: 7,
    codingRate: 5,
    pathHashSize: 3,
  ),
  MeshCoreRadioPreset(
    id: 'vietnam-narrow',
    name: 'Vietnam (Narrow)',
    frequencyMhz: 920.250,
    bandwidthKhz: 62.5,
    spreadingFactor: 8,
    codingRate: 5,
  ),
  MeshCoreRadioPreset(
    id: 'vietnam-deprecated',
    name: 'Vietnam (Deprecated)',
    frequencyMhz: 920.250,
    bandwidthKhz: 250,
    spreadingFactor: 11,
    codingRate: 5,
  ),
];
