import 'package:bustrack_mobile/core/map/map_config.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';

bool _contains(GeoPoint point) {
  return point.latitude >= MapConfig.coverageSouthWest.latitude &&
      point.latitude <= MapConfig.coverageNorthEast.latitude &&
      point.longitude >= MapConfig.coverageSouthWest.longitude &&
      point.longitude <= MapConfig.coverageNorthEast.longitude;
}

void main() {
  group('MapConfig cobertura inicial', () {
    test('el centro por defecto está dentro de la cobertura', () {
      expect(_contains(MapConfig.defaultCenter), isTrue);
    });

    test('la cobertura incluye Ciudad de México e Hidalgo', () {
      // Referencias geográficas de las dos regiones de cobertura.
      const cdmx = GeoPoint(19.4326, -99.1332);
      const hidalgo = GeoPoint(20.1011, -98.7591);

      expect(_contains(cdmx), isTrue);
      expect(_contains(hidalgo), isTrue);
    });

    test('el zoom inicial permite una vista general de ambas regiones', () {
      expect(MapConfig.defaultZoom, lessThanOrEqualTo(9.0));
      expect(MapConfig.defaultZoom, greaterThanOrEqualTo(MapConfig.minZoom));
    });
  });

  group('MapConfig tiles configurables', () {
    test('por defecto usa OpenStreetMap sin clave de API', () {
      expect(MapConfig.tileUrlTemplate, contains('openstreetmap.org'));
      expect(MapConfig.tileUrlTemplate, contains('{z}/{x}/{y}'));
      expect(MapConfig.tileAttribution, contains('OpenStreetMap'));
      expect(MapConfig.tileUserAgentPackageName, 'com.bustrackapp');
    });

    test('mantiene las constantes OSM como valores por defecto', () {
      expect(MapConfig.osmTileUrlTemplate, MapConfig.tileUrlTemplate);
      expect(MapConfig.osmAttribution, MapConfig.tileAttribution);
    });
  });
}
