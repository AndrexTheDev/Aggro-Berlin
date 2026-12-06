# Phase 41 — Panik-Intensität ∝ Opferzahl (GTA-Eskalation, kein Binärhof)

## Kontext
Kandidat (1) aus `docs/PHASE40_RESEARCH.md` §Offene Punkte. Phase 39 machte
Panik sichtbar, Phase 40 hörbar — beide behandelten Panik binär (eine
bedrohliche Situation = gleiche Reaktion). Jetzt: je mehr Tote ein NPC sieht,
desto brutaler rennt er.

## Design
- **Intensität 1–3**, berechnet am PANIK-Eintritt in `_on_danger()`
  (`scripts/npc/npc_ai.gd`):
  - `_witnessed_victims()` zählt **Leichen** (NpcAI in Gruppe `npc`,
    `is_dead() == true`) innerhalb `WITNESS_RADIUS` (25 m) um den NPC.
    Grob-Proxy für „was habe ich gerade gesehen“ — **kein Sichtkegel-Test**
    (dokumentiert; durch Wände gezählt wird also auch).
  - 0–1 Opfer → **Intensität 1** · 2–3 Opfer → **Intensität 2** · ≥ 4 Opfer →
    **Intensität 3**.
  - Gang bleibt immun (Early-Return vor der Berechnung); Polizei ohne Wanted
    unberührt; Wanted ≥ 1 → ANGRIFF wie bisher.
- **Wirkung** (nur Zivilisten-Pfad):
  - FLUCHT-Geschwindigkeit: `PANIC_FLEE_SPEED + (I−1)·PANIC_FLEE_SPEED_STEP`
    = **4,5 / 5,25 / 6,0 m/s** (`update_locomotion` analog).
  - FLUCHT-Dauer: `PANIC_FLUCHT_TIME + (I−1)·PANIC_FLUCHT_TIME_STEP`
    = **4 / 5 / 6 s**.
  - PANIK-Dwell (0,8 s) unverändert; FLUCHT-Decay (> 40 m von der Gefahr →
    ALLTAG) unverändert.
- **Reset** auf Intensität 1 beim ALLTAG-Wiedereintritt.
- **Accessor** `get_panic_intensity()` (nur Tests/Diagnose).
- Gang/Polizei/ANGRIFF/ALLTAG unverändert; keine Physik (nur velocity-Skalierung).

## Entdecktes Engine-/Gameplay-Verhalten (unverändert, jetzt dokumentiert)
**FLUCHT-Decay:** `_tick_flucht` schaltet sofort auf ALLTAG, sobald
`distance_to(_threat_pos) > 40.0` — Zivilisten, die **≥ 40 m von der
Gefahrenquelle** PANIK erleben, sind nach dem 0,8-s-Dwell beim ersten
FLUCHT-Tick bereits „in Sicherheit“ und laufen praktisch nicht. Phase-39/40-Tests
nutzten genau solche Distanzen (+ Simulation läuft zeitweise schlechter als
60-fps-Wall-Clock) — FLUCHT war dort schlicht nie beobachtbar. Der P41-Test
postiert daher alle Zeugen **< 40 m** von der Quelle.

## Test (tests/phase41_test.gd, Slice f)
- **(A)** Opferlose Gefahr → Intensität 1 (Solo-Panik, unverändert).
- **(B)** 2 Leichen in 25 m → Intensität 2.
- **(C)** 4 Leichen in 25 m → Intensität 3.
- **(D)** FLUCHT-Geschwindigkeit exakt 4,5 / 5,25 / 6,0 m/s (± 0,05).
- **(E)** Gang (auf civ_b, 4 Opfer in Sicht) → ALLTAG, kein PANIK-Pfad.
- **(F)** Nach Decay → ALLTAG, Intensität auf 1 zurückgesetzt.
- **(G/H/I)** Systeme intakt (Destruction/Gore), iGPU-Gesetz, GitHub-Budget.
- Layout: Leichen ohne Überschneidung zwischen B/C-Gruppen (≥ 25 m),
  alle Zeugen atomar unter 40 m (FLUCHT-Decay), Quelle fern genug von
  Gewässern, Leichen via `apply_damage(500)` → `_dead` bleibt in Gruppe
  `npc` (Zählung funktioniert); Wanted nach Leichen-Kills auf 0 gesetzt.

