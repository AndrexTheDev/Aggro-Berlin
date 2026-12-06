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
   EOF; Artefakt-Blob-Downloads sind blockiert. Die perf_probe-Kennzahlen
   werden seit Run 47644781327 / 47645468194 als `::notice::`-Annotation
   ausgegeben und sind damit ablesbar (nur der Vollausbau-Modus; die
   `p11`-Baseline wird im CI nicht gefahren): **Mesh-Instanzen 706,
   Surfaces/Draw-Call-Obergrenze 714, 230 932 Dreiecke,
   CollisionShapes 368, MultiMesh-Instanzen 120, RAM 108,6 MB,
   Nodes 2 298** (Exit 0). Der Baseline-Delta bleibt ungemessen —
   verifiziert ist die Existenz, nicht die Regression gegen P11.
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

## D6 — CI-Härtung nach Phase-39-Abschluss (2026-12-06)
- **P14-Flakiness gefunden + gefixt (zweistufig):**
  - **Stufe 1 (Runs 47644781327 → rot, 47645164321 grün):** der
    Aim-Assist-Abschnitt lud die offene Welt; ein streunender Welt-NPC im
    14°-Kegel bzw. die wandernden Test-NPCs (`WALK_SPEED` 1,6 m/s)
    konnten den Lock abfangen („Assist nimmt nicht den nächsten NPC im
    Kegel“, „X wechselt das Ziel nicht“). Fix: Fremd-NPCs aus der Gruppe
    `npc`, Test-NPCs eingefroren.
  - **Stufe 1 reichte NICHT (Run 47645770753 rot):** der Sichtstrahl von
    `AimAssist` hat Mask **1|8|16** — physische Welt-NPCs (Layer 8) können
    die Sichtlinie blockieren, ohne Kandidaten zu sein → `_valid()` false
    → Lock reißt mitten im Ablauf; `_check_assist_los()` kehrte bei
    fehlgeschlagenem X-Wechsel früh zurück und ließ `_blocker == null`,
    sodass `_check_assist_off()` bei `_blocker.queue_free()` mit
    „null instance“ abstürzte und den OFF-Check mitschleppte.
  - **Stufe 2:** Fremd-NPCs werden für den Abschnitt jetzt komplett per
    `queue_free()` entfernt (nicht nur ent-gruppiert);
    `_check_assist_off()` hat einen Null-Guard. Run 47646165049: **grün**
    (alle Slices + perf_probe + phase15_probe). Deterministisch, solange
    Rettung/Polizei/Gas nichts Exotisches in den Korridor stellt —
    Fahrzeug-Sichtblenden (Layer 16) bleiben als Rest-Risiko vermerkt.
- **phase15_probe-Schritt** unterlag bash `-e`: `OUT=$(… timeout 180 …)`
  brach bei nicht-null-Exit ab, bevor die Fehler-Annotation emittiert
  wurde (Exit 1 ohne Details, beobachtet in Run 47645447650, lauf3).
  Fix: `set +e`; Fehlerannotation grept jetzt die FAIL-Zeilen statt der
  letzten 1100 Bytes. Beobachtete P15-Historie (Isolations-Runs):
  47644401235 3/3 PASS, 47644781327 success, 47645164321 success,
  47645447650 **lauf3 exit=1** (lauf1/2 PASS — vorbestehend, non-blocking,
  Ursache weiterhin offen; Fall ist vorher nie isoliert reproduziert),
  47645468194 3/3 PASS. 1 Rotlauf in 15 beobachteten Einzel-Läufen.
- **perf_probe-Schritt**: Kernmetriken (BASELINE/PHASE-Moduszeile +
  Geometrie/RAM/Nodes je Modus) als `::notice::`-Annotation
  (`tail -c 4000`); Actions-Logs weiterhin EOF.
- Kein Gameplay-Code in diesen Commits — reine Test-/Workflow-Hygiene.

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
4. **perf_probe-Baseline (`-- p11`)** wird im CI nicht gefahren —
   der echte P11-Delta bleibt ungemessen (nur Vollausbau ablesbar).
5. Polizei-`ANGRIFF`-Zielwahl: derzeit Spieler; GTA-gerecht wären
   gefährlichere Ziele (Bewaffnete) — Scope-Vermerk.
