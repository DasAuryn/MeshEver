import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../platform/phone_location.dart';
import 'app_theme.dart';
import 'node_map.dart';

class AndroidNodeMap extends StatefulWidget {
  const AndroidNodeMap({
    super.key,
    required this.nodes,
    this.onNodeSelected,
    this.tileProvider,
    this.phonePosition,
  });

  final List<MapNode> nodes;
  final ValueChanged<MapNode>? onNodeSelected;
  final TileProvider? tileProvider;
  final PhonePosition? phonePosition;

  @override
  State<AndroidNodeMap> createState() => AndroidNodeMapState();
}

class AndroidNodeMapState extends State<AndroidNodeMap> {
  final _controller = MapController();
  late final TileProvider _tileProvider;
  DateTime? _tileErrorAt;
  bool _tilesError = false;

  @override
  void initState() {
    super.initState();
    _tileProvider =
        widget.tileProvider ??
        NetworkTileProvider(
          cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
            maxCacheSize: 128 * 1024 * 1024,
          ),
        );
  }

  List<LatLng> get _coordinates => [
    for (final node in widget.nodes)
      LatLng(node.latitude.clamp(-85.05112878, 85.05112878), node.longitude),
    if (widget.phonePosition case final position?)
      LatLng(
        position.latitude.clamp(-85.05112878, 85.05112878),
        position.longitude,
      ),
  ];

  CameraFit get _cameraFit => CameraFit.coordinates(
    coordinates: _coordinates,
    padding: const EdgeInsets.all(58),
    minZoom: 1,
    maxZoom: 14,
  );

  void fitAll() {
    if (_coordinates.isNotEmpty) _controller.fitCamera(_cameraFit);
  }

  void centerPhone() {
    final position = widget.phonePosition;
    if (position == null) return;
    _controller.move(
      LatLng(
        position.latitude.clamp(-85.05112878, 85.05112878),
        position.longitude,
      ),
      position.approximate ? 12 : 16,
    );
  }

  void _onTileError(TileImage tile, Object error, StackTrace? stack) {
    _tileErrorAt = DateTime.now();
    if (mounted && !_tilesError) setState(() => _tilesError = true);
  }

  Widget _tileBuilder(BuildContext context, Widget child, TileImage tile) =>
      ListenableBuilder(
        listenable: tile,
        child: child,
        builder: (context, child) {
          final loaded = tile.loadFinishedAt;
          if (_tilesError &&
              !tile.loadError &&
              loaded != null &&
              _tileErrorAt != null &&
              loaded.isAfter(_tileErrorAt!)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _tilesError && loaded.isAfter(_tileErrorAt!)) {
                setState(() => _tilesError = false);
              }
            });
          }
          return child!;
        },
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      FlutterMap(
        mapController: _controller,
        options: MapOptions(
          initialCenter: _coordinates.firstOrNull ?? const LatLng(0, 0),
          initialCameraFit: _coordinates.isEmpty ? null : _cameraFit,
          initialZoom: _coordinates.isEmpty ? 2 : 14,
          minZoom: 1,
          maxZoom: 19,
          backgroundColor: MeshColors.panel,
        ),
        children: [
          TileLayer(
            urlTemplate: const String.fromEnvironment(
              'MESHEVER_MAP_TILES_URL',
              defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            ),
            userAgentPackageName: 'com.smartpsa.meshever',
            tileProvider: _tileProvider,
            panBuffer: 0,
            maxNativeZoom: 19,
            errorTileCallback: _onTileError,
            tileBuilder: _tileBuilder,
            evictErrorTileStrategy:
                EvictErrorTileStrategy.notVisibleRespectMargin,
          ),
          MarkerLayer(
            markers: [
              for (final node in widget.nodes)
                Marker(
                  key: ValueKey('map-node-${node.id}'),
                  point: LatLng(
                    node.latitude.clamp(-85.05112878, 85.05112878),
                    node.longitude,
                  ),
                  width: 56,
                  height: 48,
                  child: Tooltip(
                    message: node.name,
                    child: Semantics(
                      label: node.name,
                      button: widget.onNodeSelected != null,
                      child: Material(
                        color: MeshColors.forSlot(node.slotIndex),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: node.isSelf
                                ? Colors.white
                                : MeshColors.background,
                            width: node.isSelf ? 3 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: widget.onNodeSelected == null
                              ? null
                              : () => widget.onNodeSelected!(node),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  node.markerLabel,
                                  style: const TextStyle(
                                    color: MeshColors.background,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.phonePosition case final position?)
                Marker(
                  key: const ValueKey('map-phone-location'),
                  point: LatLng(
                    position.latitude.clamp(-85.05112878, 85.05112878),
                    position.longitude,
                  ),
                  width: 30,
                  height: 30,
                  child: IgnorePointer(
                    child: Tooltip(
                      message: position.approximate
                          ? context.l10n.mapPhoneLocationApproximate
                          : context.l10n.mapPhoneLocation,
                      child: Semantics(
                        label: position.approximate
                            ? context.l10n.mapPhoneLocationApproximate
                            : context.l10n.mapPhoneLocation,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(
                              0xff4285f4,
                            ).withValues(alpha: 0.25),
                          ),
                          child: Center(
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xff4285f4),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomRight,
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                child: InkWell(
                  onTap: () => unawaited(
                    launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                      mode: LaunchMode.externalApplication,
                    ).catchError((Object _) => false),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 11),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      if (_tilesError)
        Positioned(
          left: 12,
          right: 12,
          top: 12,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                context.l10n.mapTilesError,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
    ],
  );
}
