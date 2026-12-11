import 'package:flutter/material.dart';
import '../app_controller.dart';

String radioName(RadioSlot slot) {
  final selfName = slot.endpoint.nodes
      .where((node) => node.isSelf)
      .map((node) => node.name.trim())
      .where((name) => name.isNotEmpty)
      .firstOrNull;
  if (selfName != null) return selfName;
  final live = slot.endpoint.displayName.trim();
  if (live.isNotEmpty) return live;
  final saved = slot.savedRadio?.name.trim();
  return saved?.isNotEmpty == true ? saved! : slot.endpoint.protocol.label;
}

String radioInitials(RadioSlot slot) {
  final short = slot.endpoint.nodes
      .where((node) => node.isSelf)
      .map((node) => node.shortName?.trim() ?? '')
      .where((name) => name.isNotEmpty)
      .firstOrNull;
  final name = short ?? radioName(slot);
  return name == slot.endpoint.protocol.label
      ? slot.endpoint.protocol.shortName
      : name.characters.take(2).toString().toUpperCase();
}
