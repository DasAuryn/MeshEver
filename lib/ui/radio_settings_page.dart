import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../l10n/l10n.dart';
import '../l10n/runtime_text.dart';
import '../platform/phone_location.dart';
import '../radio/meshcore_presets.dart';
import '../radio/radio_endpoint.dart';
import '../radio/radio_settings.dart';
import 'app_theme.dart';
import 'radio_identity.dart';
import 'radio_position_section.dart';
import 'radio_settings_group_page.dart';

class RadioSettingsPage extends StatefulWidget {
  const RadioSettingsPage({
    super.key,
    required this.controller,
    required this.slotIndex,
    this.phoneLocation,
  });

  final AppController controller;
  final int slotIndex;
  final PhoneLocationService? phoneLocation;

  @override
  State<RadioSettingsPage> createState() => _RadioSettingsPageState();
}

class _RadioSettingsPageState extends State<RadioSettingsPage> {
  late final RadioEndpoint _endpoint;
  late final String? _deviceId;
  RadioSettings? _settings;
  String? _error;
  String? _notice;
  bool _verified = false;
  bool _pendingVerification = false;
  bool _loading = false;
  bool _saving = false;
  bool _needsRefresh = true;
  bool _refreshQueued = false;
  bool _bindingLost = false;
  int _operation = 0;
  int _reloadId = 0;

  AppLocalizations get l10n => context.l10n;

  RadioSlot get _slot => widget.controller.slots[widget.slotIndex];
  String? _identity(String? value) => value?.trim().toLowerCase();
  bool get _sameDevice =>
      !_bindingLost &&
      identical(_slot.endpoint, _endpoint) &&
      _deviceId != null &&
      (_identity(_endpoint.deviceId) == _deviceId ||
          (!_endpoint.isReady &&
              _identity(_slot.savedRadio?.deviceId) == _deviceId));
  bool get _canRead =>
      _sameDevice &&
      _endpoint.isReady &&
      _endpoint.supportsSettings &&
      !_slot.busy &&
      !_slot.settingsBusy &&
      !_slot.isSending &&
      !_loading &&
      !_saving;

  @override
  void initState() {
    super.initState();
    _endpoint = _slot.endpoint;
    _deviceId = _identity(_endpoint.deviceId);
    widget.controller.addListener(_controllerChanged);
    _queueRefresh();
  }

  void _queueRefresh() {
    if (_refreshQueued || !_needsRefresh || !_canRead) return;
    _refreshQueued = true;
    scheduleMicrotask(() {
      _refreshQueued = false;
      if (mounted && _needsRefresh && _canRead) unawaited(_read());
    });
  }

  void _controllerChanged() {
    if (!mounted) return;
    if (!_sameDevice) {
      _bindingLost = true;
      _operation++;
      _settings = null;
      _loading = false;
      _error = l10n.settingsBindingLost;
    } else if (!_endpoint.isReady) {
      _needsRefresh = true;
      _settings = null;
      // Settings readbacks from the previous BLE session must not reopen its
      // editor. A write can still return pendingReconnect after this event.
      if (!_saving) {
        _operation++;
        _loading = false;
      }
    }
    setState(() {});
    _queueRefresh();
  }

