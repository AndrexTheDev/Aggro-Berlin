# Phase 40 — Panik-Schrei (Panic Voice, „Einzel-Schrei trägt die Szene“)

## Kontext
Phase 38 hat das Spiel hörfähig gemacht (14 prozedurale Clips), Phase 39 hat
Mengenpanik spürbar gemacht — aber lautlos. Diese Phase schließt die Lücke und
setzt Kandidat **(1)** aus `docs/PHASE39_RESEARCH.md` §F um (15. Clip).

## Design
- **SoundLib-Clip 15 `scream`** (`scripts/core/sound_lib.gd`):
  - Stimmspur `_scream_voice(0,95 s, amp 0,58)`: absteigende Kontur
    760 → 470 Hz (beschleunigt, `pow(prog, 1,3)`) + Vibrato (`sin(TAU·8,5·t)·55 Hz`),
    Phase integriert (kein phasenrichtiges Sinus-Abtasten), 3 Obertöne
    (Grund + 2.×0,22 + 3.×0,10 gewogen), Hüllkurve `(1−e^(−16t)) · e^(−3,4·prog)`
    (Attack ≈ 60 ms, dann exponentieller Abfall). Kein Zufall in der Stimmspur.
  - Atemspur `_bandpass(0,95 s, 0,34, 1300 Hz, Seed 35)` darüber.
  - 0,95 s · 22050 Hz · mono · 16-bit ≈ **41,9 KB PCM**; Gesamt-PCM aller
    15 Clips ≈ **154 KB** (analytisch: P38-Doku 113 KB + 41,9 KB; der P40-Test
    gibt den exakten `Gesamtumfang PCM` der 15 Clips aus — nicht CI-verifiziert gelesen).
  - **Kein Gesang/keine Melodie** — kurzer erschrockener Aufschrei.
- **`Sound.play_scream(pos) -> bool`** (`scripts/core/sound.gd`):
  - **Globaler Cooldown 1,5 s** (`SCREAM_COOLDOWN_S`) via `Time.get_ticks_usec()`;
    Rückgabe `true`, wenn tatsächlich abgespielt wurde, sonst `false`.
  - Strategie: ein Einzel-Schrei trägt die Szene — Massenpanik füllt sonst
    den Player-Pool (max. 10 3D-Player) und Ohr & Leistung.
- **Verdrahtung** (`scripts/npc/npc_ai.gd`): `_on_danger()` ruft nach
  PANIK-Eintritt (45-m-Zivilisten-Pfad) `Sound.play_scream(global_position)`.
  Gang (early-return) und Polizei ohne Wanted erreichen den Zweig nicht —
  lautlos, wie gefordert. ANGRIFF/FLUCHT-Decay unverändert.

## Test (tests/phase40_test.gd, in Slice f, CI Run 47646681495 + 47646997713)
- **(A) SoundLib-Kontrakt:** IDS = 15, enthält `scream`; `build_all()` = 15;
  `scream` ist `AudioStreamWAV`, mixed @ 22050 Hz, ≥ 40 000 B PCM, mittlerer
  Abtastwert ≥ 500 (nicht still); Gesamtumfang PCM ausgegeben.
- **(B/D) Cooldown-Semantik:** erster `play_scream` → `true` und Zähler +1;
  unmittelbarer Nachruf → `false`, Zähler unverändert; nach Rücksetzen von
  `_scream_next_usec` auf 0 → `true`, Zähler +1; Re-Armierung geprüft.
- **(C) Integration (Arena y=400):** `Game.emit_danger` → 38-m-Zivilist →
  PANIK + `scream`-Zähler ≥ 1; 47,5-m-NPC bleibt ALLTAG (45-m-Cutoff);
  Silence-Probe: Danger exakt auf den Gang → **exakt 1** Schrei (nur der
  Zivilist B, Gang lautlos), Polizei ohne Wanted ALLTAG und lautlos.
- **(F/H/G) Systeme intakt** (Destruction/Gore), **iGPU-Gesetz**
  (kein SSR/SDFGI/SSAO; Audio ist CPU-Synthese), **GitHub-Budget**.
- Test zählt kohortensicher: Assertions relativ zum Zähler-Stand vor der
  Aktion bzw. innerhalb desselben Frames (atomar gegenüber Physik); der
  Cooldown-Reset/Roundtrip ist explizit.
- `phase38_test.gd`-Contract aktualisiert (14 → 15 Clips; bewusste
  Vertrags-Evolution, P38-Feature unverändert).

## Verifikation (ehrlich)
- **CI Run 47646681495** (Commit 39ee3fb): alle Slices a–f grün,
  perf_probe ✓, phase15_probe ✓ — P40-Slices grün.
- **CI Run 47646997713** (Commit 521860b, Branch HEAD): alle Slices grün;
  Slice-Annotations (neu) zeigen: **`phase40_test :: [P40] PASS — alle Checks
  grün (Panik-Schrei: Synthese, Cooldown, Verdrahtung, Gang/Polizei lautlos)`**,
  außerdem P14–P39 alle PASS/ALLE BESTANDEN (Slice c/f) — CI sieht jeden Test.
- Static: `gdscript_check.py` 0 Fehler über alle geänderten Dateien.
- Audio ist headless nicht hör-prüfbar — verifiziert sind Synthese-Kontrakt
  (PCM-Größe, mittlere Amplitude), Cooldown-Logik und Verdrahtung,
  **nicht** die wahrgenommene Qualität des Schreis.
- perf_probe-Zeile auf „15 prozedurale Clips, inkl. scream“ aktualisiert;
  keine Byte-Behauptung im CI-Print (Zahl wäre nur analytisch).

## Δ P39 → P40
- **+1 Clip** (scream, synthetisch), **+1 Autoload-Funktion** (`play_scream`),
  **+1 globaler Cooldown** (1,5 s), **1 `Sound.play_scream`-Insert** in
  `_on_danger`. PCM-Zuwachs ≈ 41 KB (analytisch). Keine Physikänderung,
  iGPU-neutral, 0 neue Assets/Lizenzen.

## Grenzen & bewusste Nicht-Ziele
- Kein Feldschrei-VARIANTEN (1 Clip, kein Zufalls-Pick) — Variante wäre trivial,
  aber P38/P40-Budget bewusst klein halten; re-evaluieren, wenn Schreie zu
  monoton wirken (dann Seed-Varianten mit höherem Aufzeichnungs-Byte-Preis).
- Cooldown **global** (nicht pro NPC): gewollt (Einzel-Schrei). Per-NPC-
  Cooldown wäre GTA-nächster, aber „Chor“-Risiko — verworfen für Scope.
- Kein Subtitle/„Aaaah!“-Text — scope.

## Offene Punkte / nächste Kandidaten
1. **Panic-Intensität ∝ Opferzahl** (statt binär) — Testbarkeit gut, klein.
2. **Fahrzeug-Suspension-Tuning** (Konstanten in `sandbox_vehicle.gd`
   L175–179 / `sandbox_bike.gd` L82–98) — Feel-Tuning, keine headless Verifikation.
3. **Gore/Ragdoll-Politur** (Decals > 1 Ebene, Blutpfützen-Pool).
4. **P15-Flakiness** (vorbestehend; 1 Fail in 15 Isolationsläufen; Annotations
   enthalten seit 0fe86a0 die FAIL-Zeilen — der nächste rote Lauf zeigt den
   fehlschlagenden Check).
5. perf_probe-Baseline (`-- p11`) wird im CI nicht gefahren — Delta ungemessen.
