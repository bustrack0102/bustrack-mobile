import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/json_utils.dart';
import 'models/api_models.dart';

/// Fuente de datos remota para consultar catálogos reales de Azure (Empresas, Rutas, Paradas, Tarifas, Destinos).
class AzureCatalogRemoteDataSource {
  final ApiClient _apiClient;

  AzureCatalogRemoteDataSource({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Extrae una lista de un cuerpo que puede ser un arreglo directo o un
  /// objeto paginado (`items`, `paradas`, `alternativas`, en camelCase o
  /// PascalCase según el DTO del backend).
  static List<T> _parseList<T>(
    Object? data,
    List<String> keys,
    T Function(Map<String, dynamic>) parse,
  ) {
    List<dynamic> raw;
    if (data is List) {
      raw = data;
    } else {
      final map = asJsonMap(data);
      if (map == null) return const [];
      raw = const [];
      for (final key in keys) {
        final list = asJsonList(jsonValue(map, key));
        if (list != null) {
          raw = list;
          break;
        }
      }
    }

    return raw
        .whereType<Map>()
        .map((e) => parse(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Obtiene el catálogo de medios de transporte registrados (autobús, combi, etc.).
  Future<List<MedioTransporteModel>> getMediosTransporte() async {
    final response = await _apiClient.get(ApiConfig.mediosTransporte);
    return _parseList(
      response.data,
      const ['items', 'medios', 'mediosTransporte'],
      MedioTransporteModel.fromJson,
    );
  }

  /// Sonda de disponibilidad del backend en Azure.
  Future<bool> checkHealth() async {
    try {
      final response = await _apiClient.get(ApiConfig.health);
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Obtiene la lista de empresas registradas.
  Future<List<EmpresaModel>> getEmpresas({String? q, String? municipio}) async {
    final response = await _apiClient.get(
      ApiConfig.empresas,
      queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        if (municipio != null && municipio.isNotEmpty) 'municipio': municipio,
        'activo': true,
      },
    );

    if (response.data is Map && response.data['items'] is List) {
      final list = response.data['items'] as List;
      return list.map((e) => EmpresaModel.fromJson(e)).toList();
    }
    return _parseList(
      response.data,
      const ['items', 'empresas'],
      EmpresaModel.fromJson,
    );
  }

  /// Obtiene sugerencias de paradas para autocompletar origen/destino.
  Future<List<ParadaModel>> autocompletarParadas(String query) async {
    if (query.length < 2) return [];

    final response = await _apiClient.get(
      ApiConfig.paradasAutocompletar,
      queryParameters: {'q': query, 'limite': 10},
    );

    if (response.data is List) {
      final list = response.data as List;
      return list.map((e) => ParadaModel.fromJson(e)).toList();
    }
    return [];
  }

  /// Obtiene el catálogo completo de rutas con filtros opcionales.
  ///
  /// La API pagina por defecto a 20 elementos (`pagina`/`tamanoPagina`, tope
  /// 100). Aquí se recorren todas las páginas para no truncar el catálogo
  /// (439 rutas en producción) y, si se recibe [q], se filtra en cliente
  /// porque `GET /rutas` no admite búsqueda de texto.
  Future<List<RutaApiModel>> getRutas({String? empresaId, String? q}) async {
    const pageSize = 100;

    Future<(List<RutaApiModel>, int?)> fetchPage(int page) async {
      final response = await _apiClient.get(
        ApiConfig.rutas,
        queryParameters: {
          if (empresaId != null && empresaId.isNotEmpty) 'empresaId': empresaId,
          'activa': true,
          'pagina': page,
          'tamanoPagina': pageSize,
        },
      );
      final items = _parseList(
        response.data,
        const ['items', 'rutas'],
        RutaApiModel.fromJson,
      );
      final total = response.data is Map
          ? jsonInt(response.data as Map<String, dynamic>, 'totalRegistros')
          : null;
      return (items, total);
    }

    final first = await fetchPage(1);
    final all = <RutaApiModel>[...first.$1];
    final total = first.$2;

    if (first.$1.length == pageSize) {
      final totalPages = total == null ? 1 : (total / pageSize).ceil();
      if (totalPages > 1) {
        final rest = await Future.wait([
          for (var page = 2; page <= totalPages; page++) fetchPage(page),
        ]);
        for (final page in rest) {
          all.addAll(page.$1);
        }
      }
    }

    final term = q?.trim() ?? '';
    if (term.isEmpty) return all;

    final normalized = _normalize(term);
    return all
        .where((r) =>
            _normalize(r.nombre).contains(normalized) ||
            _normalize(r.codigo).contains(normalized) ||
            _normalize(r.empresaNombre ?? '').contains(normalized) ||
            _normalize(r.paradaOrigenNombre ?? '').contains(normalized) ||
            _normalize(r.paradaDestinoNombre ?? '').contains(normalized))
        .toList();
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[áàäâã]'), 'a')
      .replaceAll(RegExp('[éèëê]'), 'e')
      .replaceAll(RegExp('[íìïî]'), 'i')
      .replaceAll(RegExp('[óòöôõ]'), 'o')
      .replaceAll(RegExp('[úùüû]'), 'u')
      .replaceAll('ñ', 'n')
      .trim();

  /// Busca alternativas de rutas entre una parada de origen y una parada de destino.
  Future<List<RutaApiModel>> buscarRutas({
    required String paradaOrigenId,
    required String paradaDestinoId,
  }) async {
    final response = await _apiClient.get(
      ApiConfig.rutasBuscar,
      queryParameters: {
        'paradaOrigenId': paradaOrigenId,
        'paradaDestinoId': paradaDestinoId,
      },
    );

    // La API responde con `Alternativas` (PascalCase): usar el parser
    // tolerante para no devolver siempre una lista vacía.
    return _parseList(
      response.data,
      const ['alternativas', 'items'],
      RutaApiModel.fromJson,
    );
  }

  /// Obtiene el detalle de una ruta por identificador.
  ///
  /// Se usa como respaldo cuando la ruta seleccionada proviene de
  /// `/rutas/buscar` y no está en la página de catálogo ya descargada. No
  /// inventa datos: si la API no devuelve la ruta, retorna `null`.
  Future<RutaApiModel?> getRutaDetalle(String rutaId) async {
    final response = await _apiClient.get('${ApiConfig.rutas}/$rutaId');
    final map = asJsonMap(response.data);
    if (map == null) return null;
    final ruta = RutaApiModel.fromJson(map);
    return ruta.id.isEmpty ? null : ruta;
  }

  /// Obtiene la lista de paradas en orden secuencial para una ruta específica.
  Future<List<ParadaModel>> getParadasDeRuta(String rutaId) async {
    final response = await _apiClient.get('${ApiConfig.rutas}/$rutaId/paradas');

    // La API envuelve la secuencia en `{rutaId, rutaNombre, totalParadas,
    // paradas:[...]}`. Se admite también una lista directa por compatibilidad.
    return _parseList(
      response.data,
      const ['paradas', 'items'],
      ParadaModel.fromJson,
    );
  }

  /// Obtiene la geometría cartográfica GeoJSON de una ruta para dibujarla en el mapa.
  Future<GeometriaRutaModel?> getGeometriaRuta(String rutaId) async {
    final response =
        await _apiClient.get('${ApiConfig.rutas}/$rutaId/geometria');
    if (response.data is Map<String, dynamic>) {
      return GeometriaRutaModel.fromJson(response.data);
    }
    return null;
  }

  /// Calcula el precio aproximado en MXN entre dos paradas de una ruta.
  Future<TarifaCalculoModel?> calcularTarifa({
    required String rutaId,
    required String paradaSubidaId,
    required String paradaBajadaId,
  }) async {
    final response = await _apiClient.get(
      ApiConfig.tarifasCalcular,
      queryParameters: {
        'rutaId': rutaId,
        'paradaSubidaId': paradaSubidaId,
        'paradaBajadaId': paradaBajadaId,
      },
    );

    if (response.data is Map<String, dynamic>) {
      return TarifaCalculoModel.fromJson(response.data);
    }
    return null;
  }

  /// Obtiene la lista de destinos turísticos registrados.
  Future<List<DestinoTuristicoModel>> getDestinos({String? categoria}) async {
    final response = await _apiClient.get(
      ApiConfig.destinos,
      queryParameters: {
        if (categoria != null && categoria.isNotEmpty) 'categoria': categoria,
      },
    );

    return _parseList(
      response.data,
      const ['items', 'destinos'],
      DestinoTuristicoModel.fromJson,
    );
  }

  /// Obtiene el listado de categorías de destinos registradas en Azure.
  Future<List<String>> getDestinosCategorias() async {
    try {
      final response = await _apiClient.get(ApiConfig.destinosCategorias);
      if (response.data is List) {
        return (response.data as List)
            .map((e) {
              final map = asJsonMap(e);
              if (map != null) return jsonString(map, 'categoria') ?? '';
              return e.toString();
            })
            .where((s) => s.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  /// Obtiene los elementos del mapa cartográfico (paradas y destinos con coordenadas).
  Future<Map<String, dynamic>?> getMapaElementos({
    String? bbox,
    String? tipo,
    double? minLat,
    double? minLng,
    double? maxLat,
    double? maxLng,
    double? lat,
    double? lon,
    double? radioKm,
  }) async {
    try {
      final params = <String, dynamic>{
        if (tipo != null) 'tipo': tipo,
        if (minLat != null) 'minLat': minLat,
        if (minLng != null) 'minLng': minLng,
        if (maxLat != null) 'maxLat': maxLat,
        if (maxLng != null) 'maxLng': maxLng,
        if (lat != null) 'lat': lat,
        if (lon != null) 'lon': lon,
        if (radioKm != null) 'radioKm': radioKm,
      };
      if (bbox != null && bbox.isNotEmpty && !params.containsKey('minLat')) {
        final parts =
            bbox.split(',').map((e) => double.tryParse(e.trim())).toList();
        if (parts.length == 4 && parts.every((v) => v != null)) {
          params['minLng'] = parts[0];
          params['minLat'] = parts[1];
          params['maxLng'] = parts[2];
          params['maxLat'] = parts[3];
        } else {
          params['bbox'] = bbox;
        }
      }

      final response = await _apiClient.get(
        ApiConfig.mapaElementos,
        queryParameters: params,
      );
      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Consulta las paradas cercanas en función de las coordenadas de latitud/longitud.
  Future<List<ParadaModel>> getParadasCercanas({
    required double lat,
    required double lng,
    double radioKm = 2.0,
  }) async {
    try {
      final response = await _apiClient.get(
        ApiConfig.paradasCercanas,
        queryParameters: {
          'lat': lat,
          'lon': lng,
          'radioKm': radioKm,
        },
      );
      return _parseList(
        response.data,
        const ['items', 'paradas'],
        ParadaModel.fromJson,
      );
    } catch (_) {}
    return [];
  }

  /// Consulta la próxima salida estimada para una ruta y parada.
  Future<Map<String, dynamic>?> getProximaSalida({
    required String rutaId,
    String? paradaId,
  }) async {
    try {
      final response = await _apiClient.get(
        ApiConfig.horariosSiguiente,
        queryParameters: {
          'rutaId': rutaId,
          if (paradaId != null) 'paradaId': paradaId,
        },
      );
      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }
}
