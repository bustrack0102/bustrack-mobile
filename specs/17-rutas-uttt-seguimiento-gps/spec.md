# 17-rutas-uttt-seguimiento-gps — Rutas peatonales estáticas UTTT y seguimiento GPS

> Repositorio: BusTrack Mobile · Estado: Implementado y validado · Fecha: 2026-12-06.

## 1. Objetivo

Incorporar tres rutas peatonales de demostración del campus UTTT que solo existen en
memoria y un seguimiento GPS general para cualquier ruta seleccionada, con estados de
parada, progreso, detección de desvío y notificaciones locales sin duplicados, sin
alterar la API central ni la base de datos.

## 2. Contexto

La app ya ofrece rutas reales desde la API, la Vista DEMO independiente
(`features/demo/`) y una pantalla de viaje en curso con ubicación opcional. Faltaba un
catálogo local de tres alternativas peatonales UTTT, una máquina de estados de paradas
con avisos, notificaciones reales del sistema y seguimiento continuo. Este cambio agrega
esa capa sin tocar contratos públicos, Azure, workflows ni el flujo de calificación de
rutas reales.

## 3. Alcance

**Incluye:**

- Catálogo estático UTTT en memoria (`UTTT-PEATONAL-001/002/003`).
- Procedencia explícita de ruta (`api`, `offline_demo`, `static_demo`).
- Selección visual de alternativas y atenuación de las no seleccionadas.
- Detección de origen por GPS/nombre y selección de alternativas UTTT.
- Seguimiento GPS general en `TripInProgressScreen`.
- Estados: Pendiente, Próxima parada, Acercándose, En parada, Completada.
- Notificaciones locales deduplicadas del sistema operativo.
- Seguimiento continuo con servicio en primer plano en Android.
- Botón "Finalizar viaje" que detiene todos los servicios.
- Calificación solo para rutas reales (`requiresRating`).

**No incluye:**

- Persistencia o sincronización de rutas UTTT con la API/MongoDB.
- Notificaciones en iOS (no existe proyecto `ios/` en el repositorio).
- Geometría peatonal verificada; la auditoría cartográfica no encontró
  andadores en OpenStreetMap y no se inventaron coordenadas intermedias.
- Rastreo en segundo plano en iOS ni recuperación tras la muerte del proceso.

## 4. Requisitos funcionales

1. Las rutas UTTT se sirven solo desde `UtttCampus`/`StaticDemoRouteRepository`.
2. `source = static_demo`, `isDemo = true`, `requiresRating = false`.
3. Al detectar la Entrada UTTT por GPS o por texto se muestran las tres alternativas.
4. Nombre, distancia, tiempo, paradas y trazado visibles; no seleccionadas atenuadas.
5. El seguimiento funciona con cualquier ruta y usa GPS real, sin simulación.
6. Los estados de parada y los avisos no se duplican en el mismo viaje.
7. "Finalizar viaje" detiene GPS, cancela avisos y limpia el estado.
8. Las rutas UTTT no muestran ni envían calificación; las reales conservan su flujo.
9. La Vista DEMO existente no se modifica ni comparte identificadores con `static_demo`.
10. Los avisos de proximidad aparecen en la bandeja del sistema mediante
    `flutter_local_notifications`, en un canal distinto de FCM.
11. El seguimiento continúa al cambiar de aplicación o apagar la pantalla en
    Android mediante un servicio en primer plano.
12. Al iniciar y finalizar el viaje se cancelan los avisos de viajes previos.

## 5. Requisitos no funcionales

1. Sin dependencias nuevas no justificadas; la única añadida es
   `flutter_local_notifications`, solicitada explícitamente.
2. Sin cambios en contratos, Azure, workflows ni secretos.
3. Pruebas unitarias y de widget para catálogo, estados, avisos, permisos,
   cancelación y detección de origen.
4. Código consistente con la arquitectura feature-first existente.

## 6. Reglas de negocio

- Flutter/Dart es la tecnología objetivo.
- La app solo consume la API central; las rutas UTTT nunca salen del dispositivo.
- La ubicación requiere consentimiento explícito antes del seguimiento.
- Una ruta no cambia automáticamente por un desvío detectado.

## 7. Criterios de aceptación

- [x] Existen exactamente tres rutas UTTT estáticas con coordenadas publicadas.
- [x] Ninguna capa envía, inserta o actualiza datos UTTT en la API/MongoDB.
- [x] `RouteCard` muestra distancia, tiempo, paradas y procedencia.
- [x] La selección atenúa las alternativas no elegidas.
- [x] El GPS identifica la Entrada UTTT y ofrece las tres rutas.
- [x] La máquina de estados cubre Pendiente → Próxima → Acercándose → En parada →
  Completada y no repite avisos.
- [x] Se detecta desvío sostenido sin modificar la ruta.
- [x] "Finalizar viaje" cancela seguimiento y notificaciones.
- [x] Rutas UTTT sin calificación; rutas reales con `Calificar ruta`.
- [x] Las 3 alternativas se listan, se recorren y se seleccionan individualmente.
- [x] Notificaciones de proximidad en la bandeja del sistema (canal propio,
  permisos y deduplicación).
- [x] Seguimiento continuo con servicio en primer plano en Android.
- [x] Cancelación de notificaciones al iniciar y finalizar el viaje.
- [x] Auditoría cartográfica documentada: sin geometría peatonal verificada.
- [x] `flutter analyze` sin incidencias y `flutter test` en verde.
- [x] `flutter build apk --debug` correcto.

## 8. Limitaciones declaradas

- Las distancias de referencia 338 m / 403 m / 514 m no fueron verificadas en campo.
  La app calcula la suma en línea recta entre paradas y la muestra como estimación.
- El trazado es aproximado (línea recta entre paradas). La auditoría del
  2026-12-06 no encontró vías `footway`/`path`/`pedestrian`/`steps` en
  OpenStreetMap dentro del campus; no se inventaron puntos intermedios. Ver
  `docs/geometria-uttt.md`.
- Las notificaciones del sistema y el seguimiento en segundo plano se validaron
  por compilación, manifiesto fusionado y pruebas con canal falso. No había
  dispositivo Android ni emulador conectado, así que no se pudo verificar la
  bandeja real ni la ejecución en segundo plano en hardware.
- iOS no está implementado: el repositorio no contiene proyecto `ios/`.
- Tras la muerte del proceso, el viaje no se reanuda automáticamente.
- El seguimiento se detiene al finalizar el viaje.

## 9. Dependencias

- `constitution.md`
- `specs/07-consulta-de-rutas/spec.md`
- `specs/11-mapa-de-consulta/spec.md`
- `docs/contratos-integracion.md`
- `docs/geometria-uttt.md`
- `docs/seguimiento-gps-notificaciones.md`

## 10. Trazabilidad

- Plan: `plan.md` · Tareas: `task.md` · Diagramas: `chart.md`.
- Estado real: `../../Memoria.md`.
- Contratos: `../../docs/contratos-integracion.md`.

## Aprobación

- [x] Revisión de arquitectura móvil (Flutter/Kotlin) realizada — fecha: 2026-12-06
- [x] CHECKLIST_PR.md validado
- [x] Sin conflicto con `constitution.md`
