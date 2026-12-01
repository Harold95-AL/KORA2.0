# Evidencia y límites de verificación — KORA

Corte documental: 30 de noviembre de 2026. Esta carpeta registra inspección del repositorio y no sustituye un informe de prueba funcional completo.

## Configuración comprobada

| Afirmación | Fuente local | Resultado |
|---|---|---|
| Versión de Godot del ejecutable disponible | `Godot_v4.7.2-stable_win64.exe --headless --version` | `4.7.2.stable.official.ed1daf0bf` |
| Configuración del proyecto | `project.godot` | Característica `4.7`, render GL Compatibility |
| Escena principal | `project.godot` | `res://ui/MainMenu.tscn` |
| Límite de fotogramas | `project.godot` | 60 FPS configurados; rendimiento sostenido no medido |
| Resolución | `project.godot` | Viewport 640×360; ventana 1920×1080; modo de escalado `viewport` |
| Campaña | `data/sections.json`, `levels/` | Doce escenas `Level_1_1` a `Level_4_3`, además de prólogo y epílogo |
| Control y daño | `scripts/player/lab_motion.gd`, `scripts/player/player.gd` | Métodos de dash, ataque, daño y respawn presentes |
| Sesión y narrativa | `autoload/game_manager.gd`, `autoload/narrative_manager.gd` | Autoloads presentes; progreso de sesión en memoria |
| Jira | `05_GESTION_DEL_PROYECTO/jira_fuente.json` | 10 épicas, 34 historias y 6 sprints consultados sin modificar Jira |

## Verificación del documento

- El DOCX se abrió con Microsoft Word y se exportó para revisión local a un PDF de 49 páginas.
- Se inspeccionaron visualmente la portada, índices, casos de uso y matriz de trazabilidad en páginas muestreadas.
- Hay 56 figuras en PNG y SVG, 56 fuentes `.puml`, 18 fichas CU con identificadores únicos, 34 historias en el backlog y seis fichas de sprint.
- Cada fuente `.puml` tiene un único `@startuml` y `@enduml`. La sintaxis no se compiló con PlantUML porque el ejecutable no está instalado en este entorno.

## Pruebas de Godot

Se intentó ejecutar `tests/traversal_test.gd` y `tests/smoke_test.gd` en modo headless. El ejecutable respondió con código 0 sin imprimir las aserciones del test; al solicitar un archivo de log emitió `Could not create directory: 'user://C:'`. Por ello **no se afirma que las pruebas pasen** en este corte. Las rutas en la matriz son evidencia de cobertura prevista o de pruebas existentes, no resultados positivos. Las comprobaciones visuales de las 12 escenas en ejecución quedan pendientes.

## Límite de planificación

El plan académico de seis sprints es del 10 de noviembre al 10 de diciembre de 2026. `gestion.json` conserva aparte las fechas y estados observados en Jira. Algunas historias describen Phaser, Vite y TypeScript: se presentan como registro histórico de Jira, mientras que la arquitectura actual se fundamenta en Godot/GDScript.