## Verifikation (ehrlich)
- **CI Run 47650707139** — ROT (P41: FLUCHT nicht beobachtbar — Layout-Fehler
  durch die 40-m-Decay-Regel; Ursache gefunden, s. o.).
- **CI Run 47651080160** — P41 **grün** (Annotation: `phase41_test :: [P41] PASS`),
  aber Slice c rot: **P14-Flake erneut** — diesmal „Assist findet nach
  Sichtfreigabe kein Ziel mehr“ + Kaskaden-Fehler „Totes Ziel bleibt
  eingerastet“ (null==null). Ursache: **Welt-Fahrzeuge (Layer 16)** kreuzen
  die Sichtlinie (Mask 1|8|16). Fix Stufe 3 (`0035734`): Assist-Abschnitt in
  isolierte Arena bei y=400 verlagert (Welt-Fahrzeuge/NPCs können nie in die
  Sichtlinie), Welt unangetastet, Restore des Spielers vor Sektion 5.
- **CI Run 47651495040** (Commit 0035734) — **alle Check-Runs grün** (Slices
  a–f inkl. phase14_test und phase41_test, perf_probe, phase15_probe);
  Annotations zeigen `phase14_test :: [P14] PASS` und `phase41_test :: [P41] PASS`.
- Static: `gdscript_check.py` (tree-sitter) — 0 Fehler über alle Dateien.
- **Nicht verifiziert:** dass Intensität 2/3 sich im Spiel „richtig“ anfühlt —
  Feel-Tuning ist Handwerk, keine Headless-Metrik; die Regeln sind arithmetisch
  dokumentiert und damit reproduzierbar.

## Δ P40 → P41
- **+4 Konstanten, +1 Feld, +2 Funktionen** (`_witnessed_victims`,
  `get_panic_intensity`), FLUCHT-Velocity/Timer skaliert, 1 Reset bei ALLTAG.
  Kein neues Physik-/Audio-/Material-Feature; iGPU-neutral; Repo +~9 KB (Test).

## Nachschlag: P15-Flake behoben (2026-12-06, Runs 47652363174 → 47654936900)
Der P15-Flake ist **gelöst** (3/3 Läufe PASS, Run 47654936900). Telemetrie aus
den CI-Annotations (Telemetrie-Erweiterungen `db5835a`/`ea98406`, Artefakt-
Upload `b876be0`, diag-Annotation `af80ff5`): physticks ≈ frames (1:1),
`ray=frei(60m)`, `crash=false`, Position/Tempo identisch in allen Läufen —
die frame-fixen Gates (780/898/901) feuerten, **bevor** das Rotationstempo
erreicht wurde (anämische Startbeschleunigung, R(v) ≈ 600 + 4,75·v + 3,0·v² N).
Fix: Rotations-Wächter (S bei `rotation_speed`), waypoint-basierte Kette ab
Abheben (kein Frame-Zähler mehr), isolierte Flug-Arena y=400, Runway-/Helipad-
Reibung 0,02, Watchdog @3000. Diagnose-Infrastruktur (Voll-Logs-Artefakt,
`colliding_bodies`/Raycast/Physik-Ticks in FAIL-Meldungen) bleibt im Repo.

## Offene Punkte
1. ~~P15-Flake~~ — **ERLEDIGT** (siehe Nachschlag oben): deterministisch grün,
   3/3 Läufe PASS (Run 47654936900).
2. **Fahrzeug-Suspension-Tuning** (Konstanten `sandbox_vehicle.gd` L175–179 /
   `sandbox_bike.gd` L82–98).
3. **Gore/Ragdoll-Politur**.
4. perf_probe-Baseline (`p11`) ungemessen; Intensitäts-Schwellen (2/4 Opfer)
   sind GTA-Bauchgefühl, nicht empirisch kalibriert.
