import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../platform/phone_location.dart';
import 'android_node_map.dart';
import 'app_theme.dart';

@immutable
class MapNode {
  const MapNode({
    required this.deviceId,
    required this.nodeId,
    required this.name,
    required this.slotIndex,
    required this.latitude,
    required this.longitude,
    this.shortName,
    this.lastSeen,
    this.isSelf = false,
  });

  final String deviceId;
  final String nodeId;
  final String name;
  final String? shortName;
  final int slotIndex;
  final double latitude;
  final double longitude;
  final DateTime? lastSeen;
  final bool isSelf;

  /// A node number is only unique within its source radio's session.
  String get id => jsonEncode([deviceId.trim().toLowerCase(), nodeId]);

  /// Meshtastic supplies a short name; MeshCore uses the first four visible
  /// characters of its full name. Grapheme clusters keep emoji and accents intact.
  String get markerLabel {
    final short = shortName?.trim() ?? '';
    final label = short.isNotEmpty ? short : name.trim();
    return (label.isEmpty ? nodeId : label).characters.take(4).toString();
  }

  bool get validCoordinates =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  bool get isValid =>
      validCoordinates &&
      deviceId.trim().isNotEmpty &&
      nodeId.isNotEmpty &&
      (slotIndex >= 0 && slotIndex < 3);

  Map<String, Object?> toPlatformMap() => {
    'id': id,
    'nodeId': nodeId,
    'name': name,
    'markerLabel': markerLabel,
    'slotIndex': slotIndex,
    'latitude': latitude,
    'longitude': longitude,
    'lastSeen': lastSeen?.toUtc().millisecondsSinceEpoch,
    'isSelf': isSelf,
  };
}

class NodeMap extends StatefulWidget {
  const NodeMap({
    super.key,
    required this.nodes,
    this.onNodeSelected,
    this.showControls = true,
    this.showLegend = true,
    this.deviceNames = const {},
    this.phoneLocation,
    this.active = true,
    this.showPhoneLocation = true,
  });

  final List<MapNode> nodes;
  final ValueChanged<MapNode>? onNodeSelected;
  final bool showControls;
  final bool showLegend;
  final Map<int, String> deviceNames;
  final PhoneLocationService? phoneLocation;
  final bool active;
  final bool showPhoneLocation;

  @override
  State<NodeMap> createState() => _NodeMapState();
}

class _NodeMapState extends State<NodeMap> with WidgetsBindingObserver {
  final _androidMap = GlobalKey<AndroidNodeMapState>();
  MethodChannel? _channel;
  String _mapType = 'standard';
  String? _lastSnapshot;
  String? _mapError;
  late Map<String, MapNode> _nodes;
  late final PhoneLocationService _phoneLocation;
  PhonePosition? _phonePosition;
  Timer? _locationTimer;
  String? _locationError;
  String? _lastPhoneSnapshot;
  bool _locationEnabled = false;
  bool _locationBusy = false;
  bool _foreground = true;
  bool _centerPhoneWhenReady = false;
  int _locationSequence = 0;

