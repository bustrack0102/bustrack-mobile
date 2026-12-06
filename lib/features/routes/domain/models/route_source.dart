/// Procedencia de una ruta de BusTrack.
///
/// Permite distinguir sin ambigüedad:
/// - [api]: ruta consultada a la API central (fuente real).
/// - [offlineDemo]: catálogo ilustrativo de respaldo usado solo cuando la API
///   no responde (comportamiento previo, no es la Vista DEMO).
/// - [staticDemo]: catálogo estático local de demostración (rutas UTTT). Nunca
///   se envía a la API ni a la base de datos.
///
/// La Vista DEMO de la app es un contexto de navegación independiente y no se
/// relaciona con este enum.
enum RouteSource {
  api('api'),
  offlineDemo('offline_demo'),
  staticDemo('static_demo');

  const RouteSource(this.wireValue);

  /// Valor estable para serialización o documentación.
  final String wireValue;

  bool get isDemo => this != RouteSource.api;

  bool get isStaticDemo => this == RouteSource.staticDemo;

  static RouteSource fromWireValue(String? value) {
    switch (value) {
      case 'static_demo':
        return RouteSource.staticDemo;
      case 'offline_demo':
        return RouteSource.offlineDemo;
      default:
        return RouteSource.api;
    }
  }
}
