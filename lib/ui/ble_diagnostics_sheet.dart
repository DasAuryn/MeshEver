import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../radio/ble_connection_diagnostics.dart';

Future<void> showBleDiagnostics(
  BuildContext context, {
  required BleConnectionDiagnostics diagnostics,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.88,
    child: BleDiagnosticsSheet(diagnostics: diagnostics),
  ),
);

class BleDiagnosticsSheet extends StatelessWidget {
  const BleDiagnosticsSheet({super.key, required this.diagnostics});

  final BleConnectionDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: AnimatedBuilder(
        animation: diagnostics,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.bleDiagnosticsTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('ble-diagnostics-scroll'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(context.l10n.bleDiagnosticsDescription),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.bleDiagnosticsPrivacy,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (diagnostics.currentStep case final step?) ...[
                      const SizedBox(height: 12),
                      Text(step, style: Theme.of(context).textTheme.titleSmall),
                    ],
                    const SizedBox(height: 16),
                    SelectableText(
                      diagnostics.entries.isEmpty
                          ? context.l10n.bleDiagnosticsEmpty
                          : diagnostics.report,
                      key: const ValueKey('ble-diagnostics-report'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('ble-diagnostics-copy'),
              onPressed: diagnostics.entries.isEmpty
                  ? null
                  : () async {
                      await Clipboard.setData(
                        ClipboardData(text: diagnostics.report),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(context.l10n.bleDiagnosticsCopied),
                        ),
                      );
                    },
              icon: const Icon(Icons.copy_outlined),
              label: Text(context.l10n.bleDiagnosticsCopy),
            ),
          ],
        ),
      ),
    ),
  );
}
