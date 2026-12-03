// Modelos DTO de la API REST de BusTrack para Empresas, Rutas, Paradas, Horarios y Destinos.

import '../../../../core/network/json_utils.dart';

class EmpresaModel {
  final String id;
  final String nombre;
  final String siglas;
  final String? descripcion;
  final String? municipioBase;
  final double calificacionPromedio;
  final int totalEvaluaciones;
  final String? logoUrl;

  EmpresaModel({
    required this.id,
    required this.nombre,
    required this.siglas,
    this.descripcion,
    this.municipioBase,
    required this.calificacionPromedio,
    required this.totalEvaluaciones,
    this.logoUrl,
  });

  factory EmpresaModel.fromJson(Map<String, dynamic> json) {
    return EmpresaModel(
      id: jsonString(json, 'id') ?? '',
      nombre: jsonString(json, 'nombre') ?? '',
      siglas: jsonString(json, 'siglas') ?? '',
      descripcion: jsonString(json, 'descripcion'),
      municipioBase: jsonString(json, 'municipioBase'),
      calificacionPromedio: jsonDouble(json, 'calificacionPromedio') ?? 0.0,
      totalEvaluaciones: jsonInt(json, 'totalEvaluaciones') ?? 0,
      logoUrl: jsonString(json, 'logoUrl'),
    );
  }
}

class MedioTransporteModel {
  final String id;
  final String clave;
  final String nombre;
  final String? descripcion;
  final String? iconoClave;

  MedioTransporteModel({
    required this.id,
    required this.clave,
    required this.nombre,
    this.descripcion,
    this.iconoClave,
  });

  factory MedioTransporteModel.fromJson(Map<String, dynamic> json) {
    return MedioTransporteModel(
      id: jsonString(json, 'id') ?? '',
      clave: jsonString(json, 'clave') ?? '',
      nombre: jsonString(json, 'nombre') ?? '',
      descripcion: jsonString(json, 'descripcion'),
      iconoClave: jsonString(json, 'iconoClave'),
    );
  }
}

class ParadaModel {
  final String id;
  final String? codigo;
  final String nombre;
  final String? referenciaVisual;
  final String? municipio;
  final bool esTerminal;
  final double latitud;
  final double longitud;
  final double? distanciaMetros;

  /// Orden de la parada dentro de la ruta (campo `orden`, `secuencia` o `posicion` en la API).
  final int? orden;

  /// Accesibilidad declarada por la API (campo `esAccesible` o `accesible`).
  final bool esAccesible;

  ParadaModel({
    required this.id,
    this.codigo,
    required this.nombre,
    this.referenciaVisual,
    this.municipio,
    this.esTerminal = false,
    required this.latitud,
    required this.longitud,
    this.distanciaMetros,
    this.orden,
    this.esAccesible = false,
  });

  factory ParadaModel.fromJson(Map<String, dynamic> json) {
    final distanciaKm = jsonDouble(json, 'distanciaAproximadaKm');
    return ParadaModel(
      id: jsonStringAny(json, const ['id', 'paradaId']) ?? '',
      codigo: jsonString(json, 'codigo'),
      nombre: jsonString(json, 'nombre') ?? '',
      referenciaVisual: jsonString(json, 'referenciaVisual'),
      municipio: jsonString(json, 'municipio'),
      esTerminal: jsonBool(json, 'esTerminal'),
      latitud: jsonDouble(json, 'latitud') ?? 0.0,
      longitud: jsonDouble(json, 'longitud') ?? 0.0,
      distanciaMetros: jsonDouble(json, 'distanciaMetros') ??
          (distanciaKm != null ? distanciaKm * 1000 : null),
      orden: jsonIntAny(
        json,
        const ['orden', 'ordenSecuencia', 'secuencia', 'posicion'],
      ),
      esAccesible: jsonBoolAny(json, const ['esAccesible', 'accesible']),
    );
  }
}

class RutaApiModel {
  final String id;
  final String codigo;
  final String nombre;
  final String? descripcion;
  final String? empresaNombre;
  final String? medioTransporte;
  final String? paradaOrigenNombre;
  final String? paradaDestinoNombre;
  final int totalParadas;
  final double tarifaBaseMxn;
  final double? tiempoEstimadoMin;
  final double? distanciaTotalKm;

  RutaApiModel({
    required this.id,
    required this.codigo,
    required this.nombre,
    this.descripcion,
    this.empresaNombre,
    this.medioTransporte,
    this.paradaOrigenNombre,
    this.paradaDestinoNombre,
    this.totalParadas = 0,
    this.tarifaBaseMxn = 0.0,
    this.tiempoEstimadoMin,
    this.distanciaTotalKm,
  });

