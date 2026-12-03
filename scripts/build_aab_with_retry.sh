#!/usr/bin/env bash
# Compila el AAB release con reintentos acotados ante HTTP 429 y fallos
# temporales de red. No reintenta errores de firma, compilación o configuración.
set -uo pipefail

MAX_ATTEMPTS="${MAX_ATTEMPTS:-3}"
RETRY_BASE_SECONDS="${RETRY_BASE_SECONDS:-30}"
LOG_FILE="${RUNNER_TEMP:-/tmp}/bustrack-build-aab.log"
attempt=1

while [ "$attempt" -le "$MAX_ATTEMPTS" ]; do
  echo "::group::Intento ${attempt}/${MAX_ATTEMPTS}: flutter build appbundle --release"

  flutter build appbundle --release 2>&1 | tee "$LOG_FILE"
  status=${PIPESTATUS[0]}

  echo "::endgroup::"

  if [ "$status" -eq 0 ]; then
    echo "AAB generado correctamente en el intento ${attempt}/${MAX_ATTEMPTS}."
    exit 0
  fi

  if [ "$attempt" -ge "$MAX_ATTEMPTS" ]; then
    echo "::error::La compilación AAB falló tras ${MAX_ATTEMPTS} intentos (código ${status}). Se conservan los mensajes originales en ${LOG_FILE}."
    exit "$status"
  fi

  # Solo se reintentan fallos transitorios de red o rate limiting. Cualquier
  # error de firma, Gradle DSL o código se reporta de inmediato.
  if grep -Eiq 'HTTP 429|Too Many Requests|429 Too Many|Could not (resolve|download|GET|HEAD)|Connection (reset|timed out)|Read timed out|Temporary failure in name resolution|SSL(Handshake)?Exception|502 Bad Gateway|503 Service Unavailable|504 Gateway Timeout' "$LOG_FILE"; then
    wait_seconds=$((attempt * RETRY_BASE_SECONDS))
    echo "::warning::Fallo temporal de red/dependencias detectado (intento ${attempt}/${MAX_ATTEMPTS}). Reintentando en ${wait_seconds}s."
    sleep "$wait_seconds"
    attempt=$((attempt + 1))
    continue
  fi

  echo "::error::El fallo no coincide con un error temporal de red/429; no se reintenta."
  exit "$status"
done
