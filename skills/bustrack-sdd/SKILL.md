---
name: bustrack-sdd
description: Flujo Spec-Driven Development (SDD) obligatorio para BusTrack Mobile (spec.md, plan.md, task.md, chart.md y actualización de Memoria.md).
---

# BusTrack SDD Workflow

1. Antes de implementar cualquier cambio, crear o actualizar `specs/<NN-nombre-tarea>/` con `spec.md`, `plan.md`, `task.md` y `chart.md`.
2. Verificar la arquitectura objetivo (Flutter/Dart, feature-first, consumo exclusivo de API REST central).
3. Al finalizar, registrar decisiones, archivos afectados y riesgos en `Memoria.md` sin borrar historial.
