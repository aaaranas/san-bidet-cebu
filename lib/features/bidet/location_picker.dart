import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_scope.dart';
import '../../core/ui.dart';
import '../../domain/geo.dart';
import '../../widgets/common.dart';
import '../map/base_map.dart';
import '../map/map_style.dart';

/// Full-screen "move the map under the pin" picker.
///
/// GPS is poor inside malls and people add places after leaving them, so
/// "use my current location" cannot be the only way to say where something is.
Future<LatLng?> pickLocation(BuildContext context, {LatLng? initial}) =>
    Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _LocationPicker(initial: initial),
      ),
    );

class _LocationPicker extends StatefulWidget {
  const _LocationPicker({this.initial});

  final LatLng? initial;

  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  final _map = MapController();
  late LatLng _center =
      widget.initial ?? context.location.point ?? Geo.cebuCity;
  MapStyle _style = MapStyle.streets;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _useMine() async {
    final location = context.location;
    final here = await location.locate();
    if (!mounted) return;
    here == null
        ? toast(context, location.error?.message ?? 'Could not find you.')
        : _map.move(here, 18);
  }

  @override
  Widget build(BuildContext context) {
    final valid = Geo.inCebu(_center);
    return Scaffold(
      appBar: AppBar(title: const Text('Place the pin')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                BaseMap(
                  controller: _map,
                  style: _style,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: widget.initial == null ? 15 : 17.5,
                    minZoom: 8,
                    maxZoom: 19,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      keyboardOptions: KeyboardOptions(autofocus: true),
                    ),
                    onPositionChanged: (camera, _) =>
                        setState(() => _center = camera.center),
                  ),
                ),
                // Lifted by its own height so the tip sits on the centre.
                IgnorePointer(
                  child: Transform.translate(
                    offset: Offset(0, -PinShape.heightFor(52) / 2),
                    child: PinShape(
                      size: 52,
                      icon: Icons.water_drop,
                      color: context.colors.primary,
                      foreground: context.colors.onPrimary,
                    ),
                  ),
                ),
                Positioned(
                  top: Insets.md,
                  right: Insets.md,
                  child: Material(
                    elevation: 3,
                    color: context.colors.surface,
                    borderRadius: BorderRadius.circular(Radii.md),
                    child: TextButton.icon(
                      icon: Icon(_style == MapStyle.streets
                          ? Icons.satellite_alt_outlined
                          : Icons.map_outlined),
                      label: Text(_style == MapStyle.streets
                          ? 'Satellite'
                          : 'Streets'),
                      onPressed: () => setState(() => _style =
                          _style == MapStyle.streets
                              ? MapStyle.hybrid
                              : MapStyle.streets),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Insets.lg),
              child: ContentColumn(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      valid
                          ? 'Move the map until the pin is on the entrance. '
                              'Arrow keys work too.'
                          : 'That is outside Cebu. Move the pin back to '
                              'continue.',
                      style: context.texts.bodyMedium?.copyWith(
                        color: valid ? null : context.colors.error,
                      ),
                    ),
                    const SizedBox(height: Insets.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _useMine,
                            icon: const Icon(Icons.my_location),
                            label: const Text('My location'),
                          ),
                        ),
                        const SizedBox(width: Insets.sm),
                        Expanded(
                          child: FilledButton(
                            onPressed: valid
                                ? () => Navigator.pop(context, _center)
                                : null,
                            child: const Text('Use this spot'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
