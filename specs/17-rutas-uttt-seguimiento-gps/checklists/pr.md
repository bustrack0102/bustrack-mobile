# Checklist PR — BusTrack Mobile

- [x] Formato Dart (`dart format --output=none --set-exit-if-changed lib test`) sin cambios
- [x] Análisis (`flutter analyze`) sin errores
- [x] Pruebas (`flutter test`) en verde: 432/432
- [x] Compilación debug (`flutter build apk --debug`) correcta
- [x] Sin secretos nuevos, sin rastreo GPS en segundo plano sin consentimiento y sin `ACCESS_BACKGROUND_LOCATION`
- [x] Notificaciones locales en canal propio, distintas de FCM
- [x] Auditoría de geometría documentada en `docs/geometria-uttt.md`
- [x] `Memoria.md` y `specs/` sincronizados
- [x] Puerta SDD (`scripts/check_sdd.ps1`) en verde
- [x] Catálogo UTTT sin acceso a API/MongoDB
