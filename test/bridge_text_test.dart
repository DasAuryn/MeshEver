import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/bridge/bridge_text.dart';
import 'package:meshever/radio/radio_endpoint.dart';

void main() {
  test('compact wire tags preserve the exact user body', () {
    const body = '  Grüße\n第二行: [frei]  ';
    for (final protocol in MeshProtocol.values) {
      final wire = formatBridgeText(protocol, body);
      expect(wire, '[${protocol.shortName}] $body');
      final parsed = parseBridgeText(wire)!;
      expect(parsed.sourceProtocol, protocol);
      expect(parsed.body, body);
      expect(parsed.legacy, isFalse);
    }
  });

  test('sender prefix round-trips without changing body or fingerprint', () {
    const body = '  Grüße\n第二行: [frei]  ';
    for (final protocol in MeshProtocol.values) {
      final wire = formatBridgeText(protocol, body, sender: 'Anna');
      expect(wire, '[${protocol.shortName}:Anna] $body');
      final parsed = parseBridgeText(wire)!;
      expect(parsed.sender, 'Anna');
      expect(parsed.body, body);
      expect(parsed.sourceProtocol, protocol);
      expect(parsed.legacy, isFalse);
      expect(containsBridgeMarker(wire), isTrue);
    }
  });

  test('sender sanitization is byte-bounded and Unicode safe', () {
    final wire = formatBridgeText(
      MeshProtocol.meshcore,
      'original body',
      sender: ' [Anna]\r\n\t\u0000 Team ',
    );
    expect(wire, '[MC:(Anna) Team] original body');
    final unicode = parseBridgeText(
      formatBridgeText(
        MeshProtocol.meshtastic,
        'body stays whole',
        sender: '🙂' * 20,
      ),
    )!;
    expect(unicode.sender, '🙂' * 8);
    expect(utf8.encode(unicode.sender!).length, 32);
    expect(unicode.body, 'body stays whole');
    expect(
      formatBridgeText(MeshProtocol.meshcore, 'body', sender: ' \r\n '),
      '[MC] body',
    );
    expect(
      formatBridgeText(MeshProtocol.meshcore, 'body', sender: 'A: B'),
      '[MC:A: B] body',
    );
  });

  test('firmware sender and legacy marker do not change body identity', () {
    for (final wire in [
      '[MC] Hallo\nWelt',
      '[MC:Anna] Hallo\nWelt',
      '[MC:Bob] Hallo\nWelt',
      'Other radio: [MC:Another name] Hallo\nWelt',
      'My radio: [MC] Hallo\nWelt',
      '[MeshEver MC:Alice] Hallo\nWelt',
      'Radio: [meshever mc:Other sender] Hallo\nWelt',
    ]) {
      final parsed = parseBridgeText(wire)!;
      expect(parsed.sourceProtocol, MeshProtocol.meshcore);
      expect(parsed.body, 'Hallo\nWelt');
      expect(containsBridgeMarker(wire), isTrue);
      expect(
        bridgeBodyFingerprint(parsed.sourceProtocol, parsed.body),
        bridgeBodyFingerprint(MeshProtocol.meshcore, 'Hallo\nWelt'),
      );
    }
  });

  test('ordinary mentions and malformed compact tags are not parsed', () {
    for (final text in [
      'We discussed [MC] today',
      'A line\n[MT] quoted text',
      '[MT:Alice\nBob] invalid',
      '[MT:[Alice]] invalid',
      '[MCX] invalid',
      '[MT invalid',
      'A text without marker',
    ]) {
      expect(parseBridgeText(text), isNull, reason: text);
      expect(containsBridgeMarker(text), isFalse, reason: text);
    }
    expect(parseBridgeText('old [MeshEver] relay'), isNull);
    expect(containsBridgeMarker('old [MeshEver] relay'), isTrue);
  });

  test('fingerprints distinguish protocol and exact message content', () {
    final key = bridgeBodyFingerprint(MeshProtocol.meshcore, 'Hello');
    expect(key, isNot(bridgeBodyFingerprint(MeshProtocol.meshtastic, 'Hello')));
    expect(key, isNot(bridgeBodyFingerprint(MeshProtocol.meshcore, 'Hello ')));
    expect(key, isNot(bridgeBodyFingerprint(MeshProtocol.meshcore, 'hello')));
    expect(
      bridgeBodyFingerprint(MeshProtocol.meshcore, '[MT] Hello'),
      isNot(bridgeBodyFingerprint(MeshProtocol.meshtastic, '[MC] Hello')),
    );
  });
}
