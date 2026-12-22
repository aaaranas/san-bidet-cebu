import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/models/bidet.dart';
import 'download/file_saver.dart';

/// GIS interchange formats. GeoJSON is the lossless one; QGIS and ArcGIS open
/// it directly and can save it on as a Shapefile.
enum GisFormat {
  geoJson('GeoJSON', 'geojson', 'application/geo+json',
      'Best for QGIS and ArcGIS'),
  csv('CSV with WKT', 'csv', 'text/csv', 'For spreadsheets and PostGIS'),
  kml('KML', 'kml', 'application/vnd.google-earth.kml+xml',
      'For Google Earth and My Maps');

  const GisFormat(this.label, this.extension, this.mimeType, this.hint);

  final String label;
  final String extension;
  final String mimeType;
  final String hint;
}

class GisExportService {
  const GisExportService();

  String build(List<Bidet> bidets, GisFormat format) => switch (format) {
        GisFormat.geoJson => buildGeoJson(bidets),
        GisFormat.csv => buildCsv(bidets),
        GisFormat.kml => buildKml(bidets),
      };

  /// Hands the file to the user and returns its name.
  Future<String> export(List<Bidet> bidets, GisFormat format) async {
    final day = DateTime.now().toIso8601String().split('T').first;
    final fileName = 'san_bidet_cebu_$day.${format.extension}';
    await saveFile(
      bytes: Uint8List.fromList(utf8.encode(build(bidets, format))),
      fileName: fileName,
      mimeType: format.mimeType,
    );
    return fileName;
  }

  /// RFC 7946. Coordinates are [longitude, latitude] in WGS84.
  String buildGeoJson(List<Bidet> bidets) =>
      const JsonEncoder.withIndent('  ').convert({
        'type': 'FeatureCollection',
        'name': 'san_bidet_cebu',
        'features': [
          for (final b in bidets)
            {
              'type': 'Feature',
              'id': b.id,
              'geometry': {
                'type': 'Point',
                'coordinates': [b.longitude, b.latitude],
              },
              'properties': _attributes(b),
            },
        ],
      });

  String buildCsv(List<Bidet> bidets) {
    final headers = [
      ..._attributes(_blank).keys, 'latitude', 'longitude', 'wkt', //
    ];
    return [
      headers.join(','),
      for (final b in bidets)
        [
          ..._attributes(b).values.map(_csvCell),
          '${b.latitude}',
          '${b.longitude}',
          'POINT (${b.longitude} ${b.latitude})',
        ].join(','),
    ].join('\n');
  }

  String buildKml(List<Bidet> bidets) {
    final out = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<kml xmlns="http://www.opengis.net/kml/2.2"><Document>')
      ..writeln('<name>SanBidet Cebu</name>');
    for (final b in bidets) {
      out.writeln('<Placemark><name>${_xml(b.placeName)}</name><ExtendedData>');
      _attributes(b).forEach((key, value) {
        if (value == null) return;
        out.writeln('<Data name="$key"><value>${_xml('$value')}</value></Data>');
      });
      out.writeln('</ExtendedData><Point><coordinates>'
          '${b.longitude},${b.latitude}</coordinates></Point></Placemark>');
    }
    out.writeln('</Document></kml>');
    return out.toString();
  }

  static final _blank = Bidet(
    id: '',
    placeName: '',
    floor: '',
    type: BidetType.sprayHose,
    latitude: 0,
    longitude: 0,
    createdAt: DateTime.utc(2000),
  );

  /// One attribute table for all three formats.
  Map<String, Object?> _attributes(Bidet b) => {
        'id': b.id,
        'place_name': b.placeName,
        'floor': b.floor,
        'type': b.type.id,
        'type_label': b.type.label,
        'access_type': b.accessType.id,
        'fee_note': b.feeNote,
        ...b.hours.toMap(),
        'hours_note': b.hoursNote,
        'amenities': b.amenities.map((a) => a.id).join(';'),
        'rating': b.rating,
        'rating_count': b.ratingCount,
        'cleanliness_rating': b.cleanlinessRating,
        'pressure_rating': b.pressureRating,
        'accessibility_rating': b.accessibilityRating,
        'privacy_rating': b.privacyRating,
        'confirm_count': b.confirmCount,
        'last_confirmed_at': b.lastConfirmedAt?.toUtc().toIso8601String(),
        'status': b.status.id,
        'created_at': b.createdAt.toUtc().toIso8601String(),
        'image_url': b.imageUrl,
      };

  String _csvCell(Object? value) {
    var text = value?.toString() ?? '';
    // Names come from the public. A leading = + - @ would run as a formula
    // when a moderator opens the file in a spreadsheet.
    if (value is String && text.startsWith(RegExp(r'[=+\-@\t\r]'))) {
      text = "'$text";
    }
    return text.contains(RegExp('[,"\n\r]'))
        ? '"${text.replaceAll('"', '""')}"'
        : text;
  }

  String _xml(String s) => const HtmlEscape().convert(s);
}
