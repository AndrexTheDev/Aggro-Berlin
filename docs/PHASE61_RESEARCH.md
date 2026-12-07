# Phase 61 — Komfort-Audio-Runde (P38-Nachschlag)

**Stand:** 2026-12-07 · **CI:** Run **47736175303** (success, alle Slices inkl. `phase61_test`)

## Ausgangslage
`docs/PHASE38_RESEARCH.md`: „Komfort-Audio: Schwimm-/Splash-Sounds, Explosion-Unterwasser-
Variante, UI-Klick, Granaten-Abschuss — bewusst verschoben (Scope)“. UI-Klick wurde in P42
erledigt; es fehlten: **Splash, Explosion-Unterwasser, Granatenwurf-Whoosh**.

## Umsetzung (SoundLib — prozedural, 0 Assets, 0 Lizenzen)
Neue Clips (22050 Hz mono 16-bit PCM, IDS 19 → **22**):
- `splash` — Wassereintritts-Geräusch am Schwimm-Eintritt (`player_controller._enter_water`).
  Synthese: 2,2 kHz-Aufklatschen + 850-Hz-Wasserband + 420→150 Hz tief abfallender Ton.
- `explosion_underwater` — gedämpfte Detonation (`Gore.explode` wählt automatisch, wenn
  Detonationspunkt unter dem Wasserspiegel liegt: `<WaterLib.surface_y`); Tiefpass-<250 Hz,
  lange Ausklangphase.
- `grenade_throw` — Wurf-Whoosh am Granatenwurf (`GrenadeSystem._throw`), 1,8 kHz-Band +
  180→420 Hz ansteigender Ton.
Sound-Autoload: `play_splash/play_explosion_underwater/play_grenade_throw` (eigene dB: −5/0/−8).

## Zähler-Migration
`phase38_test`/`phase40_test` 19→22 (IDS + build_all + Stream-Anzahl-Strings); `perf_probe`
Druckzeile analog. `get_play_counts` erweitert die 3 IDs (Autoload gruppiert automatisch).

## Grenzen
- Splash/UW-Explosion headless nicht abnehmbar (kein Wasser/Audio) — Verdrahtung per Zähler
  geprüft; Hörtest (Lautstärke/Timing) ist Nutzer-Aufgabe (PHASE42: „Audio-Runde am Projektende“).

## Regressionstest `tests/phase61_test.gd` (Slice f)
(A) Synthese aller 3 Clips (WAV, 22050 Hz, Daten > 0); (B) Autoload-Methoden + Zähler;
(C) `Gore.explode` → exakt 1 Explosions-Clip (UW- oder Luft-Variante);
(D) `GrenadeSystem._throw` → `grenade_throw` gezählt.