  factory RutaApiModel.fromJson(Map<String, dynamic> json) {
    return RutaApiModel(
      id: jsonStringAny(json, const ['id', 'rutaId']) ?? '',
      codigo: jsonString(json, 'codigo') ?? '',
      nombre: jsonStringAny(json, const ['nombre', 'nombreRuta']) ?? '',
      descripcion: jsonString(json, 'descripcion'),
      empresaNombre:
          jsonNestedName(json, 'empresa') ?? jsonString(json, 'empresaNombre'),
      medioTransporte: jsonNestedName(json, 'medioTransporte') ??
          jsonString(json, 'medioTransporteNombre'),
      paradaOrigenNombre: jsonNestedName(json, 'paradaOrigen') ??
          jsonNestedName(json, 'paradaSubida') ??
          jsonString(json, 'paradaOrigenNombre'),
      paradaDestinoNombre: jsonNestedName(json, 'paradaDestino') ??
          jsonNestedName(json, 'paradaBajada') ??
          jsonString(json, 'paradaDestinoNombre'),
      totalParadas: jsonIntAny(
            json,
            const [
              'totalParadas',
              'totalParadasRuta',
              'cantidadParadasTramo',
            ],
          ) ??
          0,
      tarifaBaseMxn: jsonDoubleAny(
            json,
            const ['tarifaBaseMxn', 'tarifaAproximadaMxn'],
          ) ??
          0.0,
      tiempoEstimadoMin: jsonDoubleAny(
        json,
        const [
          'tiempoEstimadoMin',
          'tiempoTotalEstimadoMin',
          'duracionEstimadaMin',
        ],
      ),
      distanciaTotalKm: jsonDoubleAny(
        json,
        const ['distanciaTotalKm', 'distanciaRutaKm'],
      ),
    );
  }
}

class GeometriaRutaModel {
  final String rutaId;
  final String nombre;
  final List<double>? boundingBox;
  final List<List<double>> coordenadasLineString;

  GeometriaRutaModel({
    required this.rutaId,
    required this.nombre,
    this.boundingBox,
    required this.coordenadasLineString,
  });

  factory GeometriaRutaModel.fromJson(Map<String, dynamic> json) {
    List<List<double>> coords = [];
    final trazo = asJsonMap(jsonValue(json, 'trazoGeoJson'));
    final rawCoords = asJsonList(
      trazo == null ? null : jsonValue(trazo, 'coordinates'),
    );
    if (rawCoords != null) {
      for (final point in rawCoords) {
        final pair = asJsonList(point);
        if (pair != null && pair.length >= 2) {
          final lng = _toDouble(pair[0]);
          final lat = _toDouble(pair[1]);
          if (lng != null && lat != null) coords.add([lat, lng]);
        }
      }
    }

    List<double>? bbox;
    final rawBbox = asJsonList(jsonValue(json, 'boundingBox'));
    if (rawBbox != null) {
      bbox = rawBbox.map(_toDouble).whereType<double>().toList();
    }

    return GeometriaRutaModel(
      rutaId: jsonString(json, 'rutaId') ?? '',
      nombre: jsonString(json, 'nombre') ?? '',
      boundingBox: bbox,
      coordenadasLineString: coords,
    );
  }

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class TarifaCalculoModel {
  final String rutaId;
  final String paradaSubidaNombre;
  final String paradaBajadaNombre;
  final double montoMxn;
  final bool esCostoAproximado;
  final String leyenda;

  TarifaCalculoModel({
    required this.rutaId,
    required this.paradaSubidaNombre,
    required this.paradaBajadaNombre,
    required this.montoMxn,
    required this.esCostoAproximado,
    required this.leyenda,
  });

  factory TarifaCalculoModel.fromJson(Map<String, dynamic> json) {
    final tipoPasajero = jsonString(json, 'tipoPasajero');
    final moneda = jsonString(json, 'moneda') ?? 'MXN';
    final monto = jsonDoubleAny(
          json,
          const ['montoMxn', 'tarifaFinalMxn', 'tarifaRegularMxn'],
        ) ??
        0.0;
    final leyendaApi = jsonString(json, 'leyenda');

    return TarifaCalculoModel(
      rutaId: jsonString(json, 'rutaId') ?? '',
      paradaSubidaNombre: jsonNestedName(json, 'paradaSubida') ?? '',
      paradaBajadaNombre: jsonNestedName(json, 'paradaBajada') ?? '',
      montoMxn: monto,
      esCostoAproximado: jsonBool(json, 'esCostoAproximado') ||
          jsonValue(json, 'tarifaFinalMxn') != null,
      leyenda: leyendaApi ??
          (tipoPasajero == null
              ? 'Costo aproximado sujeto a tarifa vigente'
              : 'Costo aproximado ($tipoPasajero, $moneda)'),
    );
  }
}

class DestinoTuristicoModel {
  final String id;
  final String nombre;
  final String categoria;
  final String? descripcion;
  final String? municipio;
  final String? horarioVisita;
  final String? imagenUrl;
  final double latitud;
  final double longitud;
  final double calificacionPromedio;

  DestinoTuristicoModel({
    required this.id,
    required this.nombre,
    required this.categoria,
    this.descripcion,
    this.municipio,
    this.horarioVisita,
    this.imagenUrl,
    required this.latitud,
    required this.longitud,
    required this.calificacionPromedio,
  });

  factory DestinoTuristicoModel.fromJson(Map<String, dynamic> json) {
    return DestinoTuristicoModel(
      id: jsonString(json, 'id') ?? '',
      nombre: jsonString(json, 'nombre') ?? '',
      categoria: jsonString(json, 'categoria') ?? '',
      descripcion: jsonString(json, 'descripcion'),
      municipio: jsonString(json, 'municipio'),
      horarioVisita: jsonString(json, 'horarioVisita'),
      imagenUrl: jsonString(json, 'imagenUrl'),
      latitud: jsonDouble(json, 'latitud') ?? 0.0,
      longitud: jsonDouble(json, 'longitud') ?? 0.0,
      calificacionPromedio: jsonDouble(json, 'calificacionPromedio') ?? 0.0,
    );
  }
}
