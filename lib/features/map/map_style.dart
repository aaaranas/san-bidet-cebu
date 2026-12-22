import '../../core/app_config.dart';

/// One set of tiles.
class TileSource {
  const TileSource(
    this.url, {
    this.maxZoom = 19,
    this.opacity = 1,
    this.isLabels = false,
  });

  TileSource.esri(
    String name, {
    int maxZoom = 19,
    double opacity = 1,
    bool isLabels = false,
  }) : this(
          'https://server.arcgisonline.com/ArcGIS/rest/services/'
          '$name/MapServer/tile/{z}/{y}/{x}',
          maxZoom: maxZoom,
          opacity: opacity,
          isLabels: isLabels,
        );

  final String url;

  /// Past this the provider has no detail for Cebu and answers with a "no
  /// data" picture, so the last good tiles are enlarged instead.
  final int maxZoom;
  final double opacity;

  /// Place names only. Hidden rather than enlarged past [maxZoom].
  final bool isLabels;
}

/// Map backgrounds. All were checked against Cebu at street level; Esri's
/// National Geographic, Ocean and Physical maps have nothing there.
enum MapStyle {
  streets('Streets', 'Clear roads and names'),
  detailed('Detailed', 'Buildings and shops'),
  satellite('Satellite', 'Photos only'),
  hybrid('Hybrid', 'Photos with names'),
  topo('Topographic', 'Quiet, fine detail'),
  terrain('Terrain', 'Hills and slopes'),
  light('Light', 'Pins stand out most'),
  dark('Dark', 'Easy on the eyes');

  const MapStyle(this.label, this.hint);

  final String label;
  final String hint;

  /// Bottom first.
  List<TileSource> get sources => switch (this) {
        streets => const [TileSource(AppConfig.streetTiles)],
        detailed => const [
            TileSource('https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
          ],
        satellite => [TileSource.esri('World_Imagery')],
        hybrid => [
            TileSource.esri('World_Imagery'),
            TileSource.esri('Reference/World_Transportation'),
            TileSource.esri(
              'Reference/World_Boundaries_and_Places',
              maxZoom: 16,
              isLabels: true,
            ),
          ],
        topo => [TileSource.esri('World_Topo_Map')],
        // Relief alone has no roads, so it shows through a fainter map.
        terrain => [
            TileSource.esri('Elevation/World_Hillshade', maxZoom: 16),
            TileSource.esri('World_Street_Map', opacity: 0.6),
          ],
        light => _canvas('Light'),
        dark => _canvas('Dark'),
      };

  static List<TileSource> _canvas(String tone) => [
        TileSource.esri('Canvas/World_${tone}_Gray_Base', maxZoom: 16),
        TileSource.esri(
          'Canvas/World_${tone}_Gray_Reference',
          maxZoom: 16,
          isLabels: true,
        ),
      ];

  /// Whether the app darkens it at night. Photos would only look wrong, and
  /// Light and Dark are a choice already.
  bool get followsTheme =>
      this == streets || this == detailed || this == topo;

  String get attribution => switch (this) {
        streets => AppConfig.streetAttribution,
        detailed => '© OpenStreetMap contributors',
        satellite || hybrid => '© Esri, Maxar, Earthstar Geographics',
        _ => '© Esri and contributors',
      };
}