  Future<void> _read({bool preserveDrafts = false}) async {
    if (!_canRead) return;
    final operation = ++_operation;
    setState(() {
      _loading = true;
      _needsRefresh = false;
      _error = null;
    });
    try {
      final settings = await widget.controller.readRadioSettings(
        widget.slotIndex,
      );
      if (!mounted || operation != _operation || !_sameDevice) return;
      if (_identity(settings.deviceId) != _deviceId) {
        throw StateError('Gerät geändert. Einstellungen erneut laden.');
      }
      setState(() {
        _settings = settings;
        if (!preserveDrafts) _reloadId++;
        if (_pendingVerification) {
          _notice = l10n.settingsReadPending;
          _verified = false;
        } else {
          _notice = null;
        }
      });
    } catch (error) {
      if (mounted && operation == _operation && _sameDevice) {
        setState(
          () => _error = l10n.settingsReadFailed(
            localizeRuntimeError(error, l10n),
          ),
        );
      }
    } finally {
      if (mounted && operation == _operation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _save(RadioSettingsChange change) async {
    if (!_canRead || _settings == null) return;
    if (!identical(change.sessionToken, _settings!.sessionToken)) return;
    final operation = ++_operation;
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      final result = await widget.controller.saveRadioSettings(
        widget.slotIndex,
        change,
      );
      if (!mounted || operation != _operation || !_sameDevice) return;
      setState(() {
        _verified = result.status == SettingsWriteStatus.verified;
        _pendingVerification = !_verified;
        _notice = _verified
            ? l10n.settingsVerified(
                localizeRuntimeText(result.description, l10n),
              )
            : l10n.settingsPending(
                localizeRuntimeText(result.description, l10n),
              );
        if (_verified && result.settings != null && _endpoint.isReady) {
          _settings = result.settings;
        } else {
          _settings = null;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _verified ? l10n.settingsSavedNotice : l10n.settingsPendingNotice,
          ),
        ),
      );
    } catch (error) {
      if (mounted && operation == _operation && _sameDevice) {
        setState(() {
          _error = l10n.settingsSaveFailed(localizeRuntimeError(error, l10n));
          _settings = null;
          _pendingVerification = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        _queueRefresh();
      }
    }
  }

  @override
  void dispose() {
    _operation++;
    widget.controller.removeListener(_controllerChanged);
    super.dispose();
  }

  Future<void> _showHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.settingsHelp),
      content: Text('${l10n.settingsScopeHelp}\n\n${l10n.settingsGroupHelp}'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.settingsClose),
        ),
      ],
    ),
  );

  List<RadioSettingsGroup> get _groups => _settings?.groups ?? const [];

  List<RadioSettingsGroup> _relatedGroups(RadioSettingsGroup group) => [
    for (final related in _groups)
      if ((group.id == 'module:6' && related.id == 'cannedMessages') ||
          (group.id == 'module:2' && related.id == 'ringtone'))
        related,
  ];

  Future<void> _openGroup(
    RadioSettingsGroup group,
    Set<String> excludedFieldIds,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RadioSettingsGroupPage(
          controller: widget.controller,
          slotIndex: widget.slotIndex,
          group: group,
          excludedFieldIds: excludedFieldIds,
          relatedGroups: _relatedGroups(group),
        ),
      ),
    );
    if (mounted && _canRead) await _read(preserveDrafts: true);
  }

  Future<void> _openCatalog(
    String title,
    List<RadioSettingsGroup> groups,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _SettingsCatalogPage(
          title: title,
          controller: widget.controller,
          endpoint: _endpoint,
          groups: groups,
          openGroup: (group) => _openGroup(group, switch (group.id) {
            'other' when _settings?.position != null => {'sharePosition'},
            'custom' when _settings?.position?.gpsEnabled != null => {'gps'},
            _ => const {},
          }),
        ),
      ),
    );
  }

  Widget _catalogTile(
    String id,
    String title,
    IconData icon,
    List<RadioSettingsGroup> groups,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: ListTile(
        key: ValueKey('settings-catalog-$id'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Icon(icon, color: MeshColors.accent),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: _canRead ? () => _openCatalog(title, groups) : null,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final slotName = radioName(widget.controller.slots[widget.slotIndex]);
    final deviceGroups = _groups
        .where(
          (group) =>
              !group.module &&
              !group.id.startsWith('channel:') &&
              !const {
                'owner',
                'config:1',
                'config:5',
                'config:7',
                'cannedMessages',
                'ringtone',
              }.contains(group.id),
        )
        .toList();
    final moduleGroups = _groups
        .where(
          (group) =>
              group.module &&
              !const {'cannedMessages', 'ringtone'}.contains(group.id),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.settingsTitle(slotName),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            key: const ValueKey('settings-refresh'),
            tooltip: l10n.settingsRefresh,
            onPressed: _canRead ? _read : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: l10n.settingsHelp,
            onPressed: _showHelp,
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                _endpoint.protocol.label,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: MeshColors.muted),
              ),
            ),
            if (_error case final error?) _noticeCard(error, error: true),
            if (_notice case final notice?)
              _noticeCard(notice, verified: _verified),
            if (_loading || _saving) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 10),
              Text(_saving ? l10n.settingsSaving : l10n.settingsLoading),
              const SizedBox(height: 16),
            ],
            if (!_sameDevice)
              Text(l10n.settingsWrongDevice)
            else if (!_endpoint.isReady)
              Text(l10n.settingsWaiting)
            else if (!_endpoint.supportsSettings)
              Text(l10n.settingsUnsupported),
            if (_settings case final settings?) ...[
              _SettingsEditor(
                key: ValueKey(_reloadId),
                settings: settings,
                protocol: _endpoint.protocol,
                enabled: _canRead,
                save: _save,
                openGroup: _openGroup,
                phoneLocation:
                    widget.phoneLocation ??
                    (defaultTargetPlatform == TargetPlatform.android
                        ? const AndroidPhoneLocationService()
                        : const IosPhoneLocationService()),
              ),
              if (deviceGroups.isNotEmpty)
                _catalogTile(
                  'device',
                  l10n.settingsMoreDevice,
                  Icons.tune_rounded,
                  deviceGroups,
                ),
              if (moduleGroups.isNotEmpty)
                _catalogTile(
                  'modules',
                  l10n.settingsModuleGroups,
                  Icons.extension_outlined,
                  moduleGroups,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _noticeCard(
    String text, {
    bool error = false,
    bool verified = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          text,
          key: ValueKey(error ? 'settings-error' : 'settings-result'),
          style: TextStyle(
            color: error
                ? Theme.of(context).colorScheme.error
                : verified
                ? MeshColors.accent
                : MeshColors.text,
            height: 1.5,
          ),
        ),
      ),
    ),
  );
}

enum _ChannelEncryption { none, standard, simple, aes128, aes256 }

class _SettingsEditor extends StatefulWidget {
  const _SettingsEditor({
    super.key,
    required this.settings,
    required this.protocol,
    required this.enabled,
    required this.save,
    required this.phoneLocation,
    required this.openGroup,
  });

