# Reporte de cobertura

- **Fecha:** 2026-12-03
- **Comando:** `flutter test --coverage`
- **Resultado de pruebas:** 184/184 aprobadas
- **Archivo de cobertura:** `coverage/lcov.info`
- **Cobertura de líneas:** **60.85 %** (LF 6071, LH 3694)
- **Cobertura previa:** 45.23 %

## 1. Resumen

| Métrica | Valor |
|---|---|
| Líneas instrumentadas (LF) | 6071 |
| Líneas cubiertas (LH) | 3694 |
| Cobertura de líneas | 60.85 % |
| Pruebas aprobadas | 184 |
| Pruebas fallidas | 0 |

La cobertura de ramas no está agregada en `lcov.info` (BRF/BRH = 0), por lo que
este informe se limita a cobertura de líneas.

## 2. Archivos clave

| Archivo | LF | LH | Cobertura |
|---|---|---|---|
| `lib/core/network/api_client.dart` | 59 | 59 | 100 % |
| `lib/core/network/json_utils.dart` | 46 | 45 | 97.8 % |
| `lib/features/profile/presentation/screens/privacy_policy_screen.dart` | 138 | 135 | 97.8 % |
| `lib/features/auth/data/auth_repository_impl.dart` | 69 | 64 | 92.8 % |
| `lib/features/auth/data/auth_remote_data_source.dart` | 40 | 37 | 92.5 % |
| `lib/features/routes/data/azure_catalog_remote_data_source.dart` | 150 | 136 | 90.7 % |
| `lib/features/profile/presentation/screens/edit_profile_screen.dart` | 53 | 47 | 88.7 % |
| `lib/features/discover/presentation/screens/discover_screen.dart` | 191 | 159 | 83.2 % |
| `lib/features/routes/presentation/screens/admin_route_management_screen.dart` | 94 | 69 | 73.4 % |
| `lib/features/routes/presentation/screens/ai_trip_assistant_screen.dart` | 173 | 124 | 71.7 % |
| `lib/features/routes/presentation/screens/admin_route_editor_screen.dart` | 208 | 0 | 0 % |

## 3. Archivos con mayor cobertura

| Archivo | Cobertura |
|---|---|
| `lib/core/network/api_client.dart` | 100 % |
| `lib/core/widgets/custom_text_field.dart` | 100 % |
| `lib/core/widgets/app_card.dart` | 100 % |
| `lib/core/widgets/live_status_card.dart` | 100 % |
| `lib/core/widgets/primary_button.dart` | 100 % |
| `lib/core/map/models/app_route_polyline.dart` | 100 % |
| `lib/features/profile/data/dispositivos_remote_data_source.dart` | 100 % |
| `lib/features/routes/presentation/widgets/route_card.dart` | 100 % |
| `lib/features/demo/presentation/screens/demo_compare_screen.dart` | 100 % |

## 4. Archivos sin cobertura

| Archivo | LF | Motivo |
|---|---|---|
| `lib/features/routes/presentation/widgets/stop_detail_sheet.dart` | 58 | Requiere interacción de mapa/parada |
| `lib/features/routes/presentation/screens/admin_route_editor_screen.dart` | 208 | Editor admin con dependencias de sesión |
| `lib/features/auth/presentation/screens/reset_password_screen.dart` | 86 | Flujo depende de token real |
| `lib/features/home/presentation/screens/main_shell_screen.dart` | 56 | Shell autenticado |
| `lib/features/demo/presentation/screens/demo_route_detail_screen.dart` | 179 | Detalle demo no cubierto por widget tests |
| `lib/features/profile/presentation/screens/profile_screen.dart` | 189 | 0.5 %; depende de sesión/repositorios |
| `lib/features/profile/presentation/screens/permissions_manager_screen.dart` | 63 | 1.6 %; depende de permisos del SO |
| `lib/features/sensors/presentation/widgets/accelerometer_consent_dialog.dart` | 38 | 2.6 %; diálogo de sensores |
| `lib/features/feedback/data/calificaciones_remote_data_source.dart` | 83 | 7.2 % |

## 5. Suites añadidas en esta auditoría

- `test/core/network/api_client_error_test.dart`
- `test/features/auth/` (data sources, repositorio y errores)
- `test/features/notifications/push_notification_service_test.dart`
- `test/features/profile/` (consentimientos, dispositivos, privacidad)
- `test/features/routes/azure_catalog_remote_data_source_test.dart`
- `test/features/routes/recomendaciones_remote_data_source_test.dart`
- `test/features/ui/second_audit_screens_test.dart`
- `test/helpers/fake_http_adapter.dart`

## 6. Interpretación

- La cobertura subió **15.62 puntos porcentuales** (45.23 % → 60.85 %).
- La capa de red y autenticación, que concentra el riesgo de integración, está
  por encima del 90 %.
- Las pantallas que dependen de sesión real, permisos del SO o tokens no se
  cubren con mocks de runtime; se reservan para E2E autorizado.
- La cobertura no mide calidad por sí sola: se complementa con `flutter analyze`
  sin incidencias y con la matriz Android.

---

## 7. Re-ejecución de cierre — 2026-12-03

| Comando | Resultado |
|---|---|
| `flutter pub get` | Dependencias resueltas |
| `dart format --output=none --set-exit-if-changed lib test` | 122 archivos, **0 cambiados** |
| `flutter analyze` | **No issues found!** (13.9 s) |
| `flutter test` | **184/184 aprobadas** |
| `flutter test --coverage` | **184/184 aprobadas** |
| Cobertura | **60.85 %** (LF 6071, LH 3694) |

Evidencias:

- `evidence/flutter_test_final.txt`
- `evidence/flutter_test_coverage_final.txt`
- `coverage/lcov.info`

La cobertura coincide exactamente con la segunda auditoría (60.85 %). No se
añadieron pruebas nuevas en esta fase porque no se modificó código de
producción; se re-ejecutó la suite completa para descartar regresiones.

No se persiguió un porcentaje artificial: se mantiene la prioridad en red,
autenticación, catálogo, privacidad y pantallas críticas ya cubiertas. Los
módulos que dependen de sesión real, permisos del SO o tokens siguen reservados
para E2E autorizado.
