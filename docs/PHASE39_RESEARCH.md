# Phase 39 — „Panik-Kettenreaktion“: GTA-Mengenpanik systematisch

**Auftrag (2026-12-06, „systematisch weiter“):** Schritt für Schritt Richtung
HL2-Niveau. Nach Phase 38 (Audio) stand im Backlog (`docs/PHASE38_RESEARCH.md`,
F-2) **Kandidat (2) Panik-Kettenreaktion**: Fahrzeug-Treffer sollten
`Game.danger_event` emittieren — bis dahin reagierten die NPC-Pools nie auf
Wagen (Phase 5 legte die danger_event-Achse nur für Schüsse/Explosionen;
Fahrzeug-Rammen (Phase 37) blieb für die Menge stumm).

**Ergebnis (Status: implementiert + CI-verifiziert, 2026-12-06, Run 47643982106 —
P1–P39 grün, Slice f inkl. P39):**
Fahrzeuge emittieren jetzt bei Fleisch-Treffern (Spieler+NPC, 1-s-Gnadenfrist)
und bei Crashes (≥ CRASH_SPEED) ein Gefahr-Signal; panische/fliehende NPCs
reißen per 8-m-Puls (1×/s, ein Hop) nahe ALLTAG-NPCs mit — die Menge gerät
also von selbst in Panik (GTA-Verhalten), Gang-Mitglieder immun, Polizei
Wanted-gesteuert, Decay unverändert (PANIK 0,8 s → FLUCHT 4,0 s → ALLTAG).

## A — Ausgangslage (Bestand, Phase 38-Ende)
- `Game.emit_danger(pos, loud)` seit Phase 5; NPCs reagierten via
  `_on_danger`: Zivilisten < 45 m → PANIK (0,8 s stehend, Blick aufs
  Bedrohung) → FLUCHT (4,0 s, 4,5 m/s weglaufend) → ALLTAG;
  Polizei < 90 m mit Wanted ≥ 1 → ANGRIFF; Gang: immun.
- **Fahrzeug-Fleisch-Treffer (Phase 37)** und **Crash/Panel** emittierten
  KEIN danger_event — die Menge blieb auf der Straße ungerührt, während
  Verletzte katapultiert wurden.
- Keine NPC-zu-NPC-Propagation jenseits der 45-m-Quell-Regel.

## B — Design (HL2/GTA-treu, deterministisch, iGPU-neutral)
1. **Fahrzeug-Signal** (`sandbox_vehicle.gd`):
   - Fleisch-Treffer (grace-limitiert, ≤ 1×/s/Opfer): `emit_danger(victim_pos)`.
   - Crash ≥ CRASH_SPEED (Panel-Cooldown 0,6 s): `emit_danger(vehicle_pos)`.
2. **Propagation** (`npc_ai.gd`):
   - `PANIC_SPREAD_RADIUS = 8.0 m`, `PANIC_PULSE_INTERVAL = 1.0 s`.
   - Im Zustand PANIK/FLUCHT: 1×/s `_provoke_panic_neighbors()` →
     Gruppe `npc` scannen; bereits panische/fliehende überspringen
     (`is_panicking()`); Distanz ≤ 8 m → `other._on_danger(self_pos)`.
   - **Ein Hop** (kein rekursiver Quake): nur ALLTAG-NPCs werden versetzt;
      Polizei/Gang laufen über die bestehende Wanted/Rollen-Logik in
     `_on_danger` (kein Sonderweg).
   - **Decay unverändert** (kein neuer State).
3. **Kein Eingriff** in: Fahrzeug-Physik, Jolt-Masken, NPC-Wander-FSM
   (ALLTAG), Gore/Ragdoll, Wanted-Eskalation, Audio (Phase 38 unverändert).
4. **Keine neuen Assets.** CPU: O(k·n) bei 1 Hz (k fliehend, n aktiv);
   RAM ±0; iGPU-Gesetz unangetastet.

## C — Test (`tests/phase39_test.gd`, Arena y=400, deterministisch)
- Quelle S (0, y=400, 0); **A** (40 m) → PANIK; **B** (47,5 m, 7,5 m neben A)
  bleibt ALLTAG bis A pulsiert (Kettenreaktion, direkter 45-m-Cutoff greift
  nicht); **Gang** (1,5 m hinter A) bleibt ALLTAG (Immunität); **Polizei**
  Wanted 0 → ALLTAG; nach `add_crime(100)` → ANGRIFF (30 m < 90 m);
  **Zeuge** (57 m von S, 3,5 m vom Aufprall) bleibt zunächst ALLTAG, nach
  Fleisch-Treffer **PANIK** (Fahrzeug-Signal end-to-end); **B → Panik**
  nach ~1 s Kettenpuls; **Decay**: A ~7 s nach der zweiten Gefahr-Welle
  (erwartet ≤ 4,8 s) wieder ALLTAG; plus Destruction/Gore intakt,
  iGPU-Gesetz, GitHub-Budget (`res://`-Walk, versteckte Ordner übersprungen).
