# Phase 58 — perf_probe-Baseline (`-- p11`) im CI

**Stand:** 2026-12-07 · **CI:** Run **47734323760** (success; `perf_probe_p11 exit=0` als Annotation)

## Ausgangslage
Seit P39/P40/P41 offen: die P11-Baseline des Budget-Probes (`perf_probe.tscn -- p11`) wurde im
CI nie gefahren — der echte P11↔Voll-Delta war ungemessen (nur der Vollausbau war ablesbar).

## Umsetzung
Neuer Schritt `perf_probe-Baseline (-- p11, als Annotation)` im `perf_probe`-Job — gleiche
Key-Grep-Metrik wie der Bestandsschritt, `::notice::perf_probe_p11`. `continue-on-error` bleibt.
Kein Gameplay-Code.

## Messergebnis (Run 47734323760, Annotation)
| Metrik | P11-Baseline | Vollausbau | Δ |
|---|---|---|---|
| Mesh-Instanzen | 534 | 560 | +26 |
| Surfaces (Draw-Call-Obergrenze) | 624 | 651 | +27 |
| Dreiecke | 265 342 | 266 634 | +1 292 (~0,5 %) |
| CollisionShapes | 275 | 374 | +99 |
| MultiMesh-Inst. | 120 | 120 | 0 |
| RAM | 149,6 MB | 152,5 MB | +2,9 MB |
| Nodes | 2 244 | 2 399 | +155 |

**Lesart:** Der gesamte P12+-Anteil koexistiert nahezu kostenneutral — die riesige
Open World spawned fast alles lazy (Chunk-Streaming), die Delta ist Objekt-/Shape-Länge
beim Laden, nicht Geometrie. Erst jetzt ist das belegt.

## Grenzen
- Headless zählt keine Draw Calls (RenderingServer = 0) — Surfaces bleiben die Obergrenze.
- `-- p11` schaltet nur Phase-12-Deko ab (Methodik seit P12); spätere Phasen tragen ihren
  delta dazu bei — gewollt, der Δ P11→heute ist die ehrliche Zahl.
