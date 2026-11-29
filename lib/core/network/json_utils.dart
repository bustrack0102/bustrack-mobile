/// Utilidades tolerantes para leer JSON de la API de BusTrack.
///
/// El backend responde con `PropertyNamingPolicy = null` (PascalCase heredado)
/// en los DTO de catálogo, mientras que los DTO de autenticación usan
/// camelCase. Estas funciones permiten aceptar ambas convenciones sin duplicar
/// lógica en cada modelo.
library;

/// Devuelve el valor de [key] ignorando mayúsculas/minúsculas.
Object? jsonValue(Map<String, dynamic> json, String key) {
  if (json.containsKey(key)) return json[key];

  final lower = key.toLowerCase();
  for (final entry in json.entries) {
    if (entry.key.toLowerCase() == lower) return entry.value;
  }
  return null;
}

/// Devuelve el primer valor presente entre varias claves alternativas.
Object? jsonValueAny(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = jsonValue(json, key);
    if (value != null) return value;
  }
  return null;
}

/// Normaliza un valor JSON a mapa, si lo es.
Map<String, dynamic>? asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return null;
}

/// Normaliza un valor JSON a lista, si lo es.
List<dynamic>? asJsonList(Object? value) => value is List ? value : null;

String? jsonString(Map<String, dynamic> json, String key) {
  final value = jsonValue(json, key);
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

String? jsonStringAny(Map<String, dynamic> json, List<String> keys) {
  final value = jsonValueAny(json, keys);
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

double? jsonDouble(Map<String, dynamic> json, String key) {
  final value = jsonValue(json, key);
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

double? jsonDoubleAny(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = jsonDouble(json, key);
    if (value != null) return value;
  }
  return null;
}

int? jsonInt(Map<String, dynamic> json, String key) {
  final value = jsonValue(json, key);
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

int? jsonIntAny(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = jsonInt(json, key);
    if (value != null) return value;
  }
  return null;
}

bool jsonBool(Map<String, dynamic> json, String key) {
  final value = jsonValue(json, key);
  return value == true || value == 'true';
}

bool jsonBoolAny(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    if (jsonBool(json, key)) return true;
  }
  return false;
}

/// Extrae el nombre de un valor que puede ser una cadena o un objeto anidado.
String? jsonNestedName(Map<String, dynamic> json, String key) {
  final value = jsonValue(json, key);
  if (value is String && value.isNotEmpty) return value;

  final nested = asJsonMap(value);
  if (nested == null) return null;
  return jsonString(nested, 'nombre');
}
