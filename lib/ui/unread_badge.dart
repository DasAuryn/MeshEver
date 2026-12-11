import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'app_theme.dart';

class UnreadBadge extends StatelessWidget {
  const UnreadBadge({
    super.key,
    required this.count,
    required this.child,
    this.badgeKey,
  });
  final int count;
  final Widget child;
  final Key? badgeKey;

  @override
  Widget build(BuildContext context) => count <= 0
      ? child
      : Tooltip(
          message: context.l10n.chatUnreadCount(count),
          child: Badge(
            key: badgeKey,
            label: Semantics(
              label: context.l10n.chatUnreadCount(count),
              excludeSemantics: true,
              child: Text(count > 99 ? '99+' : '$count'),
            ),
            backgroundColor: MeshColors.accent,
            textColor: MeshColors.background,
            child: child,
          ),
        );
}
