import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../l10n/l10n.dart';
import '../l10n/runtime_text.dart';
import '../l10n/settings_field_text.dart';
import '../radio/radio_endpoint.dart';
import '../radio/radio_settings.dart';
import '../radio/meshcore_command_queue.dart';
import 'app_theme.dart';

String radioSettingsGroupTitle(
  RadioSettingsGroup group,
  AppLocalizations l10n,
) {
  if (group.id.startsWith('channel:')) {
    return l10n.coreChannel(int.parse(group.id.split(':')[1]));
  }
  return switch (group.id) {
    'owner' => l10n.settingsGroupUser,
    'config:0' => l10n.settingsGroupDevice,
    'config:1' => l10n.settingsGroupPosition,
    'config:2' => l10n.settingsGroupPower,
    'config:3' => l10n.settingsGroupNetwork,
    'config:4' => l10n.settingsGroupDisplay,
    'config:5' => l10n.settingsGroupLoRa,
    'config:6' => l10n.settingsGroupBluetooth,
    'config:7' => l10n.settingsGroupSecurity,
    'config:9' => l10n.settingsGroupDeviceUi,
    'module:0' => l10n.settingsGroupMqtt,
    'module:1' => l10n.settingsGroupSerial,
    'module:2' => l10n.settingsGroupNotification,
    'module:3' => l10n.settingsGroupStoreForward,
    'module:4' => l10n.settingsGroupRangeTest,
    'module:5' => l10n.settingsGroupTelemetry,
    'module:6' => l10n.settingsGroupCannedMessages,
    'cannedMessages' => l10n.settingsGroupMessageTexts,
    'module:7' => l10n.settingsGroupAudio,
    'module:8' => l10n.settingsGroupRemoteHardware,
    'module:9' => l10n.settingsGroupNeighborInfo,
    'module:10' => l10n.settingsGroupAmbientLighting,
    'module:11' => l10n.settingsGroupDetectionSensor,
    'module:12' => l10n.settingsGroupPaxcounter,
    'module:13' => l10n.settingsGroupStatusMessage,
    'module:14' => l10n.settingsGroupTrafficManagement,
    'module:15' => l10n.settingsGroupTak,
    'module:16' => l10n.settingsGroupMeshBeacon,
    'ringtone' => l10n.settingsGroupRingtone,
    'other' => l10n.settingsGroupOtherParams,
    'tuning' => l10n.settingsGroupTuning,
    'autoAdd' => l10n.settingsGroupAutoAdd,
    'custom' => l10n.settingsGroupCustom,
    'repeater' => l10n.settingsGroupRepeater,
    'scope' => l10n.settingsGroupScope,
    'pin' => l10n.settingsGroupPin,
    _ => group.label,
  };
}

class RadioSettingsGroupPage extends StatefulWidget {
  const RadioSettingsGroupPage({
    super.key,
    required this.controller,
    required this.slotIndex,
    required this.group,
    this.excludedFieldIds = const {},
    this.relatedGroups = const [],
  });
  final AppController controller;
  final int slotIndex;
  final RadioSettingsGroup group;
  final Set<String> excludedFieldIds;
  final List<RadioSettingsGroup> relatedGroups;

  @override
  State<RadioSettingsGroupPage> createState() => _RadioSettingsGroupPageState();
}

class _RadioSettingsGroupPageState extends State<RadioSettingsGroupPage> {
  late final RadioEndpoint _endpoint;
  late final String? _deviceId;
  RadioSettingsDocument? _document;
  String? _error;
  String? _notice;
  bool _busy = false;
  bool _saving = false;
  bool _verified = false;
  bool _dirty = false;
  bool _leaving = false;
  int _operation = 0;
  int _revision = 0;