  bool get _hasPositions => _nodes.isNotEmpty || _phonePosition != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _phoneLocation =
        widget.phoneLocation ?? const MethodChannelPhoneLocationService();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _collectNodes();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _locationTimer?.cancel();
      return;
    }
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && widget.active && _locationEnabled) {
      unawaited(_refreshPhonePosition());
      _startLocationTimer();
    } else if (!_foreground) {
      _stopLocationRequest();
    }
  }

  void _startLocationTimer() {
    _locationTimer?.cancel();
    if (!_locationEnabled || !_foreground || !widget.active) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _locationTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_refreshPhonePosition());
    });
  }

  void _stopLocationRequest() {
    _locationTimer?.cancel();
    _locationTimer = null;
    _locationSequence++;
    final busy = _locationBusy;
    _locationBusy = false;
    if (busy && _phoneLocation is CancellablePhoneLocationService) {
      unawaited(_phoneLocation.cancel());
    }
  }

  Future<void> _refreshPhonePosition({bool center = false}) async {
    if (!mounted ||
        !widget.active ||
        !_foreground ||
        _locationBusy ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    final sequence = ++_locationSequence;
    setState(() {
      _locationBusy = true;
      _locationEnabled = true;
      _locationError = null;
    });
    try {
      final position = await _phoneLocation.current(approximate: false);
      if (!mounted || sequence != _locationSequence) return;
      if (!position.latitude.isFinite ||
          !position.longitude.isFinite ||
          position.latitude.abs() > 90 ||
          position.longitude.abs() > 180) {
        throw const PhoneLocationException('unavailable');
      }
      setState(() {
        _phonePosition = position;
        _locationBusy = false;
        _centerPhoneWhenReady = center;
      });
      await _updatePhonePosition();
      if (!mounted || sequence != _locationSequence) return;
      _startLocationTimer();
      if (center) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _centerPhone();
        });
      }
    } catch (error) {
      if (!mounted || sequence != _locationSequence) return;
      setState(() {
        _locationBusy = false;
        _locationEnabled = false;
        _phonePosition = null;
        _locationError = error is PhoneLocationException
            ? error.code
            : 'unavailable';
      });
      _locationTimer?.cancel();
      await _updatePhonePosition();
      _detachEmptyMap();
    }
  }

  Map<String, Object?>? get _phonePayload => _phonePosition == null
      ? null
      : {
          'latitude': _phonePosition!.latitude,
          'longitude': _phonePosition!.longitude,
          'approximate': _phonePosition!.approximate,
          'label': _phonePosition!.approximate
              ? context.l10n.mapPhoneLocationApproximate
              : context.l10n.mapPhoneLocation,
        };

  Future<void> _updatePhonePosition() async {
    if (_channel == null) return;
    final snapshot = jsonEncode(_phonePayload);
    if (_lastPhoneSnapshot == snapshot) return;
    _lastPhoneSnapshot = snapshot;
    await _invoke('setPhonePosition', _phonePayload);
  }

  void _centerPhone() {
    if (!_centerPhoneWhenReady || _phonePosition == null) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final map = _androidMap.currentState;
      if (map == null) return;
      map.centerPhone();
    } else {
      if (_channel == null) return;
      unawaited(_invoke('centerPhone'));
    }
    _centerPhoneWhenReady = false;
  }

  void _detachEmptyMap() {
    if (_hasPositions) return;
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _lastSnapshot = null;
    _lastPhoneSnapshot = null;
    _mapError = null;
  }

  void _collectNodes() {
    _nodes = {
      for (final node in widget.nodes.where((node) => node.isValid))
        node.id: node,
    };
  }

  List<Map<String, Object?>> get _payload => [
    for (final node in _nodes.values)
      {
        ...node.toPlatformMap(),
        'deviceName': ?widget.deviceNames[node.slotIndex],
      },
  ];

  @override
  void didUpdateWidget(covariant NodeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _collectNodes();
    if (!widget.active) {
      _stopLocationRequest();
    } else if (!oldWidget.active && _locationEnabled && _foreground) {
      unawaited(_refreshPhonePosition());
      _startLocationTimer();
    }
    if (!_hasPositions) {
      // The platform view is removed by build. A later non-empty update gets
      // its own channel, preventing stale marker callbacks from selecting it.
      _channel?.setMethodCallHandler(null);
      _channel = null;
      _lastSnapshot = null;
      _lastPhoneSnapshot = null;
      _mapError = null;
    } else {
      unawaited(_updateNodes());
    }
  }

  void _viewCreated(int viewId) {
    if (!mounted || !_hasPositions) return;
    _channel?.setMethodCallHandler(null);
    final channel = MethodChannel('app.meshever/node_map/$viewId');
    _channel = channel;
    _lastSnapshot = null;
    _lastPhoneSnapshot = null;
    channel.setMethodCallHandler((call) async {
      if (!mounted || !identical(channel, _channel)) return;
      if (call.method == 'nodeSelected' && call.arguments is String) {
        final node = _nodes[call.arguments];
        if (node != null) widget.onNodeSelected?.call(node);
      } else if (call.method == 'mapError') {
        setState(() {
          _mapError = 'tiles';
        });
      } else if (call.method == 'mapLoaded' && _mapError != null) {
        setState(() => _mapError = null);
      }
    });
    unawaited(_updateNodes());
    unawaited(
      _updatePhonePosition().then((_) {
        if (mounted && identical(channel, _channel)) _centerPhone();
      }),
    );
  }

  Future<void> _updateNodes() async {
    if (_channel == null) return;
    final payload = _payload;
    final snapshot = jsonEncode(payload);
    if (_lastSnapshot == snapshot) return;
    _lastSnapshot = snapshot;
    await _invoke('setNodes', payload);
  }

  Future<void> _invoke(String method, [Object? arguments]) async {
    final channel = _channel;
    if (channel == null) return;
    try {
      await channel.invokeMethod<void>(method, arguments);
    } on PlatformException {
      if (mounted && identical(channel, _channel)) {
        setState(() => _mapError = 'unavailable');
      }
    } on MissingPluginException {
      if (mounted && identical(channel, _channel)) {
        setState(() => _mapError = 'unavailable');
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopLocationRequest();
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empty = Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 48, color: MeshColors.muted),
            SizedBox(height: 16),
            Text(
              context.l10n.mapNoPositions,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 10),
            Text(
              context.l10n.mapNoPositionsDescription,
              textAlign: TextAlign.center,
              style: TextStyle(color: MeshColors.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (!android && (defaultTargetPlatform != TargetPlatform.iOS || kIsWeb)) {
      return Center(child: Text(context.l10n.mapIphoneOnly));
    }

    return Column(
      children: [
        if (widget.showControls)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: android
                      ? Text(
                          context.l10n.mapStandard,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        )
                      : SegmentedButton<String>(
                          segments: [
                            ButtonSegment(
                              value: 'standard',
                              label: Text(context.l10n.mapStandard),
                            ),
                            ButtonSegment(
                              value: 'satellite',
                              label: Text(context.l10n.mapSatellite),
                            ),
                          ],
                          selected: {_mapType},
                          showSelectedIcon: false,
                          onSelectionChanged: (value) {
                            setState(() => _mapType = value.single);
                            unawaited(_invoke('setMapType', _mapType));
                          },
                        ),
                ),
                const SizedBox(width: 10),
                if (widget.showPhoneLocation) ...[
                  IconButton.filledTonal(
                    key: const ValueKey('map-locate-phone'),
                    tooltip: context.l10n.mapLocatePhone,
                    onPressed: _locationBusy || !widget.active
                        ? null
                        : () => unawaited(_refreshPhonePosition(center: true)),
                    icon: _locationBusy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded),
                  ),
                  const SizedBox(width: 10),
                ],
                IconButton.filledTonal(
                  key: const ValueKey('map-fit-all'),
                  tooltip: context.l10n.mapFitAll,
                  onPressed: !_hasPositions
                      ? null
                      : () {
                          if (android) {
                            _androidMap.currentState?.fitAll();
                          } else {
                            unawaited(_invoke('fitAll'));
                          }
                        },
                  icon: const Icon(Icons.center_focus_strong_rounded),
                ),
              ],
            ),
          ),
        if (_locationError case final code?)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(switch (code) {
              'denied' ||
              'restricted' ||
              'permission_denied' => context.l10n.positionPhonePermissionDenied,
              'location_disabled' ||
              'services_disabled' => context.l10n.positionPhoneDisabled,
              'timeout' => context.l10n.positionPhoneTimeout,
              'unsupported' => context.l10n.positionPhoneUnsupported,
              _ => context.l10n.positionPhoneUnavailable,
            }, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        Expanded(
          child: !_hasPositions
              ? empty
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    if (android)
                      AndroidNodeMap(
                        key: _androidMap,
                        nodes: _nodes.values.toList(),
                        onNodeSelected: widget.onNodeSelected,
                        phonePosition: _phonePosition,
                      )
                    else
                      UiKitView(
                        viewType: 'app.meshever/node_map',
                        layoutDirection: TextDirection.ltr,
                        creationParams: {
                          'nodes': _payload,
                          'mapType': _mapType,
                          'phonePosition': _phonePayload,
                        },
                        creationParamsCodec: const StandardMessageCodec(),
                        gestureRecognizers: {
                          Factory<EagerGestureRecognizer>(
                            EagerGestureRecognizer.new,
                          ),
                        },
                        onPlatformViewCreated: _viewCreated,
                      ),
                    if (_mapError case final error?)
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 12,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              error == 'tiles'
                                  ? context.l10n.mapTilesError
                                  : context.l10n.mapUnavailable,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        if (widget.showLegend && _hasPositions)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 20,
              runSpacing: 6,
              children: [
                if (_phonePosition != null)
                  Text(
                    _phonePosition!.approximate
                        ? context.l10n.mapPhoneLocationApproximate
                        : context.l10n.mapPhoneLocation,
                    style: const TextStyle(color: Color(0xff4285f4)),
                  ),
                for (final index in {
                  0,
                  1,
                  ...widget.deviceNames.keys,
                  ..._nodes.values.map((node) => node.slotIndex),
                }.toList()..sort())
                  Text(
                    widget.deviceNames[index] != null
                        ? context.l10n.mapDeviceNodeCount(
                            widget.deviceNames[index]!,
                            _nodes.values
                                .where((node) => node.slotIndex == index)
                                .length,
                          )
                        : context.l10n.mapNodeCount(
                            String.fromCharCode(65 + index),
                            _nodes.values
                                .where((node) => node.slotIndex == index)
                                .length,
                          ),
                    style: TextStyle(color: MeshColors.forSlot(index)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
