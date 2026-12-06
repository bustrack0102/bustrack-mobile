# Diagramas — 17-rutas-uttt-seguimiento-gps — Rutas UTTT y seguimiento GPS

> Spec: `spec.md` · Plan: `plan.md`.

## 1. Flujo funcional

```mermaid
flowchart TD
  A[Buscar rutas o usar mi ubicación] --> B{¿Origen cerca o nombre UTTT?}
  B -- Sí --> C[StaticDemoRouteRepository]
  C --> D[Tres alternativas en memoria]
  B -- No --> E[API central]
  E --> F[Rutas reales]
  D --> G[Selección en mapa y RouteCard]
  F --> G
  G --> H[Iniciar viaje]
  H --> I[Consentimiento GPS]
  I --> J[TripNavigationService]
  J --> K[Estados de parada y progreso]
  K --> L[Notificaciones locales deduplicadas]
  H --> M[Finalizar viaje]
  M --> N[Detener GPS y limpiar estado]
  F --> O{requiresRating}
  O -- Sí --> P[Calificar ruta]
  D --> Q[Sin calificación]
```

## 2. Componentes

```mermaid
flowchart LR
  UI[ExploreRoutesScreen / TripInProgressScreen] --> REPO[StaticDemoRouteRepository]
  UI --> API[AzureRouteRepository]
  REPO --> DATA[UtttCampus en memoria]
  UI --> NAV[TripNavigationService]
  NAV --> PROG[RouteProgressCalculator]
  UI --> NOTIF[LocalTripNotificationService]
  API --> REMOTE[(API central)]
  DATA -. nunca .-> REMOTE
```

## 3. Secuencia de detección y viaje

```mermaid
sequenceDiagram
  participant U as Usuario
  participant E as ExploreRoutesScreen
  participant S as StaticDemoRouteRepository
  participant T as TripInProgressScreen
  participant N as TripNavigationService
  participant L as Notificaciones locales

  U->>E: Usar mi ubicación como origen
  E->>E: requestCurrentPosition()
  E->>S: matchPointByLocation(entrada, 120 m)
  S-->>E: Entrada UTTT
  E->>S: rutas con origen Entrada UTTT
  S-->>E: 3 alternativas estáticas
  E-->>U: Tarjetas + mapa, no seleccionadas atenuadas
  U->>T: Iniciar viaje
  T->>U: Diálogo de consentimiento GPS
  T->>T: Timer 15 s en primer plano
  T->>N: update(location, accuracy)
  N-->>T: estados, progreso, desvío, avisos
  T->>L: publish(aviso)
  L-->>U: "Acercándote a…", "Próxima parada…", etc.
  U->>T: Finalizar viaje
  T->>T: cancelar timer, reset de estado y avisos
```

## 4. Máquina de estados de parada

```mermaid
stateDiagram-v2
  [*] --> Pendiente
  Pendiente --> Proxima: es la parada inmediata
  Proxima --> Acercandose: entra al radio de acercamiento
  Acercandose --> EnParada: entra al radio de llegada
  EnParada --> Completada: llega a la siguiente parada
  EnParada --> EnParada: lecturas dentro del radio
  Acercandose --> Proxima: se aleja (histéresis)
  Completada --> [*]
```

## 5. Notificaciones y servicio en primer plano

```mermaid
sequenceDiagram
  participant U as Usuario
  participant T as TripInProgressScreen
  participant G as Geolocator (FGS)
  participant N as TripNavigationService
  participant S as SystemTripNotificationService
  participant O as Bandeja del sistema

  U->>T: Activar seguimiento
  T->>U: Consentimiento GPS + notificaciones
  U-->>T: Permitir
  T->>S: requestPermission()
  T->>G: watchPosition() con servicio en primer plano
  loop Cada lectura o cambio de 10 m
    G-->>T: posición + precisión
    T->>N: update(location, accuracy)
    N-->>T: estados, progreso, avisos
    T->>S: publish(aviso)
    S->>O: notificación (canal bustrack_trip_proximity)
    T-->>U: SnackBar complementario
  end
  U->>T: Finalizar viaje
  T->>G: cancelar suscripción (detiene FGS)
  T->>S: endTrip() → cancelAll()
  S->>O: avisos cancelados
```