  final RadioSettings settings;
  final MeshProtocol protocol;
  final bool enabled;
  final Future<void> Function(RadioSettingsChange) save;
  final PhoneLocationService phoneLocation;
  final Future<void> Function(RadioSettingsGroup, Set<String>) openGroup;

  @override
  State<_SettingsEditor> createState() => _SettingsEditorState();
}

class _SettingsEditorState extends State<_SettingsEditor> {
  final _nameForm = GlobalKey<FormState>();
  var _channelForm = GlobalKey<FormState>();
  final _loraForm = GlobalKey<FormState>();
  final _adminForm = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  bool _revealChannel = false;
  bool _revealAdmins = false;
  _ChannelEncryption _encryption = _ChannelEncryption.none;
  bool _keyGenerated = false;
  int? _channelIndex;
  RadioChannelRole _channelRole = RadioChannelRole.disabled;
  int? _region;
  int? _preset;
  int? _pathHashSize;
  String? _selectedPresetId;
  bool _usePreset = false;
  bool _txEnabled = true;
  String? _adminError;

  AppLocalizations get l10n => context.l10n;

  bool get _mt => widget.protocol == MeshProtocol.meshtastic;
  RadioSettings get _settings => widget.settings;
  TextEditingController _field(String id) =>
      _fields.putIfAbsent(id, TextEditingController.new);
  void _put(String id, Object? value) =>
      _field(id).text = value?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _loadName();
    _channelIndex = _settings.channels.firstOrNull?.index;
    _loadChannel();
    _loadLoRa();
    _loadAdmins();
  }

  @override
  void didUpdateWidget(covariant _SettingsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.settings;
    if (old.name != _settings.name || old.shortName != _settings.shortName) {
      _loadName();
    }
    final previous = old.channels
        .where((c) => c.index == _channelIndex)
        .firstOrNull;
    final current = _settings.channels
        .where((c) => c.index == _channelIndex)
        .firstOrNull;
    if (current == null) {
      _channelIndex = _settings.channels.firstOrNull?.index;
      _loadChannel();
    } else if (previous == null ||
        previous.name != current.name ||
        previous.role != current.role ||
        !listEquals(previous.key, current.key)) {
      _loadChannel();
    }
    if (_loraIdentity(old.lora) != _loraIdentity(_settings.lora)) _loadLoRa();
    if (jsonEncode(old.adminKeys) != jsonEncode(_settings.adminKeys)) {
      _loadAdmins();
    }
  }

  String _loraIdentity(RadioLoRaSettings lora) => jsonEncode([
    lora.region,
    lora.usePreset,
    lora.preset,
    lora.bandwidthKhz,
    lora.spreadingFactor,
    lora.codingRate,
    lora.frequencyMhz,
    lora.frequencySlot,
    lora.txPower,
    lora.maxTxPower,
    lora.hopLimit,
    lora.txEnabled,
    lora.pathHashSize,
  ]);

  void _loadName() {
    _put('name', _settings.name);
    _put('short-name', _settings.shortName);
  }

  void _loadChannel() {
    final channel = _settings.channels
        .where((c) => c.index == _channelIndex)
        .firstOrNull;
    _put('channel-name', channel?.name);
    _put(
      'channel-key',
      _mt ? base64Encode(channel?.key ?? []) : _hex(channel?.key ?? []),
    );
    _channelRole = channel?.role ?? RadioChannelRole.disabled;
    _revealChannel = false;
    final key = channel?.key ?? <int>[];
    _encryption = !_mt || key.length == 16
        ? _ChannelEncryption.aes128
        : key.length == 32
        ? _ChannelEncryption.aes256
        : key.isEmpty || (key.length == 1 && key.first == 0)
        ? _ChannelEncryption.none
        : key.length == 1 && key.first == 1
        ? _ChannelEncryption.standard
        : _ChannelEncryption.simple;
    _keyGenerated = false;
  }

  void _generateChannelKey() {
    final random = Random.secure();
    final bytes = switch (_encryption) {
      _ChannelEncryption.none => <int>[],
      _ChannelEncryption.standard => [1],
      _ChannelEncryption.simple => [2 + random.nextInt(254)],
      _ChannelEncryption.aes128 => List.generate(
        16,
        (_) => random.nextInt(256),
      ),
      _ChannelEncryption.aes256 => List.generate(
        32,
        (_) => random.nextInt(256),
      ),
    };
    _put('channel-key', _mt ? base64Encode(bytes) : _hex(bytes));
    _keyGenerated = true;
  }

  String _encryptionLabel(_ChannelEncryption value) => switch (value) {
    _ChannelEncryption.none => l10n.settingsEncryptionNone,
    _ChannelEncryption.standard => l10n.settingsEncryptionPublic,
    _ChannelEncryption.simple => l10n.settingsEncryptionExisting,
    _ChannelEncryption.aes128 => l10n.settingsEncryption128,
    _ChannelEncryption.aes256 => l10n.settingsEncryption256,
  };

  void _loadLoRa() {
    final lora = _settings.lora;
    _region = lora.region;
    _preset = lora.preset;
    _pathHashSize = lora.pathHashSize;
    _usePreset = lora.usePreset;
    _txEnabled = lora.txEnabled ?? true;
    _put('frequency', lora.frequencyMhz);
    _put('bandwidth', lora.bandwidthKhz);
    _put('sf', lora.spreadingFactor);
    _put('cr', lora.codingRate);
    _put('tx-power', lora.txPower);
    _put('frequency-slot', lora.frequencySlot);
    _put('hops', lora.hopLimit);
  }

  void _loadAdmins() {
    final keys = _settings.adminKeys ?? [];
    for (var i = 0; i < 3; i++) {
      _put('admin-$i', i < keys.length ? base64Encode(keys[i]) : '');
    }
    _revealAdmins = false;
    _adminError = null;
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _section(
        'name',
        l10n.settingsDeviceName,
        Icons.badge_outlined,
        Form(
          key: _nameForm,
          child: Column(
            children: [
              _input(
                'name',
                l10n.settingsName,
                helper: l10n.settingsByteLimit(_mt ? 39 : 31),
                validator: (value) =>
                    _nameError(value, _mt ? 39 : 31, required: true),
              ),
              if (_mt && _settings.shortName != null)
                _input(
                  'short-name',
                  l10n.settingsShortName,
                  helper: l10n.settingsByteLimit(4),
                  validator: (value) => _nameError(value, 4, required: true),
                ),
              _saveButton('name', l10n.settingsSaveName, () {
                if (!_nameForm.currentState!.validate()) return;
                unawaited(
                  widget.save(
                    RadioNameChange(
                      sessionToken: _settings.sessionToken,
                      name: _field('name').text,
                      shortName: _mt && _settings.shortName != null
                          ? _field('short-name').text
                          : null,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
      if (_settings.position != null)
        _section(
          'position',
          l10n.positionTitle,
          Icons.location_on_outlined,
          RadioPositionSection(
            settings: _settings,
            protocol: widget.protocol,
            enabled: widget.enabled,
            save: widget.save,
            phoneLocation: widget.phoneLocation,
            embedded: true,
          ),
        ),
      if (_settings.channels.isNotEmpty) _channelSection(),
      _loraSection(),
      _keySection(),
    ],
  );

  RadioSettingsGroup? _advancedGroup(String section) {
    final id = switch (section) {
      'name' when _mt => 'owner',
      'position' when _mt => 'config:1',
      'channels' when _mt => 'channel:$_channelIndex',
      'lora' when _mt => 'config:5',
      'security' when _mt => 'config:7',
      _ => null,
    };
    return _settings.groups.where((group) => group.id == id).firstOrNull;
  }

  Set<String> _excludedFields(String section) => switch (section) {
    'name' => {'2', '3', '8'},
    'position' => {'1', '2', '3', '5', '10', '11', '13'},
    'channels' => {'1', '2.2', '2.3', '3'},
    'lora' => {'1', '2', '3', '4', '5', '7', '8', '9', '10', '11'},
    'security' => {'1', '3'},
    _ => const {},
  };

  Widget _section(String id, String title, IconData icon, Widget child) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: ValueKey('settings-section-$id'),
            maintainState: true,
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            leading: Icon(icon, color: MeshColors.accent),
            title: Text(title),
            subtitle: id == 'name' ? Text(_settings.name) : null,
            children: [
              SizedBox(width: double.infinity, child: child),
              if (_advancedGroup(id) case final group?)
                ListTile(
                  key: ValueKey('settings-advanced-$id'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsAdditionalOptions),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.enabled
                      ? () => widget.openGroup(group, _excludedFields(id))
                      : null,
                ),
            ],
          ),
        ),
      );

  Widget _input(
    String id,
    String label, {
    String? helper,
    String? Function(String?)? validator,
    bool enabled = true,
    bool secret = false,
    Widget? suffix,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('settings-$id'),
      controller: _field(id),
      enabled: widget.enabled && enabled,
      obscureText: secret,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        errorMaxLines: 3,
        suffixIcon: suffix,
      ),
      validator: validator,
      onChanged: !_mt && id == 'frequency' ? (_) => setState(() {}) : null,
    ),
  );

  Widget _saveButton(String id, String label, VoidCallback save) => Align(
    alignment: Alignment.centerLeft,
    child: FilledButton.icon(
      key: ValueKey('settings-save-$id'),
      onPressed: widget.enabled ? save : null,
      icon: const Icon(Icons.save_outlined),
      label: Text(label),
    ),
  );

  Widget _channelSection() => _section(
    'channels',
    l10n.settingsChannels,
    Icons.forum_outlined,
    Form(
      key: _channelForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<int>(
            key: ValueKey('settings-channel-$_channelIndex'),
            initialValue: _channelIndex,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.settingsChannelSlot),
            items: _settings.channels
                .map(
                  (channel) => DropdownMenuItem(
                    value: channel.index,
                    child: Text(
                      '${channel.index} · ${channel.name.isNotEmpty
                          ? channel.name
                          : _mt && channel.role == RadioChannelRole.primary
                          ? l10n.corePrimaryChannel
                          : l10n.coreChannel(channel.index)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: widget.enabled
                ? (value) => setState(() {
                    _channelIndex = value;
                    _loadChannel();
                    // Form.reset also invokes the dropdown's onChanged.
                    // A fresh form clears errors without replaying old values.
                    _channelForm = GlobalKey<FormState>();
                  })
                : null,
          ),
          const SizedBox(height: 16),
          _input(
            'channel-name',
            l10n.settingsChannelName,
            helper: l10n.settingsByteLimit(_mt ? 11 : 31),
            validator: (value) => _nameError(value, _mt ? 11 : 31),
          ),
          if (_mt) ...[
            DropdownButtonFormField<RadioChannelRole>(
              key: ValueKey(
                'settings-channel-role-$_channelIndex-$_channelRole',
              ),
              initialValue: _channelRole,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.settingsChannelRole),
              items: [
                DropdownMenuItem(
                  value: RadioChannelRole.disabled,
                  child: Text(l10n.settingsRoleDisabled),
                ),
                DropdownMenuItem(
                  value: RadioChannelRole.primary,
                  child: Text(l10n.settingsRolePrimary),
                ),
                DropdownMenuItem(
                  value: RadioChannelRole.secondary,
                  child: Text(l10n.settingsRoleSecondary),
                ),
              ],
              onChanged: widget.enabled
                  ? (role) => setState(() => _channelRole = role!)
                  : null,
            ),
            const SizedBox(height: 16),
          ] else
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.settingsChannelEnabled),
              value: _channelRole != RadioChannelRole.disabled,
              onChanged: widget.enabled
                  ? (enabled) => setState(
                      () => _channelRole = enabled
                          ? RadioChannelRole.primary
                          : RadioChannelRole.disabled,
                    )
                  : null,
            ),
          if (_mt)
            DropdownButtonFormField<_ChannelEncryption>(
              key: ValueKey('settings-encryption-$_channelIndex-$_encryption'),
              initialValue: _encryption,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.settingsEncryption),
              items: [
                for (final mode in _ChannelEncryption.values)
                  DropdownMenuItem(
                    value: mode,
                    child: Text(_encryptionLabel(mode)),
                  ),
              ],
              onChanged: widget.enabled
                  ? (mode) => setState(() {
                      if (mode == null || mode == _encryption) return;
                      _encryption = mode;
                      _generateChannelKey();
                    })
                  : null,
            )
          else
            Text(l10n.settingsMeshCoreEncryption),
          const SizedBox(height: 12),
          if (_mt) ...[
            Text(
              l10n.settingsPublicKeyHelp,
              style: const TextStyle(color: MeshColors.muted, height: 1.5),
            ),
            const SizedBox(height: 12),
          ],
          _input(
            'channel-key',
            l10n.settingsChannelKey,
            helper: l10n.settingsKeyHelp,
            secret: !_revealChannel,
            suffix: IconButton(
              tooltip: _revealChannel
                  ? l10n.settingsHideKey
                  : l10n.settingsShowKey,
              onPressed: widget.enabled
                  ? () => setState(() => _revealChannel = !_revealChannel)
                  : null,
              icon: Icon(
                _revealChannel
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
            validator: (value) {
              try {
                _channelKey(value ?? '');
                return null;
              } on FormatException catch (error) {
                return error.message;
              }
            },
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('settings-generate-channel-key'),
              onPressed:
                  widget.enabled &&
                      _encryption != _ChannelEncryption.none &&
                      _encryption != _ChannelEncryption.standard
                  ? () => setState(_generateChannelKey)
                  : null,
              icon: const Icon(Icons.key_rounded),
              label: Text(l10n.settingsGenerateKey),
            ),
          ),
          if (_keyGenerated) Text(l10n.settingsKeyNeedsSave),
          const SizedBox(height: 8),
          _saveButton('channel', l10n.settingsSaveChannel, () {
            if (!_channelForm.currentState!.validate() ||
                _channelIndex == null) {
              return;
            }
            unawaited(
              widget.save(
                RadioChannelChange(
                  sessionToken: _settings.sessionToken,
                  channel: RadioChannelSettings(
                    index: _channelIndex!,
                    name: _field('channel-name').text,
                    key: _channelKey(_field('channel-key').text),
                    role: _channelRole,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    ),
  );

  List<int> _channelKey(String text) {
    if (!_mt && _channelRole == RadioChannelRole.disabled) {
      return List.filled(16, 0);
    }
    if (_mt) {
      final key = _base64Key(text);
      final matches = switch (_encryption) {
        _ChannelEncryption.none =>
          key.isEmpty || (key.length == 1 && key.first == 0),
        _ChannelEncryption.standard => listEquals(key, [1]),
        _ChannelEncryption.simple => key.length == 1 && key.first > 1,
        _ChannelEncryption.aes128 => key.length == 16,
        _ChannelEncryption.aes256 => key.length == 32,
      };
      if (!matches) {
        throw FormatException(l10n.settingsKeyLength);
      }
      return key;
    }
    final clean = text.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(clean)) {
      throw FormatException(l10n.settingsKey128Required);
    }
    return [
      for (var i = 0; i < 32; i += 2)
        int.parse(clean.substring(i, i + 2), radix: 16),
    ];
  }

  MeshCoreRadioPreset? get _communityPreset {
    final frequency = _decimal(_field('frequency').text);
    final bandwidth = _decimal(_field('bandwidth').text);
    final sf = int.tryParse(_field('sf').text);
    final cr = int.tryParse(_field('cr').text);
    if (frequency == null || bandwidth == null || sf == null || cr == null) {
      return null;
    }
    final draft = RadioLoRaSettings(
      frequencyMhz: frequency,
      bandwidthKhz: bandwidth,
      spreadingFactor: sf,
      codingRate: cr,
      pathHashSize: _pathHashSize,
    );
    final matches = meshCoreRadioPresets.where(
      (preset) => preset.matches(draft),
    );
    return matches
            .where((preset) => preset.id == _selectedPresetId)
            .firstOrNull ??
        matches.firstOrNull;
  }

  Future<void> _chooseCommunityPreset() async {
    final chosen = await showDialog<MeshCoreRadioPreset>(
      context: context,
      builder: (context) {
        var query = '';
        return StatefulBuilder(
          builder: (context, updateDialog) {
            final matches = meshCoreRadioPresets
                .where(
                  (preset) => '${preset.name} ${preset.frequencyMhz}'
                      .toLowerCase()
                      .contains(query.trim().toLowerCase()),
                )
                .toList();
            return AlertDialog(
              title: Text(l10n.settingsCommunityPreset),
              content: SizedBox(
                width: double.maxFinite,
                height: 380,
                child: Column(
                  children: [
                    TextField(
                      key: const ValueKey('settings-preset-search'),
                      decoration: InputDecoration(
                        labelText: l10n.settingsPresetSearch,
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (value) => updateDialog(() => query = value),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: matches.isEmpty
                          ? Center(child: Text(l10n.settingsNoPresetMatches))
                          : ListView.builder(
                              itemCount: matches.length,
                              itemBuilder: (context, index) {
                                final preset = matches[index];
                                final supported =
                                    preset.pathHashSize == null ||
                                    _settings.lora.pathHashSize != null;
                                return ListTile(
                                  key: ValueKey('settings-preset-${preset.id}'),
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(preset.name),
                                  enabled: supported,
                                  subtitle: Text(
                                    supported
                                        ? l10n.settingsPresetParameters(
                                            preset.frequencyMhz.toString(),
                                            preset.bandwidthKhz.toString(),
                                            preset.spreadingFactor.toString(),
                                            preset.codingRate.toString(),
                                          )
                                        : l10n.settingsPresetUnsupported,
                                  ),
                                  onTap: supported
                                      ? () => Navigator.of(context).pop(preset)
                                      : null,
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.settingsClosePresetPicker),
                ),
              ],
            );
          },
        );
      },
    );
    if (!mounted || chosen == null || !widget.enabled) return;
    setState(() {
      _put('frequency', chosen.frequencyMhz);
      _put('bandwidth', chosen.bandwidthKhz);
      _put('sf', chosen.spreadingFactor);
      _put('cr', chosen.codingRate);
      _pathHashSize = chosen.pathHashSize ?? _pathHashSize;
      _selectedPresetId = chosen.id;
    });
  }

  Widget _radioChoice(String id, String label, List<num> choices) {
    final selected = _decimal(_field(id).text);
    final values = <num>[...choices];
    if (selected != null && !values.contains(selected)) values.add(selected);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<num>(
        key: ValueKey('settings-$id-$selected'),
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final value in values)
            DropdownMenuItem(value: value, child: Text(value.toString())),
        ],
        validator: (value) => value == null ? l10n.settingsSelectOption : null,
        onChanged: widget.enabled
            ? (value) => setState(
                () => _put(id, id == 'bandwidth' ? value : value?.toInt()),
              )
            : null,
      ),
    );
  }

  Widget _loraSection() {
    final original = _settings.lora;
    final manual = !_mt || !_usePreset;
    return _section(
      'lora',
      l10n.settingsLoRa,
      Icons.settings_input_antenna_rounded,
      Form(
        key: _loraForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_mt) ...[
              Text(
                l10n.settingsCommunityPreset,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('settings-community-preset'),
                onPressed: widget.enabled ? _chooseCommunityPreset : null,
                icon: const Icon(Icons.search),
                label: Text(
                  _communityPreset?.name ?? l10n.settingsCustomPreset,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.settingsCommunityPresetHelp,
                style: const TextStyle(color: MeshColors.muted, height: 1.5),
              ),
              const SizedBox(height: 16),
            ],
            if (_mt) ...[
              if (original.region != null)
                _option(
                  'region',
                  l10n.settingsRegion,
                  _region,
                  original.regions,
                  (value) => _region = value,
                ),
              SwitchListTile.adaptive(
                key: const ValueKey('settings-use-preset'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.settingsUsePreset),
                value: _usePreset,
                onChanged: widget.enabled
                    ? (value) => setState(() => _usePreset = value)
                    : null,
              ),
              if (_usePreset)
                _option(
                  'preset',
                  l10n.settingsPreset,
                  _preset,
                  original.presets,
                  (value) => _preset = value,
                ),
            ],
            if (original.frequencyMhz != null)
              _input(
                'frequency',
                l10n.settingsFrequency,
                number: true,
                validator: (value) => _rangeError(value, 150, 2500),
              ),
            if (!_mt) ...[
              _radioChoice(
                'bandwidth',
                l10n.settingsBandwidth,
                meshCoreBandwidthsKhz,
              ),
              _radioChoice(
                'sf',
                l10n.settingsSpreadingFactor,
                meshCoreSpreadingFactors,
              ),
              _radioChoice('cr', l10n.settingsCodingRate, meshCoreCodingRates),
            ],
            if (_mt && manual) ...[
              _input(
                'bandwidth',
                l10n.settingsBandwidth,
                number: true,
                validator: (value) {
                  if (_mt && _decimal(value) == original.bandwidthKhz) {
                    return null;
                  }
                  final error = _rangeError(value, 7, _mt ? 1625 : 500);
                  if (error != null) return error;
                  if (_mt &&
                      !const [
                        20.0,
                        31.25,
                        62.5,
                        125.0,
                        203.125,
                        250.0,
                        406.25,
                        500.0,
                        812.5,
                        1625.0,
                      ].contains(_decimal(value))) {
                    return l10n.settingsBandwidthValues;
                  }
                  return null;
                },
              ),
              _input(
                'sf',
                l10n.settingsSpreadingFactor,
                number: true,
                validator: (value) => _rangeError(value, 5, 12, integer: true),
              ),
              _input(
                'cr',
                l10n.settingsCodingRate,
                number: true,
                validator: (value) => _rangeError(value, 5, 8, integer: true),
              ),
            ],
            if (original.txPower != null)
              _input(
                'tx-power',
                l10n.settingsTxPower,
                number: true,
                validator: (value) {
                  if (_mt &&
                      int.tryParse((value ?? '').trim()) == original.txPower) {
                    return null;
                  }
                  return _rangeError(
                    value,
                    _mt ? 0 : -9,
                    _mt ? 30 : min(original.maxTxPower ?? 127, 127),
                    integer: true,
                  );
                },
              ),
            if (original.frequencySlot != null)
              _input(
                'frequency-slot',
                l10n.settingsFrequencySlot,
                number: true,
                validator: (value) =>
                    _rangeError(value, 0, 65535, integer: true),
              ),
            if (original.hopLimit != null)
              _input(
                'hops',
                l10n.settingsHopLimit,
                number: true,
                validator: (value) => _rangeError(value, 0, 7, integer: true),
              ),
            if (original.txEnabled != null)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.settingsTxEnabled),
                value: _txEnabled,
                onChanged: widget.enabled
                    ? (value) => setState(() => _txEnabled = value)
                    : null,
              ),
            const SizedBox(height: 8),
            _saveButton('lora', l10n.settingsSaveLoRa, () {
              if (!_loraForm.currentState!.validate()) return;
              unawaited(
                widget.save(
                  RadioLoRaChange(
                    sessionToken: _settings.sessionToken,
                    lora: RadioLoRaSettings(
                      region: _region,
                      regions: original.regions,
                      usePreset: _mt && _usePreset,
                      preset: _mt ? _preset : null,
                      presets: original.presets,
                      bandwidthKhz: manual
                          ? _decimal(_field('bandwidth').text)!
                          : original.bandwidthKhz,
                      spreadingFactor: manual
                          ? int.parse(_field('sf').text.trim())
                          : original.spreadingFactor,
                      codingRate: manual
                          ? int.parse(_field('cr').text.trim())
                          : original.codingRate,
                      frequencyMhz: original.frequencyMhz == null
                          ? null
                          : _decimal(_field('frequency').text),
                      frequencySlot: original.frequencySlot == null
                          ? null
                          : int.parse(_field('frequency-slot').text.trim()),
                      txPower: original.txPower == null
                          ? null
                          : int.parse(_field('tx-power').text.trim()),
                      maxTxPower: original.maxTxPower,
                      hopLimit: original.hopLimit == null
                          ? null
                          : int.parse(_field('hops').text.trim()),
                      txEnabled: original.txEnabled == null ? null : _txEnabled,
                      pathHashSize: _pathHashSize,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _option(
    String id,
    String label,
    int? selected,
    List<RadioSettingOption> options,
    ValueChanged<int?> setValue,
  ) {
    final available = [...options];
    if (selected != null &&
        !available.any((option) => option.value == selected)) {
      available.add(
        RadioSettingOption(selected, l10n.settingsUnknownOption(selected)),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<int>(
        key: ValueKey('settings-$id-$selected'),
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, errorMaxLines: 3),
        items: available
            .map(
              (option) => DropdownMenuItem(
                value: option.value,
                child: Text(option.label, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        validator: (value) => value == null ? l10n.settingsSelectOption : null,
        onChanged: widget.enabled
            ? (value) => setState(() => setValue(value))
            : null,
      ),
    );
  }

  Widget _keySection() => _section(
    'security',
    l10n.settingsGroupSecurity,
    Icons.shield_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.settingsOwnPublicKey,
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        SelectableText(
          _settings.publicKey.isEmpty
              ? l10n.settingsNotReported
              : _mt
              ? base64Encode(_settings.publicKey)
              : _hex(_settings.publicKey),
          key: const ValueKey('settings-public-key'),
          style: const TextStyle(fontSize: 12),
        ),
        if (_mt && _settings.adminKeys != null) ...[
          const SizedBox(height: 24),
          Text(
            l10n.settingsAdminKeys,
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.settingsAdminHelp,
            style: TextStyle(color: MeshColors.muted, height: 1.5),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.enabled
                  ? () => setState(() => _revealAdmins = !_revealAdmins)
                  : null,
              icon: Icon(
                _revealAdmins
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              label: Text(
                _revealAdmins
                    ? l10n.settingsHideAdmins
                    : l10n.settingsShowAdmins,
              ),
            ),
          ),
          Form(
            key: _adminForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 3; i++)
                  _input(
                    'admin-$i',
                    l10n.settingsAdminKey(i + 1),
                    secret: !_revealAdmins,
                    validator: (value) {
                      if ((value ?? '').trim().isEmpty) return null;
                      try {
                        if (_base64Key(value!).length == 32) return null;
                      } on FormatException {
                        /* Show an input-only error, never key contents. */
                      }
                      return l10n.settingsAdminKeyInvalid;
                    },
                  ),
                if (_adminError case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                _saveButton('admin', l10n.settingsSaveAdmins, () {
                  if (!_adminForm.currentState!.validate()) return;
                  final keys = [
                    for (var i = 0; i < 3; i++)
                      if (_field('admin-$i').text.trim().isNotEmpty)
                        _base64Key(_field('admin-$i').text),
                  ];
                  if (keys.map(base64Encode).toSet().length != keys.length) {
                    setState(() => _adminError = l10n.settingsDuplicateAdmins);
                    return;
                  }
                  setState(() => _adminError = null);
                  unawaited(
                    widget.save(
                      RadioAdminKeysChange(
                        sessionToken: _settings.sessionToken,
                        keys: keys,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  String _hex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  List<int> _base64Key(String text) {
    try {
      return base64Decode(text.replaceAll(RegExp(r'\s'), ''));
    } on FormatException {
      throw FormatException(l10n.settingsInvalidKey);
    }
  }

  String? _nameError(String? value, int maxBytes, {bool required = false}) {
    final text = value ?? '';
    if (required && text.trim().isEmpty) return l10n.settingsNameRequired;
    if (text.runes.any((rune) => rune < 32 || rune == 127)) {
      return l10n.settingsControlCharacters;
    }
    if (utf8.encode(text).length > maxBytes) {
      return l10n.settingsNameTooLong(maxBytes);
    }
    return null;
  }

  double? _decimal(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  String? _rangeError(
    String? text,
    num minimum,
    num maximum, {
    bool integer = false,
  }) {
    final value = integer ? int.tryParse((text ?? '').trim()) : _decimal(text);
    if (value == null ||
        !value.isFinite ||
        value < minimum ||
        value > maximum) {
      return integer
          ? l10n.settingsIntegerRange(minimum.toString(), maximum.toString())
          : l10n.settingsNumberRange(minimum.toString(), maximum.toString());
    }
    return null;
  }
}

class _SettingsCatalogPage extends StatelessWidget {
  const _SettingsCatalogPage({
    required this.title,
    required this.controller,
    required this.endpoint,
    required this.groups,
    required this.openGroup,
  });

  final String title;
  final AppController controller;
  final RadioEndpoint endpoint;
  final List<RadioSettingsGroup> groups;
  final Future<void> Function(RadioSettingsGroup) openGroup;

  IconData _icon(RadioSettingsGroup group) => switch (group.id) {
    'config:0' || 'custom' => Icons.memory_rounded,
    'config:2' => Icons.battery_charging_full_rounded,
    'config:3' || 'module:0' => Icons.wifi_rounded,
    'config:4' || 'config:9' => Icons.display_settings_rounded,
    'config:6' || 'pin' => Icons.bluetooth_rounded,
    'module:2' => Icons.notifications_outlined,
    'module:5' => Icons.monitor_heart_outlined,
    'module:6' || 'module:13' => Icons.chat_bubble_outline_rounded,
    'module:7' => Icons.volume_up_outlined,
    'module:10' => Icons.lightbulb_outline_rounded,
    'autoAdd' => Icons.people_outline_rounded,
    'tuning' || 'scope' || 'repeater' => Icons.settings_input_antenna_rounded,
    _ => Icons.tune_rounded,
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (index, group) in groups.indexed) ...[
                    if (index > 0) const Divider(height: 1, indent: 56),
                    ListTile(
                      key: ValueKey('settings-group-${group.id}'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Icon(_icon(group), color: MeshColors.accent),
                      title: Text(radioSettingsGroupTitle(group, context.l10n)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: endpoint.isReady ? () => openGroup(group) : null,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
