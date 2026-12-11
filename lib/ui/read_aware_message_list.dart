import 'package:flutter/material.dart';

import '../chat/chat_entry.dart';

class ReadAwareMessageList extends StatefulWidget {
  const ReadAwareMessageList({
    super.key,
    required this.messages,
    required this.routes,
    required this.onRead,
    required this.itemBuilder,
  });
  final List<ChatEntry> messages;
  final RouteObserver<ModalRoute<dynamic>> routes;
  final ValueChanged<List<String>> onRead;
  final Widget Function(BuildContext, ChatEntry, bool highlighted) itemBuilder;

  @override
  State<ReadAwareMessageList> createState() => _ReadAwareMessageListState();
}

class _ReadAwareMessageListState extends State<ReadAwareMessageList>
    with WidgetsBindingObserver, RouteAware {
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  final _messageKeys = <String, GlobalKey>{};
  final _highlighted = <String>{};
  ModalRoute<dynamic>? _route;
  bool _scanScheduled = false;
  bool _foreground = true;
  bool _routeActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route != route) {
      widget.routes.unsubscribe(this);
      _route = route;
      _routeActive = route?.isCurrent ?? true;
      if (route != null) widget.routes.subscribe(this, route);
    }
    _scheduleScan();
  }

  @override
  void didUpdateWidget(covariant ReadAwareMessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = widget.messages.map((entry) => entry.id).toSet();
    _messageKeys.removeWhere((id, _) => !ids.contains(id));
    _scheduleScan();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _scheduleScan();
  }

  @override
  void didChangeMetrics() => _scheduleScan();
  @override
  void didPushNext() => _routeActive = false;
  @override
  void didPopNext() {
    _routeActive = true;
    _scheduleScan();
  }

  @override
  void didPop() => _routeActive = false;

  bool get _eligible =>
      mounted && _foreground && _routeActive && (_route?.isCurrent ?? true);

  void _scheduleScan() {
    if (!mounted || _scanScheduled) return;
    _scanScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scanScheduled = false;
      if (mounted) _scan();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Set<String> _visibleUnread() {
    if (!_eligible) return {};
    final viewport = _viewport.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize || !viewport.attached) {
      return {};
    }
    final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
    if (bounds.height <= 0 || bounds.width <= 0) return {};
    final visible = <String>{};
    for (final entry in widget.messages.where(
      (entry) => entry.unread && !entry.outgoing,
    )) {
      final box = _messageKeys[entry.id]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final intersection = rect.intersect(bounds);
      final requiredHeight =
          (rect.height < bounds.height ? rect.height : bounds.height) * 0.6;
      if (intersection.width > 0 &&
          intersection.height > 0 &&
          intersection.height >= requiredHeight) {
        visible.add(entry.id);
      }
    }
    return visible;
  }

  void _scan() {
    final visible = _visibleUnread();
    if (visible.isNotEmpty) widget.onRead(visible.toList());
  }

  @override
  Widget build(BuildContext context) {
    for (final entry in widget.messages.where((entry) => entry.unread)) {
      _highlighted.add(entry.id);
    }
    while (_highlighted.length > 1000) {
      _highlighted.remove(_highlighted.first);
    }
    _scheduleScan();
    return SizedBox.expand(
      key: _viewport,
      child: NotificationListener<ScrollNotification>(
        onNotification: (_) {
          _scheduleScan();
          return false;
        },
        child: ListView.builder(
          key: const ValueKey('chat-message-list'),
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          itemCount: widget.messages.length,
          itemBuilder: (context, index) {
            final entry = widget.messages[widget.messages.length - index - 1];
            return KeyedSubtree(
              key: _messageKeys.putIfAbsent(entry.id, GlobalKey.new),
              child: widget.itemBuilder(
                context,
                entry,
                !entry.outgoing && _highlighted.contains(entry.id),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.routes.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }
}
