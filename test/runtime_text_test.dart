import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshever/chat/chat_entry.dart';
import 'package:meshever/l10n/app_localizations.dart';
import 'package:meshever/l10n/runtime_text.dart';

void main() {
  final de = lookupAppLocalizations(const Locale('de'));
  final en = lookupAppLocalizations(const Locale('en'));
  final fr = lookupAppLocalizations(const Locale('fr'));

  for (final l10n in [de, en, fr]) {
    test(
      '${l10n.localeName}: MeshCore contact warnings explain the actual problem',
      () {
        expect(
          localizeRuntimeError(
            'MeshCore-Kontaktspeicher ist voll. Neue Kontakte wurden nicht übernommen.',
            l10n,
          ),
          l10n.runtimeMeshcoreContactsFull,
        );
        expect(
          localizeRuntimeError(
            StateError(
              'MeshCore-Kontaktpfad nicht bestätigt. Kontakt erneut laden.',
            ),
            l10n,
          ),
          l10n.runtimeMeshcoreContactPathUnverified,
        );
      },
    );
    test(
      '${l10n.localeName}: legacy background statuses stay platform-neutral',
      () {
        for (final sources in [
          [
            'iOS-Hintergrundzeit abgelaufen; ausstehende Weiterleitung verworfen.',
            'Hintergrundzeit abgelaufen; ausstehende Weiterleitung verworfen.',
          ],
          [
            'iOS hat keine zusätzliche Hintergrundzeit gewährt.',
            'Das Betriebssystem hat keine zusätzliche Hintergrundzeit gewährt.',
          ],
          [
            'Native iOS-Anbindung fehlt; App vollständig neu bauen.',
            'Native Hintergrundanbindung fehlt; App vollständig neu bauen.',
          ],
          [
            'Native iOS-Ausführung fehlgeschlagen (debug_code).',
            'Native Hintergrundausführung fehlgeschlagen (debug_code).',
          ],
        ]) {
          final legacy = localizeRuntimeText(sources.first, l10n);
          final current = localizeRuntimeText(sources.last, l10n);
          expect(legacy, current);
          expect(legacy, isNot(sources.first));
          expect(
            RegExp(
              r'\b(?:iOS|Apple|iPhone|iPad|StoreKit)\b',
              caseSensitive: false,
            ).hasMatch(current),
            isFalse,
          );
          expect(current, isNot(contains('debug_code')));
        }
      },
    );
    test(
      '${l10n.localeName}: powered-off radio errors hide plugin diagnostics',
      () {
        final error = FlutterBluePlusException(
          ErrorPlatform.fbp,
          'connect',
          FbpErrorCode.timeout.index,
          'Timed out after 20s',
        );
        expect(
          localizeRuntimeError(error, l10n),
          l10n.runtimeDeviceUnreachable,
        );
        expect(
          localizeRuntimeError('Verbindung fehlgeschlagen: $error', l10n),
          l10n.runtimeConnectionFailed(l10n.runtimeDeviceUnreachable),
        );
        expect(
          localizeRuntimeError(
            'Bad state: Verbindung fehlgeschlagen: $error; '
            'Bluetooth konnte nicht getrennt werden: CBError 14',
            l10n,
          ),
          l10n.runtimeErrorWithCleanupFailure(
            l10n.runtimeConnectionFailed(l10n.runtimeDeviceUnreachable),
            l10n.runtimeBluetoothFailed,
          ),
        );
      },
    );

    test(
      '${l10n.localeName}: permission, pairing and timeout remain actionable',
      () {
        expect(
          localizeRuntimeError(
            PlatformException(
              code: 'bluetooth_unauthorized',
              message: 'private path',
            ),
            l10n,
          ),
          l10n.runtimeBluetoothPermissionMissing,
        );
        expect(
          localizeRuntimeError(
            FlutterBluePlusException(
              ErrorPlatform.fbp,
              'connect',
              9,
              'adapter is off',
            ),
            l10n,
          ),
          l10n.runtimeBluetoothEnable,
        );
        expect(
          localizeRuntimeError(
            'CBATTErrorDomain Code=5 "Insufficient Authentication"',
            l10n,
          ),
          l10n.runtimeBluetoothPairingFailed,
        );
        expect(
          localizeRuntimeError(TimeoutException('native_unrecognized'), l10n),
          l10n.runtimeRequestTimedOut,
        );
        expect(
          localizeRuntimeText('Ungültiger Nachrichtenbezug.', l10n),
          l10n.runtimeReplyInvalid,
        );
        expect(
          localizeRuntimeError(
            'Senden nicht bestätigt. Die Nachricht kann bereits übergeben worden sein. Kein automatischer Neuversand.',
            l10n,
          ),
          l10n.runtimeSendUnconfirmedNoDetails,
        );
      },
    );

    test(
      '${l10n.localeName}: unknown error and nested stack traces never leak',
      () {
        final error = PlatformException(
          code: 'private_native_code',
          message: 'socket /Users/example/secret.txt',
          details: {'device': 'A1B2C3D4'},
          stacktrace: '#0 FlutterMethodChannel.call (package:example.dart:20)',
        );
        expect(localizeRuntimeError(error, l10n), l10n.runtimeUnexpectedError);
        expect(
          localizeRuntimeError(
            'Chatverlauf konnte nicht gespeichert werden: $error',
            l10n,
          ),
          l10n.runtimeChatSaveFailed(l10n.runtimeUnexpectedError),
        );
        expect(
          localizeRuntimeError('${'Exception: ' * 50}$error', l10n),
          l10n.runtimeUnexpectedError,
        );
        expect(
          localizeRuntimeError(
            'Native iOS-Ausführung fehlgeschlagen (debug_code).',
            l10n,
          ),
          l10n.runtimeBackgroundUnavailable,
        );
        expect(
          localizeRuntimeError(
            'Funkzustellung fehlgeschlagen: UNKNOWN_SECRET_CODE.',
            l10n,
          ),
          l10n.runtimeMessageRejected,
        );
      },
    );
  }

  test('GPS errors and partial writes localize in English and French', () {
    expect(
      localizeRuntimeText(
        'MeshCore hat keinen steuerbaren GPS-Empfänger gemeldet.',
        en,
      ),
      'MeshCore did not report a controllable GPS receiver.',
    );
    expect(
      localizeRuntimeText(
        'Für eine feste Position sind gültige Breiten- und Längengrade erforderlich.',
        fr,
      ),
      'Une position fixe nécessite une latitude et une longitude valides.',
    );
    expect(
      localizeRuntimeText(
        'Bad state: Positionseinstellungen konnten nicht vollständig bestätigt werden; Änderungen können bereits wirksam sein. Bitte neu laden. Bad state: Die lokale Position wurde vom Funkgerät nicht zurückgelesen.',
        en,
      ),
      'Position settings could not be fully confirmed; changes may already be active. Please reload. The local position could not be read back from the radio.',
    );
    expect(
      localizeRuntimeText(
        'Positionseinstellungen konnten nicht vollständig bestätigt werden; Änderungen können bereits wirksam sein. Bitte neu laden. CBError 14 / Gerät Empfangen',
        fr,
      ),
      'Les paramètres de position n’ont pas pu être entièrement confirmés ; des modifications peuvent déjà être actives. Veuillez les recharger. La connexion Bluetooth n’a pas pu être établie ou maintenue. Veuillez vous reconnecter.',
    );
  });

  test('stored German statuses follow the current locale without mutation', () {
    final entry = ChatEntry(
      id: 'saved:17',
      sender: 'Empfangen',
      text: 'Empfangen via MQTT — Grüße von Kanal 2!',
      at: DateTime.utc(2026, 9, 24),
      outgoing: true,
      isDirect: false,
      channel: 2,
      status: 'Übergabe vor App-Neustart nicht bestätigt',
      failed: true,
    );
    expect(
      localizeRuntimeText(entry.status, en),
      'Handoff before app restart was not confirmed',
    );
    expect(
      localizeRuntimeText(entry.status, fr),
      'La transmission avant le redémarrage de l’application n’a pas été confirmée',
    );
    expect(localizeRuntimeText(entry.status, de), entry.status);
    expect(entry.text, 'Empfangen via MQTT — Grüße von Kanal 2!');
    expect(entry.sender, 'Empfangen');
    expect(entry.status, 'Übergabe vor App-Neustart nicht bestätigt');
  });

  test('reception and local handoff retain their delivery distinction', () {
    expect(localizeRuntimeText('Empfangen via MQTT', en), 'Received via MQTT');
    expect(localizeRuntimeText('Empfangen', fr), 'Reçu');
    expect(
      localizeRuntimeText('An Funkgerät übergeben', en),
      'Handed off to the radio',
    );
    expect(
      localizeRuntimeText(
        'Vom Funkgerät angenommen; Zustellung unbestätigt.',
        fr,
      ),
      'Accepté par la radio ; livraison non confirmée.',
    );
    expect(
      localizeRuntimeText('Per Bluetooth an das Gerät übergeben', en),
      'Handed off to the device over Bluetooth',
    );
  });

  test('known nested errors lose technical Dart prefixes', () {
    expect(
      localizeRuntimeText(
        'Senden fehlgeschlagen: Bad state: Meshtastic ist noch nicht bereit.',
        en,
      ),
      'Send failed: Meshtastic is not ready yet.',
    );
    expect(
      localizeRuntimeText(
        'Invalid argument(s): Die Nachricht muss 1–222 UTF-8-Bytes haben.',
        fr,
      ),
      'Le message doit contenir entre 1 et 222 octets UTF-8.',
    );
    expect(
      localizeRuntimeText('FormatException: Ungültiger MeshCore-Kanal.', en),
      'Invalid MeshCore channel.',
    );
    expect(
      localizeRuntimeText(
        'TimeoutException after 0:00:20.000000: '
        'Das Gerät hat die Einstellungsanfrage nicht bestätigt.',
        fr,
      ),
      'L’appareil n’a pas confirmé la demande de paramètres.',
    );
  });

  test('status text stays intact but unknown error details are sanitized', () {
    const unknowns = [
      'Bad state: Kontakt "Empfangen" (!a1b2c3d4) nicht erreichbar',
      'FormatException: fremdes Format\nOffset 18',
      'TimeoutException after 0:00:20.000000: native_unrecognized',
      'Prefix Empfangen suffix',
      '  Empfangen  ',
      'CBATTErrorDomain Code=5 "Insufficient Authentication"',
    ];
    for (final message in unknowns) {
      expect(localizeRuntimeText(message, en), message);
      expect(localizeRuntimeText(message, fr), message);
    }
    const detail = 'Kontakt "Empfangen" (!a1b2c3d4) nicht erreichbar';
    expect(
      localizeRuntimeText('Übergabe fehlgeschlagen: $detail', en),
      'Handoff failed: Something went wrong. Please try again.',
    );
    expect(
      localizeRuntimeText(
        'Bad state: $detail; Bluetooth konnte nicht getrennt werden: CBError 14',
        en,
      ),
      'Something went wrong. Please try again.; could not disconnect Bluetooth: '
      'The Bluetooth connection could not be established or maintained. Please reconnect.',
    );
  });

  test(
    'diagnostic identifiers are hidden and useful validation values remain',
    () {
      const uuid = '6ba1b218-15a8-461f-9fa8-5dcae273eafd';
      expect(
        localizeRuntimeText('BLE-Charakteristik $uuid fehlt.', fr),
        'La radio ne fournit pas toutes les fonctions Bluetooth requises. '
        'Vérifiez son micrologiciel et le protocole sélectionné.',
      );
      expect(
        localizeRuntimeText(
          'Empfangen muss 1–31 UTF-8-Bytes ohne Steuerzeichen haben.',
          en,
        ),
        'Name must contain 1–31 UTF-8 bytes without control characters.',
      );
      expect(
        localizeRuntimeText(
          'Kanalname muss 0–11 UTF-8-Bytes ohne Steuerzeichen haben.',
          fr,
        ),
        'Nom du canal doit contenir entre 0 et 11 octets UTF-8 sans caractères de contrôle.',
      );
      expect(
        localizeRuntimeText(
          'Gerät hat Paket 4294967294 abgelehnt (Code -1).',
          en,
        ),
        'The radio could not deliver the message.',
      );
    },
  );

  test('bridge invalidation localizes nested known reasons and handoff status', () {
    expect(
      localizeRuntimeText(
        'Bridge angehalten. Laufende Übergabe nicht bestätigt.',
        en,
      ),
      'Bridge stopped. The current handoff was not confirmed.',
    );
    expect(
      localizeRuntimeText(
        'Bluetooth-Wachzeit abgelaufen; ausstehende Weiterleitung verworfen. '
        'iOS hat keine zusätzliche Hintergrundzeit gewährt.',
        fr,
      ),
      'Le temps d’éveil Bluetooth a expiré ; le transfert en attente a été abandonné. '
      'Le système d’exploitation n’a pas accordé de temps supplémentaire en arrière-plan.',
    );
    expect(
      localizeRuntimeText(
        'Bad state: MeshCore ist noch nicht bereit.; '
        'Bluetooth konnte nicht getrennt werden: CBError 14',
        en,
      ),
      'MeshCore is not ready yet.; could not disconnect Bluetooth: '
      'The Bluetooth connection could not be established or maintained. Please reconnect.',
    );
  });

  test('settings readback keeps verified and pending states distinct', () {
    expect(
      localizeRuntimeText('Vom Gerät erneut gelesen und bestätigt.', fr),
      'Relu sur l’appareil et confirmé.',
    );
    expect(
      localizeRuntimeText(
        'Verbindung nach dem Speicherauftrag getrennt. Das Gerät kann neu starten. '
        'Nach der Wiederverbindung neu laden, um die Übernahme zu prüfen.',
        en,
      ),
      'Connection lost after the save request. The device may be restarting. '
      'Reload after reconnecting to verify the change.',
    );
    expect(
      localizeRuntimeText(
        'MeshCore-Einstellungen konnten nicht vollständig geprüft werden; '
        'Änderungen können bereits wirksam sein. Bitte neu laden. '
        'Bad state: MeshCore-Verbindung wurde beendet.',
        fr,
      ),
      'Les paramètres MeshCore n’ont pas pu être entièrement vérifiés ; '
      'les modifications sont peut-être déjà actives. Veuillez recharger. '
      'La connexion MeshCore a été interrompue.',
    );
  });

  test('path identifiers and notification errors follow the selected locale', () {
    expect(
      localizeRuntimeText('Ungültige MeshCore-Pfadkennung.', en),
      'Invalid MeshCore path identifier.',
    );
    expect(
      localizeRuntimeText(
        'Diese MeshCore-Firmware unterstützt keine überprüfbare Pfadkennung.',
        fr,
      ),
      'Ce micrologiciel MeshCore ne permet pas de vérifier un identifiant de chemin.',
    );
    expect(
      localizeRuntimeText(
        'Benachrichtigungen konnten nicht aktualisiert werden: CBError 7',
        en,
      ),
      'Notifications could not be updated: '
      'The Bluetooth connection could not be established or maintained. Please reconnect.',
    );
    expect(
      localizeRuntimeText(
        'Benachrichtigung konnte nicht angezeigt werden: Bad state: Meshtastic ist noch nicht bereit.',
        fr,
      ),
      'Impossible d’afficher la notification : Meshtastic n’est pas encore prêt.',
    );
  });

  test('unconfirmed send warning keeps its no-retry semantics', () {
    expect(
      localizeRuntimeText('Bereits über eine Bridge weitergeleitet.', en),
      'Already forwarded by a bridge.',
    );
    expect(
      localizeRuntimeText(
        'Andere Bridge bereits gehört; doppelte Weiterleitung verworfen.',
        fr,
      ),
      'Une autre passerelle a été entendue ; le relais en double a été annulé.',
    );
    expect(
      localizeRuntimeText(
        'Senden nicht bestätigt: Bad state: Meshtastic ist noch nicht bereit.. '
        'Die Nachricht kann bereits übergeben worden sein. '
        'Kein automatischer Neuversand.',
        en,
      ),
      'Send not confirmed: Meshtastic is not ready yet.. '
      'The message may already have been handed off. It will not be resent automatically.',
    );
    expect(
      localizeRuntimeText(
        'MeshCore hat den Befehl abgelehnt (Code unbekannt).',
        fr,
      ),
      'La radio a refusé la demande. Veuillez vérifier les paramètres.',
    );
    expect(
      localizeRuntimeText(
        'Funkzustellung fehlgeschlagen: PKI_SEND_FAIL_PUBLIC_KEY.',
        en,
      ),
      'The message could not be encrypted. Check the recipient’s keys.',
    );
  });
}
