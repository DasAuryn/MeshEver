import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../platform/phone_location.dart';
import '../radio/radio_endpoint.dart';
import '../radio/radio_settings.dart';
import 'app_theme.dart';

/// A session-bound draft. Requesting the phone position never writes the radio.
class RadioPositionSection extends StatefulWidget {
  const RadioPositionSection({
    super.key,
    required this.settings,
    required this.protocol,
    required this.enabled,
    required this.save,
    required this.phoneLocation,
    this.embedded = false,
  });

  final RadioSettings settings;
  final MeshProtocol protocol;
  final bool enabled;
  final Future<void> Function(RadioSettingsChange) save;
  final PhoneLocationService phoneLocation;
  final bool embedded;

  @override
  State<RadioPositionSection> createState() => _RadioPositionSectionState();
}

class _RadioPositionSectionState extends State<RadioPositionSection> {
  var _form = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  bool? _gps;
  bool _fixed = false;
  bool? _smart;
  bool? _share;
  bool _approximate = true;
  bool _locating = false;
  bool? _phoneDraftApproximate;
  String? _phoneError;
  int _request = 0;

  AppLocalizations get l10n => context.l10n;
  RadioPositionSettings get _position => widget.settings.position!;
  bool get _mt => widget.protocol == MeshProtocol.meshtastic;
  bool get _enabled => widget.enabled && !_locating;
  bool get _editCoordinates => _mt ? _fixed : _gps != true;
  TextEditingController _field(String id) =>
      _fields.putIfAbsent(id, TextEditingController.new);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Object _identity(RadioPositionSettings position) => (
    position.gpsEnabled,
    position.fixedPosition,
    position.latitude,
    position.longitude,
    position.altitudeMeters,
    position.smartEnabled,
    position.smartMinimumDistanceMeters,
    position.smartMinimumIntervalSeconds,
    position.broadcastIntervalSeconds,
    position.gpsUpdateIntervalSeconds,
    position.sharePosition,
  );

