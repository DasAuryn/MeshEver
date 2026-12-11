import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../l10n/runtime_text.dart';
import '../radio/radio_endpoint.dart';
import 'app_theme.dart';
import 'node_map.dart';

Future<void> showNodeDetails(
  BuildContext context, {
  required RadioNode node,
  required MeshProtocol protocol,
  required String deviceName,
  required int slotIndex,
  String? deviceId,
  VoidCallback? onMessage,
  Future<void> Function()? onResetPath,
}) => showDialog<void>(
  context: context,
  builder: (context) => NodeDetailsDialog(
    node: node,
    protocol: protocol,
    deviceName: deviceName,
    slotIndex: slotIndex,
    deviceId: deviceId,
    onMessage: onMessage,
    onResetPath: onResetPath,
  ),
);

/// The caller supplies the node and its source radio, never a name-based lookup.
class NodeDetailsDialog extends StatefulWidget {
  const NodeDetailsDialog({
    super.key,
    required this.node,
    required this.protocol,
    required this.deviceName,
    required this.slotIndex,
    this.deviceId,
    this.onMessage,
    this.onResetPath,
  });

  final RadioNode node;
  final MeshProtocol protocol;
  final String deviceName;
  final int slotIndex;
  final String? deviceId;
  final VoidCallback? onMessage;
  final Future<void> Function()? onResetPath;

  @override
  State<NodeDetailsDialog> createState() => _NodeDetailsDialogState();
}

class _NodeDetailsDialogState extends State<NodeDetailsDialog> {
  bool _resetting = false;
  String? _resetError;
  bool _resetVerified = false;

  RadioNode get node => widget.node;
  MeshProtocol get protocol => widget.protocol;
  String get deviceName => widget.deviceName;
  int get slotIndex => widget.slotIndex;
  String? get deviceId => widget.deviceId;
  VoidCallback? get onMessage => widget.onMessage;

  Future<void> _resetPath() async {
    if (_resetting || widget.onResetPath == null) return;
    setState(() {
      _resetting = true;
      _resetError = null;
      _resetVerified = false;
    });
    try {
      await widget.onResetPath!();
      if (mounted) setState(() => _resetVerified = true);
    } catch (error) {
      if (mounted) {
        setState(() => _resetError = localizeRuntimeError(error, context.l10n));
      }
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  MapNode? get _mapNode {
    final latitude = node.latitude;
    final longitude = node.longitude;
    if (latitude == null || longitude == null || node.id.trim().isEmpty) {
      return null;
    }
    final marker = MapNode(
      deviceId: deviceId?.trim().isNotEmpty == true
          ? deviceId!
          : 'details-$slotIndex-$deviceName',
      nodeId: node.id,
      name: node.name,
      shortName: protocol == MeshProtocol.meshtastic ? node.shortName : null,
      slotIndex: slotIndex,
      latitude: latitude,
      longitude: longitude,
      lastSeen: node.lastSeen,
      isSelf: node.isSelf,
    );
    return marker.isValid ? marker : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marker = _mapNode;
    return AlertDialog(
      key: const ValueKey('node-details'),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      title: Text(node.name),
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.homeNodeIdEyebrow,
              style: const TextStyle(color: MeshColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 5),
            if (node.id.trim().isNotEmpty)
              SelectableText(node.id)
            else
              Text(l10n.nodeDetailsUnknownId),
            const SizedBox(height: 16),
            Text(l10n.nodeDetailsProtocol(protocol.label)),
            const SizedBox(height: 8),
            Text(l10n.nodeDetailsRadio(deviceName)),
            const SizedBox(height: 8),
            Text(
              node.lastSeen == null
                  ? l10n.homeLastSeenUnknown
                  : l10n.nodeDetailsLastSeen(
                      DateFormat.yMMMd(
                        l10n.localeName,
                      ).add_jm().format(node.lastSeen!.toLocal()),
                    ),
            ),
            if (node.isSelf) ...[
              const SizedBox(height: 8),
              Text(l10n.homeYourConnectedRadio),
            ],
            const SizedBox(height: 18),
            if (marker != null) ...[
              Text(
                l10n.homePositionEyebrow,
                style: const TextStyle(color: MeshColors.muted, fontSize: 11),
              ),
              const SizedBox(height: 5),
              SelectableText(
                '${marker.latitude.toStringAsFixed(5)}, '
                '${marker.longitude.toStringAsFixed(5)}',
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 240,
                  child: NodeMap(
                    key: const ValueKey('node-details-map'),
                    nodes: [marker],
                    showControls: false,
                    showLegend: false,
                    deviceNames: {slotIndex: deviceName},
                  ),
                ),
              ),
            ] else
              Text(
                l10n.nodeDetailsPositionUnknown,
                style: const TextStyle(color: MeshColors.muted),
              ),
            if (widget.onResetPath != null) ...[
              const SizedBox(height: 16),
              Text(
                l10n.nodeDetailsResetPathDescription,
                style: const TextStyle(color: MeshColors.muted),
              ),
            ],
            if (_resetVerified) ...[
              const SizedBox(height: 12),
              Text(l10n.nodeDetailsResetPathSuccess),
            ],
            if (_resetError case final error?) ...[
              const SizedBox(height: 12),
              Text(
                l10n.nodeDetailsResetPathFailed(error),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _resetting ? null : () => Navigator.pop(context),
          child: Text(l10n.homeClose),
        ),
        if (widget.onResetPath != null)
          TextButton(
            key: const ValueKey('reset-contact-path'),
            onPressed: _resetting ? null : _resetPath,
            child: _resetting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.nodeDetailsResetPath),
          ),
        if (!node.isSelf && onMessage != null)
          FilledButton(
            onPressed: _resetting
                ? null
                : () {
                    Navigator.pop(context);
                    onMessage!();
                  },
            child: Text(l10n.homeMessageAction),
          ),
      ],
    );
  }
}
