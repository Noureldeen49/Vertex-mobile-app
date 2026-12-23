import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/vertex_models.dart';
import '../theme/vertex_theme.dart';
import '../widgets/common.dart';

LatLng _normalizeLatLng(LatLng point) {
  final wrappedLng = ((point.longitude + 180) % 360 + 360) % 360 - 180;
  return LatLng(point.latitude, wrappedLng);
}

class LocationPicker extends StatefulWidget {
  const LocationPicker({super.key, this.initial, this.tileProvider});

  final LatLng? initial;
  @visibleForTesting
  final TileProvider? tileProvider;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  static const cairo = LatLng(30.0444, 31.2357);
  static const tiles = String.fromEnvironment(
    'VERTEX_MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  late LatLng? pin = switch (widget.initial) {
    final value? when validCoordinates(value.latitude, value.longitude) =>
      _normalizeLatLng(value),
    _ => null,
  };
  bool loading = true;
  bool failed = false;
  var attempt = 0;
  Timer? timeout;

  @override
  void initState() {
    super.initState();
    startTimeout();
  }

  void startTimeout() {
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 12), () {
      if (mounted && loading) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    });
  }

  void tileReady(int generation) {
    if (!loading && !failed) return;
    timeout?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != attempt || (!loading && !failed)) return;
      setState(() {
        loading = false;
        failed = false;
      });
    });
  }

  void _confirmSelection() {
    final selected = pin;
    if (selected == null ||
        !validCoordinates(selected.latitude, selected.longitude)) {
      return;
    }
    Navigator.pop<LatLng>(context, selected);
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = attempt;
    final currentPin = pin;
    final canConfirm =
        currentPin != null &&
        validCoordinates(currentPin.latitude, currentPin.longitude) &&
        !loading &&
        !failed;
    return Scaffold(
      appBar: AppBar(title: const Text('Select facility location')),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Pan or zoom, then tap the facility entrance to place or move the pin.',
              ),
            ),
            if (loading)
              const LinearProgressIndicator(semanticsLabel: 'Loading map'),
            if (failed)
              ListTile(
                title: const Text(
                  'Map tiles could not load. Check your connection.',
                ),
                trailing: TextButton(
                  onPressed: () {
                    setState(() {
                      attempt++;
                      loading = true;
                      failed = false;
                    });
                    startTimeout();
                  },
                  child: const Text('Retry'),
                ),
              ),
            Expanded(
              child: FlutterMap(
                key: ValueKey(attempt),
                options: MapOptions(
                  initialCenter: currentPin ?? cairo,
                  initialZoom: currentPin == null ? 11 : 16,
                  minZoom: 4,
                  maxZoom: 19,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onTap: (_, point) {
                    if (loading || failed) return;
                    final normalized = _normalizeLatLng(point);
                    if (validCoordinates(
                      normalized.latitude,
                      normalized.longitude,
                    )) {
                      setState(() => pin = normalized);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: tiles,
                    tileProvider: widget.tileProvider,
                    userAgentPackageName: 'com.vertex.vertex',
                    maxNativeZoom: 19,
                    panBuffer: 0,
                    keepBuffer: 1,
                    evictErrorTileStrategy:
                        EvictErrorTileStrategy.notVisibleRespectMargin,
                    tileBuilder: (context, child, tile) {
                      if (!tile.loadError &&
                          (tile.readyToDisplay || tile.imageInfo != null)) {
                        tileReady(generation);
                      }
                      return child;
                    },
                  ),
                  if (currentPin != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: currentPin,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_pin,
                            color: Colors.red,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Material(
                      color: context.vxSurface,
                      child: TextButton(
                        onPressed: () async {
                          final opened = await launchUrl(
                            Uri.https('www.openstreetmap.org', '/copyright'),
                            mode: LaunchMode.externalApplication,
                          );
                          if (!opened && context.mounted) {
                            message(context, 'Could not open map attribution.');
                          }
                        },
                        child: const Text('\u00a9 OpenStreetMap contributors'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (currentPin != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.vxSoftGreen,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.vxAccentBorder),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 18,
                              color: context.vxAccent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${currentPin.latitude.toStringAsFixed(6)}, ${currentPin.longitude.toStringAsFixed(6)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: context.vxHeading,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: canConfirm ? _confirmSelection : null,
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Use this location'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