  AppLocalizations get l10n => context.l10n;
  RadioSlot get _slot => widget.controller.slots[widget.slotIndex];
  bool get _bound =>
      identical(_slot.endpoint, _endpoint) &&
      _deviceId ==
          (_endpoint.deviceId ?? _slot.savedRadio?.deviceId)
              ?.trim()
              .toLowerCase();
  bool get _canRead =>
      _bound &&
      _endpoint.isReady &&
      !_busy &&
      !_slot.busy &&
      !_slot.settingsBusy &&
      !_slot.isSending;

  @override
  void initState() {
    super.initState();
    _endpoint = _slot.endpoint;
    _deviceId = _endpoint.deviceId?.trim().toLowerCase();
    widget.controller.addListener(_changed);
    scheduleMicrotask(() {
      if (mounted) unawaited(_read());
    });
  }

  void _changed() {
    if (!mounted) return;
    if (!_bound ||
        !_endpoint.isReady ||
        _document != null &&
            !identical(
              _document!.sessionToken,
              _endpoint.settingsSessionToken,
            )) {
      _document = null;
      if (!_saving || !_bound) {
        _operation++;
        _busy = false;
      }
    }
    setState(() {});
  }

  Future<void> _read() async {
    if (!_canRead) return;
    if (_dirty && !await _confirmDiscard()) return;
    if (!mounted || !_canRead) return;
    final operation = ++_operation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final document = await widget.controller.readRadioSettingsGroup(
        widget.slotIndex,
        widget.group.id,
      );
      if (!mounted || operation != _operation || !_bound) return;
      setState(() {
        _document = document;
        _revision++;
        _notice = null;
        _dirty = false;
      });
    } catch (error) {
      if (mounted && operation == _operation) {
        setState(
          () => _error =
              error is UnsupportedError ||
                  error is MeshCoreCommandException && error.code == 1
              ? l10n.settingsFirmwareUnsupported
              : l10n.settingsReadFailed(localizeRuntimeError(error, l10n)),
        );
      }
    } finally {
      if (mounted && operation == _operation) setState(() => _busy = false);
    }
  }

  Future<void> _save(Map<String, Object?> values) async {
    final document = _document;
    if (!_canRead || document == null || values.isEmpty) return;
    final operation = ++_operation;
    setState(() {
      _busy = true;
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      final result = await widget.controller.saveRadioSettings(
        widget.slotIndex,
        RadioSettingsGroupChange(
          sessionToken: document.sessionToken,
          groupId: document.groupId,
          values: values,
        ),
      );
      if (!mounted || operation != _operation || !_bound) return;
      setState(() {
        _verified = result.status == SettingsWriteStatus.verified;
        _notice = _verified
            ? l10n.settingsSavedNotice
            : localizeRuntimeText(result.description, l10n);
        _document = _verified ? result.document : null;
        _revision++;
        _dirty = false;
      });
    } catch (error) {
      if (mounted && operation == _operation) {
        setState(() {
          _error = l10n.settingsSaveFailed(localizeRuntimeError(error, l10n));
          _document = null;
        });
      }
    } finally {
      if (mounted && operation == _operation) {
        setState(() {
          _busy = false;
          _saving = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _operation++;
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  Future<bool> _confirmDiscard() async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.settingsDiscardTitle),
          content: Text(l10n.settingsDiscardBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.settingsKeepEditing),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.settingsDiscard),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _showHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(radioSettingsGroupTitle(widget.group, l10n)),
      content: SingleChildScrollView(child: Text(l10n.settingsGroupHelp)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.settingsClose),
        ),
      ],
    ),
  );

  Future<void> _openRelated(RadioSettingsGroup group) async {
    if (!_canRead) return;
    if (_dirty) {
      if (!await _confirmDiscard() || !mounted || !_canRead) return;
      setState(() {
        _document = null;
        _revision++;
        _dirty = false;
      });
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RadioSettingsGroupPage(
          controller: widget.controller,
          slotIndex: widget.slotIndex,
          group: group,
        ),
      ),
    );
    if (mounted) await _read();
  }

  Widget _status(String text, IconData icon, Color color, String key) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: MeshColors.panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: .35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text,
                    key: ValueKey(key),
                    style: TextStyle(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: !_dirty || _leaving,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || _leaving) return;
      if (!await _confirmDiscard() || !context.mounted) return;
      setState(() => _leaving = true);
      Navigator.of(context).pop();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          radioSettingsGroupTitle(widget.group, l10n),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            key: const ValueKey('settings-group-refresh'),
            tooltip: l10n.settingsRefresh,
            onPressed: _canRead ? _read : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: l10n.settingsHelp,
            onPressed: _showHelp,
            icon: const Icon(Icons.info_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: LinearProgressIndicator(),
              ),
            if (_error != null)
              _status(
                _error!,
                Icons.error_outline_rounded,
                Theme.of(context).colorScheme.error,
                'settings-group-error',
              ),
            if (_notice != null)
              _status(
                _notice!,
                _verified
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                _verified ? MeshColors.accent : MeshColors.muted,
                'settings-group-result',
              ),
            if (!_bound)
              Text(l10n.settingsBindingLost)
            else if (!_endpoint.isReady)
              Text(l10n.settingsWaiting),
            if (_document case final document?)
              RadioSettingsFieldsEditor(
                key: ValueKey(_revision),
                document: document,
                excludedFieldIds: widget.excludedFieldIds,
                enabled: _canRead,
                save: _save,
                onDirtyChanged: (dirty) => setState(() => _dirty = dirty),
              ),
            if (widget.relatedGroups.isNotEmpty) ...[
              const SizedBox(height: 20),
              Card(
                child: Column(
                  children: [
                    for (
                      var index = 0;
                      index < widget.relatedGroups.length;
                      index++
                    ) ...[
                      if (index > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        key: ValueKey(
                          'settings-group-${widget.relatedGroups[index].id}',
                        ),
                        leading: Icon(
                          widget.relatedGroups[index].id == 'ringtone'
                              ? Icons.music_note_outlined
                              : Icons.text_snippet_outlined,
                          color: MeshColors.accent,
                        ),
                        title: Text(
                          radioSettingsGroupTitle(
                            widget.relatedGroups[index],
                            l10n,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _canRead
                            ? () => _openRelated(widget.relatedGroups[index])
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class RadioSettingsFieldsEditor extends StatefulWidget {
  const RadioSettingsFieldsEditor({
    super.key,
    required this.document,
    required this.enabled,
    required this.save,
    this.onDirtyChanged,
    this.excludedFieldIds = const {},
  });
  final RadioSettingsDocument document;
  final bool enabled;
  final Future<void> Function(Map<String, Object?>) save;
  final ValueChanged<bool>? onDirtyChanged;
  final Set<String> excludedFieldIds;

  @override
  State<RadioSettingsFieldsEditor> createState() =>
      _RadioSettingsFieldsEditorState();
}

class _RadioSettingsFieldsEditorState extends State<RadioSettingsFieldsEditor> {
  final _form = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _changes = <String, Object?>{};
  final _revealed = <String>{};
  final _listFields = <String, List<RadioSettingsField>>{};
  final _listSources = <String, List<int?>>{};
  final _structuralLists = <String>{};
  final _expanded = <String, bool>{};
  int _newEntry = 0;
  AppLocalizations get l10n => context.l10n;

  TextEditingController _controller(RadioSettingsField field) =>
      _controllers.putIfAbsent(
        field.id,
        () => TextEditingController(
          text: field.repeated
              ? (field.value as List).join('\n')
              : field.value?.toString() ?? '',
        ),
      );

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _set(RadioSettingsField field, Object? value) {
    Object? normalize(Object? input) {
      if (field.kind == RadioSettingsFieldKind.integer ||
          field.kind == RadioSettingsFieldKind.choice) {
        return BigInt.tryParse('$input')?.toString() ?? input;
      }
      if (field.kind == RadioSettingsFieldKind.decimal) {
        return double.tryParse('$input'.replaceAll(',', '.')) ?? input;
      }
      return input;
    }

    Object? comparable(Object? input) => field.repeated && input is List
        ? input.map(normalize).toList()
        : normalize(input);
    setState(() {
      if (jsonEncode(comparable(value)) ==
          jsonEncode(comparable(field.value))) {
        _changes.remove(field.id);
      } else {
        _changes[field.id] = value;
      }
    });
    widget.onDirtyChanged?.call(
      _changes.isNotEmpty || _structuralLists.isNotEmpty,
    );
  }

  RadioSettingsField _prefix(RadioSettingsField field, String prefix) =>
      RadioSettingsField(
        id: '$prefix.${field.id}',
        label: field.label,
        kind: field.kind,
        value: field.value,
        description: field.description,
        unit: field.unit,
        minimum: field.minimum,
        maximum: field.maximum,
        maximumBytes: field.maximumBytes,
        sensitive: field.sensitive,
        readOnly: field.readOnly,
        repeated: field.repeated,
        options: field.options,
        children: [for (final child in field.children) _prefix(child, prefix)],
        element: field.element,
      );

  Map<String, Object?> _values(List<RadioSettingsField> fields) => {
    for (final field in fields)
      if (!field.readOnly)
        field.id.split('.').last: field.kind == RadioSettingsFieldKind.group
            ? _values(field.children)
            : _changes[field.id] ?? field.value,
  };

  Map<String, Object?> _saveValues() {
    final result = Map<String, Object?>.of(_changes);
    for (final id in _structuralLists) {
      result.removeWhere((key, _) => key.startsWith('$id.'));
      final entries = _listFields[id]!;
      result[id] = [
        for (var index = 0; index < entries.length; index++)
          RadioSettingsListEntry(
            originalIndex: _listSources[id]![index],
            values: _values(entries[index].children),
          ),
      ];
    }
    return result;
  }

  String? _validate(RadioSettingsField field, String? input) {
    if (field.readOnly) return null;
    final values = field.repeated
        ? (input ?? '').split('\n').where((value) => value.trim().isNotEmpty)
        : [input ?? ''];
    for (final value in values) {
      if (field.kind == RadioSettingsFieldKind.integer) {
        final number = BigInt.tryParse(value.trim());
        if (number == null ||
            field.minimum != null && number < BigInt.from(field.minimum!) ||
            field.maximum != null && number > BigInt.from(field.maximum!)) {
          return l10n.settingsInvalidValue;
        }
      } else if (field.kind == RadioSettingsFieldKind.decimal) {
        final number = double.tryParse(value.trim().replaceAll(',', '.'));
        if (number == null ||
            !number.isFinite ||
            field.minimum != null && number < field.minimum! ||
            field.maximum != null && number > field.maximum!) {
          return l10n.settingsInvalidValue;
        }
      } else if (field.kind == RadioSettingsFieldKind.bytes) {
        try {
          base64Decode(value.trim());
        } on FormatException {
          return l10n.settingsInvalidValue;
        }
      }
      if (field.maximumBytes != null &&
          utf8.encode(value).length > field.maximumBytes!) {
        return l10n.settingsNameTooLong(field.maximumBytes!);
      }
    }
    return null;
  }

  RadioSettingsField? _visibleField(RadioSettingsField field) {
    if (widget.excludedFieldIds.any(
      (id) => field.id == id || field.id.startsWith('$id.'),
    )) {
      return null;
    }
    if (field.kind != RadioSettingsFieldKind.group) return field;
    final children = [
      for (final child in field.children) ?_visibleField(child),
    ];
    if (!field.repeated && children.isEmpty) return null;
    return RadioSettingsField(
      id: field.id,
      label: field.label,
      kind: field.kind,
      value: field.value,
      description: field.description,
      unit: field.unit,
      minimum: field.minimum,
      maximum: field.maximum,
      maximumBytes: field.maximumBytes,
      sensitive: field.sensitive,
      readOnly: field.readOnly,
      repeated: field.repeated,
      options: field.options,
      children: children,
      element: field.element,
    );
  }

  String _help(RadioSettingsField field) {
    final description = settingsFieldDescription(field, l10n);
    return [
      if (description.trim().isNotEmpty) description,
      ?field.unit,
      if (field.readOnly) l10n.settingsFieldReadOnly,
      if (field.repeated) l10n.settingsListHelp,
    ].join('\n\n');
  }

  Widget? _helpButton(RadioSettingsField field) {
    final help = _help(field);
    if (help.isEmpty) return null;
    return IconButton(
      key: ValueKey('settings-field-help-${field.id}'),
      tooltip: l10n.settingsHelp,
      visualDensity: VisualDensity.compact,
      icon: const Icon(Icons.info_outline_rounded, size: 20),
      color: MeshColors.muted,
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(settingsFieldLabel(field, l10n)),
          content: SingleChildScrollView(child: Text(help)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.settingsClose),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(RadioSettingsField field) => Row(
    children: [
      Expanded(
        child: Text(
          settingsFieldLabel(field, l10n),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      if (field.readOnly) ...[
        const SizedBox(width: 6),
        const Icon(
          Icons.lock_outline_rounded,
          size: 16,
          color: MeshColors.muted,
        ),
      ],
      ?_helpButton(field),
    ],
  );

  Widget _field(RadioSettingsField field, {bool initiallyExpanded = false}) {
    final enabled = widget.enabled && !field.readOnly;
    if (field.kind == RadioSettingsFieldKind.group) {
      final children = field.repeated
          ? _listFields.putIfAbsent(field.id, () => List.of(field.children))
          : field.children;
      if (field.repeated) {
        _listSources.putIfAbsent(
          field.id,
          () => [
            for (final child in field.children)
              int.tryParse(child.id.substring(field.id.length + 1)),
          ],
        );
      }
      return Card(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('settings-field-group-${field.id}'),
            maintainState: true,
            initiallyExpanded: initiallyExpanded || field.repeated,
            onExpansionChanged: (expanded) =>
                setState(() => _expanded[field.id] = expanded),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 2,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            title: Text(
              settingsFieldLabel(field, l10n),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?_helpButton(field),
                Icon(
                  (_expanded[field.id] ?? (initiallyExpanded || field.repeated))
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
              ],
            ),
            children: [
              for (var index = 0; index < children.length; index++) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _field(
                    children[index],
                    initiallyExpanded: field.repeated,
                  ),
                ),
                if (field.repeated && !field.readOnly)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.remove_circle_outline),
                      label: Text(l10n.settingsRemoveEntry),
                      onPressed: enabled
                          ? () {
                              setState(() {
                                children.removeAt(index);
                                _listSources[field.id]!.removeAt(index);
                                _structuralLists.add(field.id);
                              });
                              widget.onDirtyChanged?.call(true);
                            }
                          : null,
                    ),
                  ),
              ],
              if (field.repeated && field.element != null && !field.readOnly)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(l10n.settingsAddEntry),
                    onPressed: enabled
                        ? () {
                            final prefix = '${field.id}.new${_newEntry++}';
                            setState(() {
                              children.add(
                                RadioSettingsField(
                                  id: prefix,
                                  label: '${children.length + 1}',
                                  kind: RadioSettingsFieldKind.group,
                                  children: [
                                    for (final child in field.element!.children)
                                      _prefix(child, prefix),
                                  ],
                                ),
                              );
                              _listSources[field.id]!.add(null);
                              _structuralLists.add(field.id);
                            });
                            widget.onDirtyChanged?.call(true);
                          }
                        : null,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (!field.repeated && field.kind == RadioSettingsFieldKind.boolean) {
      final value = (_changes[field.id] ?? field.value) as bool;
      return InkWell(
        key: ValueKey('settings-field-${field.id}'),
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? () => _set(field, !value) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Row(
            children: [
              Expanded(child: _label(field)),
              const SizedBox(width: 8),
              Semantics(
                label: settingsFieldLabel(field, l10n),
                child: Switch(
                  value: value,
                  onChanged: enabled ? (value) => _set(field, value) : null,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!field.repeated &&
        field.kind == RadioSettingsFieldKind.choice &&
        field.options.any((option) => option.value == field.value)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _label(field),
            const SizedBox(height: 6),
            Semantics(
              label: settingsFieldLabel(field, l10n),
              child: DropdownButtonFormField<int>(
                key: ValueKey('settings-field-${field.id}'),
                initialValue: (_changes[field.id] ?? field.value) as int,
                isExpanded: true,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                items: [
                  for (final option in field.options)
                    DropdownMenuItem(
                      value: option.value,
                      child: Text(
                        settingsFieldOptionLabel(field, option, l10n),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: enabled ? (value) => _set(field, value) : null,
              ),
            ),
          ],
        ),
      );
    }
    final multiline =
        field.repeated ||
        field.kind == RadioSettingsFieldKind.text &&
            (widget.document.groupId == 'cannedMessages' ||
                '${field.value ?? ''}'.contains('\n'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(field),
          const SizedBox(height: 6),
          Semantics(
            label: settingsFieldLabel(field, l10n),
            child: TextFormField(
              key: ValueKey('settings-field-${field.id}'),
              controller: _controller(field),
              enabled: enabled,
              obscureText: field.sensitive && !_revealed.contains(field.id),
              minLines: field.sensitive || !multiline ? 1 : 2,
              maxLines: field.sensitive
                  ? 1
                  : multiline
                  ? 6
                  : 1,
              keyboardType:
                  field.kind == RadioSettingsFieldKind.integer ||
                      field.kind == RadioSettingsFieldKind.decimal
                  ? const TextInputType.numberWithOptions(
                      signed: true,
                      decimal: true,
                    )
                  : TextInputType.text,
              autocorrect: false,
              enableSuggestions: !field.sensitive,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                suffixText: field.unit,
                helperText: field.repeated ? l10n.settingsListHelp : null,
                suffixIcon: field.sensitive
                    ? IconButton(
                        tooltip: _revealed.contains(field.id)
                            ? l10n.settingsHideKey
                            : l10n.settingsShowKey,
                        icon: Icon(
                          _revealed.contains(field.id)
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () => setState(() {
                          if (!_revealed.add(field.id)) {
                            _revealed.remove(field.id);
                          }
                        }),
                      )
                    : null,
              ),
              validator: (value) => _validate(field, value),
              onChanged: (value) => _set(
                field,
                field.repeated
                    ? value
                          .split('\n')
                          .where((entry) => entry.trim().isNotEmpty)
                          .toList()
                    : value,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[];
    final fields = <RadioSettingsField>[];
    void flush() {
      if (fields.isEmpty) {
        return;
      }
      sections.add(
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < fields.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 14, endIndent: 14),
                _field(fields[index]),
              ],
            ],
          ),
        ),
      );
      fields.clear();
    }

    for (final field in widget.document.fields) {
      final visible = _visibleField(field);
      if (visible == null) {
        continue;
      }
      if (visible.kind == RadioSettingsFieldKind.group) {
        flush();
        sections.add(_field(visible));
      } else {
        fields.add(visible);
      }
    }
    flush();
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < sections.length; index++) ...[
            if (index > 0) const SizedBox(height: 12),
            sections[index],
          ],
          if (sections.isNotEmpty) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('settings-group-save'),
              onPressed:
                  widget.enabled &&
                      (_changes.isNotEmpty || _structuralLists.isNotEmpty)
                  ? () {
                      if (_form.currentState!.validate()) {
                        unawaited(widget.save(_saveValues()));
                      }
                    }
                  : null,
              icon: const Icon(Icons.save_outlined),
              label: Text(l10n.settingsSaveGroup),
            ),
          ],
        ],
      ),
    );
  }
}
