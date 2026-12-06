import 'dart:async';

import 'package:bustrack_mobile/core/map/map_view.dart';

import 'helpers/fake_tile_provider.dart';

/// Configuración global de pruebas.
///
/// Sustituye el proveedor de tiles de OpenStreetMap por uno sin red para que
/// los widget tests que montan [AppMapView] no dependan de internet.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppMapView.debugTileProviderBuilder = FakeTileProvider.new;
  await testMain();
}
