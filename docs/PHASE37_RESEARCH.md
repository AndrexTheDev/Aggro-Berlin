# Phase 37 — „Überfahren“: Fahrzeug↔Fleisch-Physik (HL2/GTA-Kern)

**Auftrag (2026-12-04, „Systematisch weiter“):** Schritt für Schritt HL2-Niveau
ausbauen. Phase 37 identifiziert und schließt dabei einen der größten
GTA-Kern-Mängel: **Fahrzeuge waren für Fußgänger mangels Schadens- und
Kollisions-Logik praktisch wirkungslos** — ein Sedan bei 38 m/s fuhr durch
NPCs, ohne Schaden, ohne Ragdoll-Wurf; Civil-Verkehr konnte den Spieler gar
nicht verletzen (Schadens-Logik vorher nur für Polizei-Rammen, flach 12 HP).

**Ergebnis:** Kinetischer Fahrzeug-Treffer mit Geschwindigkeits-skaliertem
Schaden, Katapult-Impuls, Fahrzeug-Bremsung, Taumel-Fenster am Spieler —
sowie ein **fundamentaler Bugfix**: NPCs kollidierten physisch NICHT mit Fahrzeugen
(einseitig Masken), jetzt mutuell. Regression **35/36 PASS**
(P15 flakiness vorbestehend, siehe E), P37 **PASS**, perf_probe unverändert.

## A — Diagnose
1. **NPC↔Vehicle Kontakt kam nie zustande.** Empirisch (Headless-Debug):
   VehicleBody3D (layer 16, mask 1|2|4|8|16) vs CharacterBody3D NPC
   (layer 8, mask 1|2|4) → kein Kontakt — der Wagen fuhr durch Peds
   (pos des Npc änderte sich nicht, health blieb 100, Fahrzeug bremste
   nicht). Der NPC-Mask fehlte Bit 16 (Fahrzeuge). PlayerController-Mask
   (1|4|8|16) enthielt 16 → Spieler kollidierte.
2. **Kein Fleisch-Impakt-Schaden für Civil-Verkehr.** `_on_body_entered`
   verdrahtete nur `DriveMode.POLICE` → Spieler mit flach 12 HP; NPCs
   blieben bei Berührung völlig unverletzt (Tank/Tram hatten eigene
   Crush-Zonen, normale Wagen nichts).
3. **Katapult-Kick fehlte.** `apply_damage` warf nur `dir*amount*0.04` —
   praktisch unsichtbar; `die()` fester Tod-Impuls 7 m/s.
4. **`_hit_stun` fehlte** — der Spieler blieb nach einer Überfahrung handlungsfähig.

## B — Umsetzung
| Ort | Änderung | Zweck |
|---|---|---|
| `sandbox_vehicle.gd` | Neuer `_on_body_entered`-Zweig: `FLESH_MIN_SPEED=5 m/s`; **pro Opfer 1 s Gnadenfrist** (`_flesh_hits` Dictionary, `get_instance_id()` → Zeit, max. 32 Einträge, grob entleert); Spieler: `dmg = clampf(10 + v·1.6, 18, 65)`, `Game.add_shake(0.6)`, `linear_velocity *= 0.72`; NPC: `dmg = clampf(16 + v·2.6, 25, 140)`, `can_dismember = v ≥ 16 m/s`, `apply_damage(…, "ram")`, `linear_velocity *= 0.78`; gilt für ALLE Fahrmodi (Police-Sonderfall entfernt/vereinigt) | Kinetischer Fleisch-Impakt, Niedermähen möglich, Bremseffekt |
| `npc/npc_dummy.gd` | `apply_damage`: bei `"ram"` horizontale Wurf-Geschwindigkeit `clampf(amount*0.16, 5, 13)` + `velocity.y ≥ clampf(amount*0.05, 1.5, 4)`; `die(dir, hit_pos, impulse_scale=1.0)` mit `clampf(…, 0.25, 3.0)`, Überfahren tötet mit 1.6× Tod-Impuls | Ragdoll-Katapultbogen |
| `npc/npc_dummy.gd` | **Mask-Fix:** `collision_mask = 1|2|4|16` (vorher ohne Bit 16) in `_ready` und `respawn` | NPCs kollidieren physisch mit Fahrzeugen |
| `player/player_controller.gd` | Neuer `_hit_stun` (1.1 s); Bewegungs-Input wird währenddessen auf `Vector2.ZERO` gesetzt (Taumel; Schwerkraft/Schadens-Flow normal); bei `"ram"`: Kick `h*clampf(amount*0.30, 4, 16)`, `velocity.y ≥ 2.2`, Stun aktiv | Spieler fliegt, ist kurz außer Kontrolle (GTA) |
| `tests/phase37_test.gd` (+ `.tscn`) | Headless-Test: synthetische **Arena bei y=400** (StaticBody-Boden, frei von Welt-Props — der Kiez-Plaza lenkte Testwagen aus), 2 letal/ Katapult-Paare (38/19 m/s), Spieler-Ram (30 m/s), Parkrempler (2.2 m/s), Systeme/Budget/iGPU | Deterministische Verifikation |

