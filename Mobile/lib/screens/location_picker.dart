import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/vertex_models.dart';
import '../widgets/common.dart';

class LocationPicker extends StatefulWidget {
  const LocationPicker({super.key, this.initial});

  final LatLng? initial;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  static const cairo = LatLng(30.0444, 31.2357);
  static const tiles = String.fromEnvironment(
    'VERTEX_MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  late LatLng? pin = widget.initial;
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != attempt || !loading && !failed) return;
      timeout?.cancel();
      setState(() {
        loading = false;
        failed = false;
      });
    });
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = attempt;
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
                  initialCenter: pin ?? cairo,
                  initialZoom: pin == null ? 11 : 16,
                  minZoom: 4,
                  maxZoom: 19,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onTap: (_, point) {
                    if (loading || failed) return;
                    if (validCoordinates(point.latitude, point.longitude)) {
                      setState(() => pin = point);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: tiles,
                    userAgentPackageName: 'com.vertex.vertex',
                    maxNativeZoom: 19,
                    panBuffer: 0,
                    keepBuffer: 1,
                    evictErrorTileStrategy:
                        EvictErrorTileStrategy.notVisibleRespectMargin,
                    tileBuilder: (context, child, tile) {
                      if (tile.readyToDisplay && !tile.loadError) {
                        tileReady(generation);
                      }
                      return child;
                    },
                  ),
                  if (pin case final location?)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: location,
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
                      color: Colors.white,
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
              child: FilledButton(
                onPressed: pin == null || loading || failed
                    ? null
                    : () => Navigator.pop(context, pin),
                child: const Text('Use this location'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