  @override
  void didUpdateWidget(covariant RadioPositionSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(
          oldWidget.settings.sessionToken,
          widget.settings.sessionToken,
        ) ||
        oldWidget.settings.deviceId != widget.settings.deviceId ||
        _identity(oldWidget.settings.position!) != _identity(_position)) {
      _request++;
      _locating = false;
      _form = GlobalKey<FormState>();
      _load();
    }
  }

  void _load() {
    final p = _position;
    _gps = p.gpsEnabled;
    _fixed = p.fixedPosition;
    _smart = p.smartEnabled;
    _share = p.sharePosition;
    final values = <String, Object?>{
      'latitude': p.latitude,
      'longitude': p.longitude,
      'altitude': p.altitudeMeters,
      'minimum-distance': p.smartMinimumDistanceMeters,
      'minimum-interval': p.smartMinimumIntervalSeconds,
      'broadcast-interval': p.broadcastIntervalSeconds,
      'gps-interval': p.gpsUpdateIntervalSeconds,
    };
    for (final entry in values.entries) {
      _field(entry.key).text = entry.value?.toString() ?? '';
    }
    _phoneError = null;
    _phoneDraftApproximate = null;
  }

  @override
  void dispose() {
    _request++;
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  double? _decimal(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  String? _numberError(
    String? text,
    num minimum,
    num maximum, {
    bool integer = false,
    bool optional = false,
  }) {
    if (optional && (text ?? '').trim().isEmpty) return null;
    final number = integer
        ? int.tryParse((text ?? '').trim())
        : _decimal(text ?? '');
    if (number == null ||
        !number.isFinite ||
        number < minimum ||
        number > maximum) {
      return integer
          ? l10n.settingsIntegerRange('$minimum', '$maximum')
          : l10n.settingsNumberRange('$minimum', '$maximum');
    }
    return null;
  }

  int? _optionalInteger(String id) => int.tryParse(_field(id).text.trim());

  void _save() {
    if (!_enabled || !_form.currentState!.validate()) return;
    final p = _position;
    unawaited(
      widget.save(
        RadioPositionChange(
          sessionToken: widget.settings.sessionToken,
          position: RadioPositionSettings(
            gpsEnabled: _gps,
            fixedPosition: _mt ? _fixed : _gps != true,
            latitude: _editCoordinates
                ? _decimal(_field('latitude').text)
                : p.latitude,
            longitude: _editCoordinates
                ? _decimal(_field('longitude').text)
                : p.longitude,
            altitudeMeters: _mt && _editCoordinates
                ? _optionalInteger('altitude') ?? p.altitudeMeters
                : p.altitudeMeters,
            smartEnabled: _smart,
            smartMinimumDistanceMeters: p.smartMinimumDistanceMeters == null
                ? null
                : _optionalInteger('minimum-distance'),
            smartMinimumIntervalSeconds: p.smartMinimumIntervalSeconds == null
                ? null
                : _optionalInteger('minimum-interval'),
            broadcastIntervalSeconds: p.broadcastIntervalSeconds == null
                ? null
                : _optionalInteger('broadcast-interval'),
            gpsUpdateIntervalSeconds: p.gpsUpdateIntervalSeconds == null
                ? null
                : _optionalInteger('gps-interval'),
            sharePosition: _share,
          ),
        ),
      ),
    );
  }

  Future<void> _takePhonePosition() async {
    if (!_enabled) return;
    final request = ++_request;
    setState(() {
      _locating = true;
      _phoneError = null;
      _phoneDraftApproximate = null;
    });
    try {
      final position = await widget.phoneLocation.current(
        approximate: _approximate,
      );
      if (!mounted || request != _request || !widget.enabled) return;
      setState(() {
        _field('latitude').text = position.latitude.toString();
        _field('longitude').text = position.longitude.toString();
        if (_mt && position.altitudeMeters != null) {
          _field('altitude').text = position.altitudeMeters!.round().toString();
        }
        if (_gps != null) _gps = false;
        _fixed = true;
        _phoneDraftApproximate = position.approximate;
      });
    } catch (error) {
      if (!mounted || request != _request || !widget.enabled) return;
      setState(() {
        _phoneError = switch (error) {
          PhoneLocationException() => error.code,
          PlatformException() => error.code,
          _ => 'unavailable',
        };
      });
    } finally {
      if (mounted && request == _request) {
        setState(() => _locating = false);
      }
    }
  }

  String _phoneErrorText(String code) => switch (code) {
    'denied' ||
    'restricted' ||
    'permission_denied' ||
    'permission_restricted' => l10n.positionPhonePermissionDenied,
    'location_disabled' || 'services_disabled' => l10n.positionPhoneDisabled,
    'precision_denied' ||
    'precise_location_denied' => l10n.positionPhonePrecisionDenied,
    'timeout' => l10n.positionPhoneTimeout,
    'unsupported' => l10n.positionPhoneUnsupported,
    _ => l10n.positionPhoneUnavailable,
  };

  Widget _help(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      text,
      style: const TextStyle(color: MeshColors.muted, height: 1.5),
    ),
  );

  Widget _toggle(
    String id,
    String title,
    bool value,
    ValueChanged<bool> change,
  ) => SwitchListTile.adaptive(
    key: ValueKey('position-$id'),
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    value: value,
    onChanged: _enabled ? change : null,
  );

  Widget _input(
    String id,
    String label, {
    required num minimum,
    required num maximum,
    bool integer = false,
    bool optional = false,
    bool enabled = true,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('position-$id'),
      controller: _field(id),
      enabled: _enabled && enabled,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.numberWithOptions(
        decimal: !integer,
        signed: minimum < 0,
      ),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 4,
        errorMaxLines: 4,
      ),
      validator: (value) => enabled
          ? _numberError(
              value,
              minimum,
              maximum,
              integer: integer,
              optional: optional,
            )
          : null,
    ),
  );

  Widget _interval(String id, String label, {bool enabled = true}) => _input(
    id,
    label,
    minimum: 0,
    maximum: 4294967295,
    integer: true,
    enabled: enabled,
    helper: l10n.positionDefaultHelp,
  );

  @override
  Widget build(BuildContext context) => widget.embedded
      ? _content()
      : Padding(
          key: const ValueKey('settings-position-section'),
          padding: const EdgeInsets.only(bottom: 20),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _content(),
            ),
          ),
        );

  Widget _content() => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded) ...[
          Text(
            l10n.positionTitle,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
        ],
        _help(l10n.positionDraftHelp),
        if (_gps case final gps?)
          _toggle('gps-enabled', l10n.positionGpsEnabled, gps, (value) {
            setState(() {
              _gps = value;
              if (value) _fixed = false;
            });
          })
        else
          _help(l10n.positionGpsUnavailable),
        if (_mt) ...[
          _toggle('fixed', l10n.positionFixed, _fixed, (value) {
            setState(() {
              _fixed = value;
              if (value && _gps != null) _gps = false;
            });
          }),
          _help(l10n.positionFixedHelp),
        ],
        if (_fixed || _gps != true) ...[
          _input(
            'latitude',
            l10n.positionLatitude,
            minimum: -90,
            maximum: 90,
            enabled: _editCoordinates,
          ),
          _input(
            'longitude',
            l10n.positionLongitude,
            minimum: -180,
            maximum: 180,
            enabled: _editCoordinates,
          ),
          if (_mt)
            _input(
              'altitude',
              l10n.positionAltitude,
              minimum: -2147483648,
              maximum: 2147483647,
              integer: true,
              optional: true,
              enabled: _editCoordinates,
              helper: l10n.positionAltitudeHelp,
            ),
        ],
        DropdownButtonFormField<bool>(
          key: ValueKey('position-phone-accuracy-$_approximate'),
          initialValue: _approximate,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.positionPhoneAccuracy),
          items: [
            DropdownMenuItem(
              value: true,
              child: Text(l10n.positionApproximate),
            ),
            DropdownMenuItem(value: false, child: Text(l10n.positionPrecise)),
          ],
          onChanged: _enabled
              ? (value) => setState(() => _approximate = value!)
              : null,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('position-phone'),
          onPressed: _enabled ? _takePhonePosition : null,
          icon: const Icon(Icons.my_location_rounded),
          label: Text(l10n.positionPhoneTitle),
        ),
        const SizedBox(height: 8),
        _help(l10n.positionPhoneHelp),
        if (_locating) _help(l10n.positionPhoneLoading),
        if (_phoneDraftApproximate case final approximate?)
          _help(
            approximate
                ? l10n.positionPhoneApproximateDraft
                : l10n.positionPhonePreciseDraft,
          ),
        if (_phoneError case final error?)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              _phoneErrorText(error),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_smart case final smart?) ...[
          _toggle('smart', l10n.positionSmart, smart, (value) {
            setState(() => _smart = value);
          }),
          _help(l10n.positionSmartHelp),
          if (smart) ...[
            if (_position.smartMinimumDistanceMeters != null)
              _interval('minimum-distance', l10n.positionMinimumDistance),
            if (_position.smartMinimumIntervalSeconds != null)
              _interval('minimum-interval', l10n.positionMinimumInterval),
          ],
        ],
        if (_position.broadcastIntervalSeconds != null)
          _interval('broadcast-interval', l10n.positionBroadcastInterval),
        if (_position.gpsUpdateIntervalSeconds != null)
          _interval(
            'gps-interval',
            l10n.positionGpsInterval,
            enabled: _gps == true,
          ),
        if (_share case final share?) ...[
          _toggle('share', l10n.positionShare, share, (value) {
            setState(() => _share = value);
          }),
          _help(l10n.positionShareHelp),
        ],
        if (_mt && _fixed) _help(l10n.positionSaveBroadcastHelp),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const ValueKey('settings-save-position'),
            onPressed: _enabled ? _save : null,
            icon: const Icon(Icons.save_outlined),
            label: Text(l10n.positionSave),
          ),
        ),
      ],
    ),
  );
}