## C — HL2/GTA-Design-Entscheidung
Source/GTA behandeln Fahrzeuge als **kinetische Waffe**: Die Collision-Kraft
einbeziehen (VDC, „Prop physics“: Impuls-/Impakt-Schaden; ragdolls fliegen).
Wir skalieren Schaden linear statt Havok-Mass-Impulse — einfacher, getestet,
iGPU-kostenneutral. Godot-Eigenschaft beobachtet (dokumentiert, nicht als
Engine-Garantie verallgemeinert): Der CharacterBody3D ist für den Solver
quasi unbeweglich — ein Fahrzeug stoppt am Ped komplett (Speed-Kollaps
37→1 m/s). Statt dagegen anzukämpfen (unnötig schwer, Rad-Raycasts kollidieren
ohnehin), wird der Tod als Ragdoll/Impuls darüber gelegt — der Launch ist
weggeworfen-da-hin-fliegt, wie in HL2/GTA.

## D — Verifikation
- **`phase37_test` — PASS:** NPC A (38 m/s): 113,9 Schaden → tot, Fahrzeug
  stoppte (3,6 m/s nach Aufprall). NPC B (19 m/s): gesund in ~36 HP,
  Katapult-Pfad. Spieler: hp 100→62,9 bei 30 m/s, **Hit-Stun aktiv**;
  Parkrempler (2.2 m/s): **kein Schaden**. Systeme intakt (21 Strukturen),
  iGPU-Gesetz, GitHub-Budget (10,12 MiB < 1 GB).
- **Voll-Regression:** 35/36 PASS (phase15 „L schaltet das Fahrwerk nicht /
  Flugzeug hebt nicht ab“ — **flaky, vorbestehend**, P15 läuft in 2 von 3
  isolierten Wiederholungsläufen grün; kein Bezug zu NPCs/Fahrzeugen —
  Flugzeug/Fahrwerk/Auftrieb unverändert).
- **perf_probe PHASE 37 (EXIT 0):** Surfaces 714 · Tris 231.004 · Shapes 368
  · RAM 103,5 MB · Nodes 2.287 — **Δ = 0 Geometrie, 0 Draw Calls, 0 Lichter**.
  (Δ nur 0,1 MB RAM durch Phase-37-Code.)
- Welt-Smoke unverändert EXIT 0.

## E — Bekannte Grenzen / vorbestehende Issues
- **P15 flaky** (Flugzeug-Test, Timing/Input-Simulation): unverändert; nicht
  als Regression von P37 einzustufen (P15 selbst ruft `apply_damage` mit
  anderen Typen; kein NPC/Fahrzeug-Code beteiligt).
- **Charakter-Fahrzeug-Abpraller-Verhalten** (Fahrzeug stoppt am Ped statt
  Gas durchzupflügen): Godot-CharacterBody3D-Kinematic-Semantik; bewusst
  nicht Gegengesteuert (iGPU + Solver-Risiko). Der Katapult-Impuls simuliert
  den Wurf stattdessen optisch korrekt.
- **Police-Ram-Schaden** ist jetzt konsistent skalierend (vorher flach 12) —
  Spielbalance minimal anders (härtere Ramme bei Tempo), GTA-konform.
- NPC↔NPC-Kollision bleibt aus (Crowd-Performance), NPC↔Welt unverändert.

## Quellen
- Valve Developer Community — „Prop physics“ (developer.valvesoftware.com/wiki/Prop_physics) — Impuls-/Impakt-Schaden-Konzept, tötende Fahrzeuge.
- Godot-Engine 4.x — VehicleBody3D/VehicleWheel3D (Raycast-Räder), CollisionLayer/Mask-Semantik (empirisch verifiziert in P37-Debug), Jolt 60 Hz.
- GTA-Recherche (bestehend): docs/GITHUB_RESEARCH.md — Fahrzeug-Impakt als Kern-GTA-Mechanik.
- PHASE22_RESEARCH.md — Godot-4-Reibungs-Falle (kein combine_mode), Vehicle-Masken-Design.
- PHASE36_RESEARCH.md — HL2-Grafik/Physik-Abschluss (Basis dieser Phase).
- .cache/dbg37*/ dbg-Skripte (lokal, nicht committet) — Kontaktauflösungs-Debug.
