import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Proveedor de tiles sin red para pruebas de widgets.
///
/// Devuelve siempre un PNG transparente, evitando solicitudes HTTP reales
/// durante `pumpAndSettle`.
class FakeTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}
