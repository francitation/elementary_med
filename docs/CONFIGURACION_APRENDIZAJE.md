# Configuración local de aprendizaje

La política adaptativa de ELEMENTARY•Flow se guarda en el dispositivo y se
versiona en cada sesión. Los valores son hipótesis de producto para el piloto:
no son umbrales de competencia clínica ni sustituyen una revisión médica.

Desde Inicio → configuración se pueden ajustar:

- precisión mínima para considerar un concepto **dominado**;
- precisión mínima y proporción de aciertos dentro del objetivo temporal para
  considerarlo **automatizado**;
- secuencia de espaciamiento entre revisiones;
- días mínimos para observar una comprobación de **retención**.

Las sesiones nuevas guardan `policyVersion`. Las sesiones activas y los
intentos históricos conservan la política con la que fueron registrados. Al
restablecer se vuelve a los defaults del código (`2026-09-20.1`).

La política se serializa en la base local mediante la clave
`learning_policy`. Si la configuración está dañada, la app abre con defaults y
permite restablecerla; el historial no se elimina.

## Defaults actuales

| Parámetro | Default |
|---|---:|
| Ventana de precisión reciente | 20 respuestas |
| Dominio | ≥90% + variantes y 2 sesiones |
| Automatización | ≥95% + ≥80% dentro del objetivo |
| Retención | comprobación después de 7 días |
| Espaciamiento | 1 → 3 → 7 → 14 → 30 días |

Durante el piloto se registrará qué combinación resulta útil para internos y
egresados recientes. No se cambiarán automáticamente los parámetros por una
sola sesión ni se presentarán como una acreditación de desempeño clínico.
