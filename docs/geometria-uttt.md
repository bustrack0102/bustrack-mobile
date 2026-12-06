# Geometría peatonal UTTT — auditoría cartográfica

> Fecha de la consulta: 2026-12-06. Fuente: OpenStreetMap (© colaboradores de
> OpenStreetMap, ODbL). Sin servicios de pago ni claves de API.

## 1. Consulta realizada

Se descargaron los datos crudos del área del campus con la API principal de
OpenStreetMap:

```text
GET https://api.openstreetmap.org/api/0.6/map?bbox=-99.3470,20.0070,-99.3420,20.0115
User-Agent: BusTrackMobile/1.1 (audit; contact: dev@bustrack.local)
```

Resultado: **129 nodos, 36 vías, 0 relaciones**. El polígono
`way/386380501` está etiquetado como
`amenity=university`, `name=Universidad Tecnológica de Tula-Tepeji`.

También se intentó Overpass API con la consulta de vías peatonales:

```text
[out:json][timeout:60];
(way["highway"~"footway|path|pedestrian|steps|service|residential|unclassified|track|living_street"]
  (20.0070,-99.3470,20.0115,-99.3420););
out body;>;out skel qt;
```

La instancia pública devolvió errores 502/limitación de capacidad durante la
auditoría, por lo que se usó la API principal como evidencia primaria.

## 2. Hallazgo

Dentro del área consultada **no existe ninguna vía etiquetada como
`footway`, `path`, `pedestrian` o `steps`**. Las únicas vías son:

- `Carretera Tula-Tepeji` (`highway=primary`, incluye `Avenida Universidad`).
- Calles residenciales del exterior del campus (`Calle Río de la Plata`,
  `Calle Lago Chapala`, `Calle Lago Yuridia`, `Calle Lago Chad`,
  `Camino Real`).
- Vías `highway=service` sin nombre (accesos y estacionamientos).
- Un `amenity=parking` (`way/907217233`).

El campus está mapeado únicamente como área (`amenity=university`), sin
trazado de banquetas, andadores, puertas, escaleras ni obstáculos internos.

## 3. Consecuencia para BusTrack

No es posible construir una geometría peatonal verificada con la cartografía
disponible. Por decisión explícita **no se inventaron coordenadas
intermedias**. Las tres rutas UTTT conservan:

- Las ocho coordenadas oficiales publicadas como paradas independientes.
- Un trazado referencial que une las paradas en línea recta.
- La marca `isApproximate` en el mapa (trazo punteado).
- Un aviso visible en la interfaz que declara que el trazado es aproximado.

`TransportRoute.geometry` permanece vacío para estas rutas, por lo que
`hasRegisteredGeometry` es `false` y ningún componente presenta la línea como
geometría peatonal verificada.

## 4. Información que falta para completar el trazado

1. Trazado de andadores y banquetas internas (coordenadas de los ejes).
2. Ubicación exacta de accesos peatonales, rejas y puertas.
3. Obstáculos: edificios, jardineras, escaleras y zonas no transitables.
4. Sentido de circulación o restricciones dentro del campus.
5. Confirmación oficial de las distancias 338 m / 403 m / 514 m.

## 5. Cómo completarla sin inventar datos

- Levantar trazas GPS caminando cada ruta con una aplicación de grabación y
  exportar GeoJSON `LineString` (evidencia primaria).
- O solicitar al área de infraestructura de la UTTT el plano de circulaciones
  peatonales.
- Convertir el GeoJSON a `List<GeoPoint>` y asignarlo a `TransportRoute.geometry`.
- Recalcular distancia y duración a partir de la geometría, y actualizar las
  pruebas y este documento con la fuente y la fecha.

Mientras no exista esa evidencia, la app mantiene el trazado aproximado y lo
declara como tal.