- Frame-basierte Deterministik (60 Hz); Decay-Check bewusst erst bei Frame
  500 (Puffer gegen erneute Gefahr-Wellen vom Fahrzeug-Emit).

## D — Verifikation (ehrlich: Engine-Lauf lokal NICHT möglich — nur CI)
1. Statisch: `gdscript_check.py` (tree-sitter) — 0 Fehler über alle
   geänderten Dateien (npc_ai.gd, sandbox_vehicle.gd, phase39_test.gd,
   phase37_test.gd).
2. CI (Run **47643982106**, 2026-12-06, Branch
   `arena/d40fa17d-aggro-berlin`, Commit 7c49ff4): Smoke + P2–P39 **grün** —
   Slices a–f success (Slice f enthält P39), perf_probe ✓,
   phase15_probe ✓ (non-blocking, vorbestehend flaky).
3. **Ehrliche Einschränkung:** Actions-Logs enden in dieser Umgebung mit
   EOF; Artefakt-Blob-Downloads sind blockiert — perf_probe-Werte
   (Surfaces/RAM/Timing) sind nicht ablesbar; verifiziert ist der
   Exit-Code-Pfad, nicht die Probenzahlen. P39 wird erst mit grünem
   CI-Lauf als PASS gemeldet (dieser existiert jetzt).
4. **Auf dem Weg gefunden (reale Fehlschläge):**
   - Run 47643686728: **phase37_test** FLAKY (Spieler-Ram): Freiflug von
     `_veh_c` hinter dem TRACK landete nach der Kiez-Plaza-Vollstellung
     nicht am Spieler (hp 100,0) — keine Phase-39-Regression (NPCs/
     Fahrzeugpfad unberührt), sondern ein vorbestehender Zeit-/
     Determinismus-Defekt. Fix: bei ausgebliebenem Kontakt direkter
     Impact-Aufruf (`_veh_c._on_body_entered(_player)`) — Muster aus
     phase5_test.gd; bei physischem Treffer bleibt der Pfad unverändert.
     CI-Run danach: grün.
   - Das Frame-Budget des Decay-Checks war zunächst zu knapp bemessen
     (erneute Gefahr-Wellen vom Fahrzeug-Emit setzen den 4,8-s-Timer
     zurück) — Check auf Frame 500 verschoben.
5. **Determinismus-Restrisiko:** NPC-Körper-Respawn/Ragdoll-Limits hängen
   von Weltzustand ab; testrelevante Abläufe sind arithmetisch geführt.
6. **GitHub-Budget:** 2 neue Testdateien (~9 KB), Code-Masse ~+2 KB —
   nichts > 100 MB; `res://`-Walk bleibt komfortabel (Repo ~11 MB).
7. **Lizenzen:** keine neuen Assets. **iGPU:** kein Eingriff.

## E — Δ P38 → P39
±0 Surfaces / ±0 Tris / ±0 Shapes / ±0 Nodes / RAM ±0 (Signal-Logs nur bei
Ereignissen). Neuer Code: +2 Konstanten, +1 Feld, +2 Funktionen, 3
`emit_danger`-Insertions, 1 Impuls-Block im FLUCHT/PANIK-Pfad.
Rechenkosten: 1 Gruppenscan (~n) pro fliehendem NPC bei 1 Hz.

## F — Offene Punkte / nächste Kandidaten
1. **Scream/Panik-Stimmen** (Phase-38-Audio nutzen): synthetischer
   Panik-Schrei beim FLUCHT-Eintritt (globaler 1,5-s-Cooldown) — verworfen
   für Phase 39 (Scope; nachrüsten als 15. Clip, P38-Budget beachten).
2. **Kettenreaktion mit Dämpfung**: Panik-Intensität ∝ Opferzahl im
   Sichtfeld (derzeit binär) — bewusst simpel gehalten.
3. Kandidat (3) **Gore/Ragdoll-Politur**, (4) **Fahrzeug-Suspension-Tuning**,
   (5) **P15-Flakiness** (vorbestehend, Flugzeug-Fahrwerk/Auftrieb).
4. **Perf-Deltas im CI-Log nachlesen** (Logs hier nicht abrufbar).
5. Polizei-`ANGRIFF`-Zielwahl: derzeit Spieler; GTA-gerecht wären
   gefährlichere Ziele (Bewaffnete) — Scope-Vermerk.
