# Phase 21 — Nebenjobs, Renn-Serien, Jahreszeiten & neue Parks

Stand: 2026-12-05 · Recherche vor dem Bau (A–E), Verifikation nach dem Lauf (F).
Projektregeln: 100 % eigenes GDScript, keine Fremdassets/Fremdcode, Lizenzen nur
per GitHub-API (bei NOASSERTION echte LICENSE lesen), `gl_compatibility`/iGPU-Budget
(60 FPS, keine GI/SSR/Compute, keine GPU-Partikel), reine Statik-Libs für headless
Tests, pro Phase eigener Test + Voll-Regression + Perf-Delta, deutsche Doku.

## A. GTA5-Soll (Mechaniken)

| Feature | GTA-Vorbild | Quelle | Übernahme |
|---|---|---|---|
| **Vigilante** | Polizei-Nebenjob: im Polizeifahrzeug starten, Verbrecher jagen, 12 Stufen, Belohnung **50×n²**, Zeitlimit, Aussteigen >60 s = Abbruch, Fail → Reset auf Stufe 1, Stufe 12 = Rüstungs-Bonus | IGN/GTA Wiki Vice City [1][2] | `VigilanteLib` (50×n², Zeit/Stufen) + `VigilanteService` (Polizeiwagen, fliehendes Verbrecher-Auto, Fang-Radius, Aussteigen=Fail) |
| **Taxi-Nebenjob** | Fahrer-Modus: Fahrgäste abholen→liefern, Fahrpreis nach Distanz, **Trinkgeld wächst mit Serie** (max nach 10), sinkt bei Zeitverzug (3 %/30 s) und Schaden | GTA V Taxi Work (Reddit r/GTAV) [3], GTA IV Taxi Rides [4] | `TaxiLib` (Tarif, Trinkgeld/Serie, Sterne aus Zeit+Schaden) + `TaxiJob` (Taxi fahren, Fahrgast-Pool, Bewertung) |
| **Renn-Serien** | Mehrere wählbare Strecken, Serienwertung über Punkte, Champion-Bonus | GTA5 Street Races | `RaceLib.COURSES` (3 Kurse) + `RaceSystem`-Serie (Punkte 10/6/3, Champion nach 3 Rennen) |
| **Jahreszeiten** | GTA5 hat keine Seasons → Berlin-Realismus-Erweiterung | krzmig/godot-simple-sky-project (MIT) [5], TCA_Weather (MIT) [6] | `SeasonLib` (32-Tage-Jahr, 8 Tage/Jahreszeit, Laub-/Gras-Färbung, Saison-Regeln) + `DayNight`-Tageszähler |

## B. Berlin-Realdaten (neue Parks + Saison-Regeln)

**Mauerpark** (Prenzlauer Berg/Wedding, Bernauer Str. 63–64):
- **15 ha** (Erweiterung 2020), ehemaliger Todesstreifen der Berliner Mauer [7][8].
- **Flohmarkt jeden Sonntag 10–18 Uhr, ganzjährig** (~400–450 Stände), Eintritt frei;
  Marktverwaltung warnt ausdrücklich vor **Taschendieben** im Gedränge [9][10].
- **Bearpit Karaoke** im steinernen Amphitheater: So ab ~15 Uhr, **Mitte Mai–Mitte
  Oktober** (Grün Berlin), bei gutem Wetter [9][11].
- **Hinterlandmauer** (Ostseite): Graffiti parkseitig erlaubt, denkmalgeschützt [10].
- **Kriminalität: 207 Straftaten 2024** (Senatsantwort Drucksache 19/26945, DWH FI
  Stand 21.08.2026) — v. a. Taschendiebstahl (16) + Eigentumsdelikte [12].
  → Index 207/15 ha = 13,8/ha → **21** („erhöht", 1 Polizei, Überfall-Events).

**Viktoriapark** (Kreuzberg, Kreuzbergstr. 15):
- **12,8 ha** auf dem **Kreuzberg (66 m üNN)**, höchste natürliche Erhebung der
  Innenstadt; Nationaldenkmal von Schinkel (1821) [13][14].
- **Künstlicher Wasserfall** (1888–94, Granit/Kalkstein): **24 m Höhenunterschied**,
  ~13.000 L/min, Wasser wird hinaufgepumpt; **Betrieb Gründonnerstag–Mitte/Ende
  Oktober, täglich 9–21 Uhr, im Winter abgeschaltet** (berlin.de) [14][15].
  → Spiel: nicht Winter, 9–21 Uhr; Sturzhöhe 24 m / 2,6 ≈ **9 m**.
- Wolfsschlucht + Teich am Fuß; ruhiger Park.
- **Kriminalität: 25 Straftaten 2024** (Drucksache 19/25259, DWH FI Stand 23.02.2026;
  2023: 18, davon 8 Diebstähle, kein Drogen-/Sexualdelikt) [16][17].
  → Index 25/12,8 ha = 1,95/ha → **3** („erhöht" knapp, 1 Polizei, selten Events).

**Jahreszeiten:** Berlin-Laubwechsel Okt/Nov, Winter kahl/bereift. Die realen
Saison-Fenster (Wasserfall Apr–Okt, Karaoke Mai–Okt) werden auf das Spieljahr
(32 Tage, 8/Jahreszeit) abgebildet: Wasserfall = nicht Winter; Karaoke = Sommer.

## C. Komponenten & Lizenzen (GitHub-API)

| Repo | Lizenz (API) | Nutzung |
|---|---|---|
| `krzmig/godot-simple-sky-project` (128★) | **MIT** (LICENSE gelesen) | Seasons-/Tag-Nacht-Idee |
| `kS222138/TCA_Weather_System` (40★) | **MIT** | Wetter-/Umgebungs-Idee |
| `Jaludex/VibeTaxi-Godot` | **MIT** | Taxi-Fahrer-Job-Idee |
| `toxazol/crystal-taxi` | NOASSERTION → echte LICENSE = **CC BY-NC-ND 4.0** | **ausgeschlossen** (non-commercial + no-derivatives) |
| `madebynova/vigilante`, `microsoftbost45-byte/hector-miller` | keine Lizenz | **ausgeschlossen** |

GTA-Mechaniken (IGN/GTA Wiki/Reddit) sind **Daten/Rezept, kein Code**. Alle Meshes,
Shader und Logik sind komplett eigen; keine Fremdassets, kein C#, keine GDExtension.

## D. Architektur-Entscheidungen

1. **Eine Wahrheit je Domäne:** `SeasonLib`, `VigilanteLib`, `TaxiLib`, `RaceLib`
   (Kurse/Serie), `ParkLib` (Parks/Specials/Kuppel) — reine Statik für headless Tests.
2. **Jobs nach MedicService-Pattern:** 1 Fahrzeug (`SandboxVehicle`, Spieler steigt
   sofort ein) + 1 Ziel; Aussteigen = Abbruch/Ende; 2 Distanz-Checks pro Physik-Tick.
3. **Vigilante-Verbrecher Transform-animiert** (wie die Renn-KI, kein Physik-Body)
   → billig; flieht zu Straßenkreuzungen weg vom Spieler; Fang-Radius halten = verhaftet.
4. **Taxi-Schaden** über `body_entered` + `get_speed() > Schwelle`; Sterne aus Restzeit
   + Schaden, Trinkgeld wächst mit Serie (Deckel 10), gute Fahrt hält sie.
5. **Renn-Serie opt-in** (Standard-Kurs „kiez" bleibt exakt P18/P19 → keine Regression);
   3 Kurse auf dem Straßenraster (k×256), Punkte 10/6/3, Champion nach 3 Rennen.
6. **Viktoriapark-Kuppel als Park-Detail** (eigenes Heightmap-Mesh + `HeightMapShape3D`),
   NICHT über TerrainLib — der Chunk (3,8) ist ROAD/ALTBAU und bleibt flach, so bleibt
   P20-Terrain unverändert. Wasserfall folgt der Dome-Oberfläche, Saison/Uhrzeit-Toggle.
7. **Mauerpark-Specials:** Stände (So 10–18 sichtbar), Amphitheater/Mauer permanent,
   Karaoke/Flohmarkt-Boost der Zivil-Dichte (Budget-Deckel 10).
8. **SeasonLib färbt geteilte MatLib-Materialien** (eine Albedo-Änderung wirkt sofort
   auf alle MultiMeshes/Chunks) — keine Extra-Geometrie, kein Mesh-Tausch.
9. **DayNight-Tageszähler** aus `get_total_hours()` + `day_offset` (Save); Jahreszeiten-
   Wechsel bei Tageswechsel (2 Hz geprüft).
10. **Hasenheide versetzt** (260,680), damit Viktoriapark (200,520) nicht überlappt.

## E. Test-Plan

`tests/phase21_test.gd` (19 Checks, frame-getakt): Season-Mathe/Regeln, DayNight-
Jahreszeiten-Färbung, Vigilante-Mathe/Aktiv/Verhaftung/Fail, Taxi-Mathe/Aktiv/Fahrt,
Renn-Kurse/Serien-Champion, Park-Katalog (15, Indizes, Kuppel), Mauerpark-Specials
(Flohmarkt So/Mo, Karaoke), Viktoriapark (Wasserfall Sommer/Winter, Denkmal, Bewohner),
Persistenz-Roundtrip, Welt-Integration. Dazu Voll-Regression P1–P21 + Perf-Delta.

## F. Umsetzung und Verifikation

### Implementierung (fertig)

| Datei | Inhalt |
|---|---|
| `scripts/world/season_lib.gd` | **Eine** Jahreszeiten-Wahrheit: 32-Tage-Jahr/8 je Saison, `day_from_hours`/`season_for_day`/`day_of_week`/`is_sunday`, Laub-/Busch-/Gras-/Rasen-Farben, `civilian_factor`, `waterfall_active`/`karaoke_active`/`flea_market_active`, `apply` (MatLib-Albedo), `label` |
| `scripts/world/vigilante_lib.gd` | **Eine** Vigilante-Rechnung: `reward_for_level` (50×n²), `time_for_level`, `criminal_speed`, `flee_target`, Fang-Radius/Haltezeit/Escape-Distanz, Legend-Bonus |
| `scripts/world/vigilante_service.gd` | Polizei-Nebenjob: Polizeiwagen (Blaulicht) + fliehendes Verbrecher-Auto (Transform), Fang-Hold, Aussteigen=Fail, 12 Stufen, Persistenz |
| `scripts/world/taxi_lib.gd` | **Eine** Taxi-Schicht-Rechnung: Tarif, `time_for_distance`, `tip_for_streak` (Deckel 10), `stars` (Zeit+Schaden), `tip_final`, `streak_after`, `pickup_pos` |
| `scripts/world/taxi_job.gd` | Taxi-Fahrer-Job: Taxi (beige) + Fahrgast-NPC (Pool), abholen→liefern, Schaden via `body_entered`, Sterne/Serie/Trinkgeld, Schichtende, Persistenz |
| `scripts/world/race_lib.gd` | +`COURSES` (kiez/airport/park), `SERIES_ORDER`/`SERIES_POINTS`/`SERIES_BONUS`, `course_*_for`/`medal_for_time_for`/`series_points_for_rank` (Standard-kiez kompatibel) |
| `scripts/world/race_system.gd` | Multi-Kurs (3 Schilder) + opt-in-Serie (`start_series`, Punkte/Champion/Reset), Kurswahl, Serien-Persistenz |
| `scripts/world/park_lib.gd` | +Mauerpark (207 Taten/15 ha) & Viktoriapark (25/12,8 ha), Hasenheide versetzt, `VIK_MOUND_*`/`vik_height`, `civilian_factor` mit Saison |
| `scripts/world/park_system.gd` | Viktoriapark-Kuppel (Mesh+HeightMap-Collider) + Wasserfall/Felsen/Teich/Denkmal/Bäume; Mauerpark-Stände/Amphitheater/Hinterlandmauer; Saison-Leben + Special-Toggle + Civ-Boost |
| `scripts/world/day_night.gd` | Tageszähler (`get_day`/`set_day`/`day_offset`), `_check_season` (Jahreszeiten-Wechsel) |
| `scripts/core/story_system.gd`, `game.gd`, `world/world.gd`, `ui/kiez_phone.gd` | +3 Kontakte/Dispatch (vigilante/taxi_job/race); Save-Block `phase21` (Vigilante/Taxi/Tag); VigilanteService+TaxiJob in Welt; KiezFon-Uhr + Tag/Jahreszeit |
| `tests/phase21_test.gd/.tscn` | 19 frame-getaktete Checks (Season, DayNight, Vigilante, Taxi, Renn-Serie, Parks/Specials, Persistenz, Welt) |

### Design-Stolpersteine

1. **Typ-Inferenz an Variant-Array:** `for cp in (c["course"] as Array)` liefert
   Variant → `var dir := (cp - prev)` scheitert („Cannot infer type"). Fix:
   `var cpv := cp as Vector3` vor der Arithmetik. (Blockierte world.gd → alle
   Systeme Nil; nach Fix sofort grün.)
2. **Viktoriapark-Hügel:** Chunk (3,8) ist ROAD/ALTBAU → TerrainLib bleibt dort
   flach. Eigene **Park-Detail-Kuppel** (Heightmap-Mesh + `HeightMapShape3D`)
   statt TerrainLib-Änderung → keine P20-Regression. Wasserfall folgt der
   Dome-Oberfläche (`vik_height`), Wasser/Teich Saison-getoggelt.
3. **Renn-Serie opt-in:** Standard-Kurs „kiez" bleibt exakt P18/P19 (8 Tore,
   2 Runden) → deren Tests unverändert grün; Serie nur via KiezFon aktiv.
4. **Jahreszeiten = Material-Färbung:** eine Albedo-Änderung auf geteilten
   MatLib-Materialien wirkt auf alle MultiMeshes — keine Extra-Geometrie.
5. **Hasenheide versetzt** (260,680), damit Viktoriapark (200,520) nicht überlappt.
6. **P11-Uhrformat:** KiezFon-Uhr zeigt jetzt Zeit + Tag/Jahreszeit → P11-Assertion
   auf Zeit-Präfix (`begins_with("14:30")`) aktualisiert (Intent bleibt).
7. **P20-Parkzahl:** `ParkLib.count()` 13→15, P20-Test-Expectation angepasst.

### Lizenz-Fazit

Alle Muster **MIT**, nur als Idee: krzmig/godot-simple-sky-project (Seasons),
TCA_Weather_System (Wetter), Jaludex/VibeTaxi-Godot (Taxi). `toxazol/crystal-taxi`
NOASSERTION → echte LICENSE = **CC BY-NC-ND 4.0** → ausgeschlossen. Vigilante-Repos
ohne Lizenz → ausgeschlossen. GTA-Mechaniken = Daten/Rezept. Parkflächen/Kriminalität
aus Wikipedia/berlin.de/Abgeordnetenhaus-Drucksachen 19/26945 & 19/25259 (PKS 2024).
Komplett eigener Code, keine Fremdassets, kein C#/GDExtension.

### Tests & Performance

- **Phase-21-Test:** 19 Checks, **PASS**, 0 Errors / 0 Warnings (nach dem
  Variant-Inferenz-Fix). Geprüft: Season-Mathe/Regeln, DayNight-Färbung
  (Sommer grün/Winter kahl), Vigilante (50×n², Aktiv, Verhaftung +€50, Fail/Reset),
  Taxi (Tarif/Sterne/Serie, 5-Sterne-Fahrt +€25), Renn-Kurse/Champion (+€1500,
  Reset), Park-Katalog (15, Mauerpark 21/Viktoriapark 3, Kuppel 10 m), Mauerpark
  (Stände/Amphitheater/Mauer, Flohmarkt So offen/Mo zu, Karaoke), Viktoriapark
  (Wasserfall Sommer an/Winter aus, Denkmal, Bewohner auf Hügel), Persistenz, Welt.
- **Voll-Regression P1–P21:** **21/21 PASS**, 0 Errors / 0 Warnings (P11-Uhrformat
  und P20-Parkzahl angepasst; P18/P19-Rennen unverändert kompatibel).
- **Welt-Smoke** (`world.tscn --quit-after 150`): exit 0, 0 Fehler/Warnungen.
- **Perf-Delta P20→P21** (Probe am Alexanderplatz, Kern):

  | Kennzahl | P20 | P21 | Δ |
  |---|---|---|---|
  | Surfaces | 580 | 582 | +2 (2 zusätzliche Kurs-Schilder) |
  | Dreiecke | 34.228 | 34.276 | +48 (Schilder) |
  | CollisionShapes | 350 | 352 | +2 (Schild-Collider) |
  | RAM | 77,3 MB | 78,0 MB | +0,7 MB |
  | Nodes | 1.929 | 1.947 | +18 (2 Job-HUDs + 2 Schilder + Park-Erweiterung) |

  Jahreszeiten = nur Material-Färbung (0 Geometrie), Jobs nur im Einsatz
  (Probe inaktiv), Serien reine Zahlen, Park-Specials nur im aktiven Park
  (Probe im Kern → keiner aktiv). Draw-Call-Obergrenze bleibt winzig (582).
- **Toolchain-Hinweis:** Sandbox-Reset → Godot 4.7.2 erneut aus Quelle gebaut
  (`target=template_debug disable_path_overrides=no`, ~23 min), pkgconf 3.0.11
  via meson/ninja, Klassen-Cache aus `class_name` regeneriert (98 Einträge).

## Quellen

- [1] IGN — Vigilante Missions (Vice City): https://www.ign.com/wikis/grand-theft-auto-vice-city/Vigilante_Missions
- [2] GTA Wiki — Vigilante in GTA Vice City: https://gta.fandom.com/wiki/Vigilante_in_GTA_Vice_City
- [3] Reddit r/GTAV — Taxi fare/tip mechanics: https://www.reddit.com/r/GTAV/comments/1hc9jrn/does_the_taxi_fare_increase/
- [4] GTA Wiki — Taxi Rides (IV): https://gta.fandom.com/wiki/Taxi_Rides
- [5] krzmig/godot-simple-sky-project (MIT): https://github.com/krzmig/godot-simple-sky-project
- [6] kS222138/TCA_Weather_System (MIT): https://github.com/kS222138/TCA_Weather_System
- [7] Wikipedia — Mauerpark: https://en.wikipedia.org/wiki/Mauerpark
- [8] Nomado — Mauerpark Guide: https://www.nomadotravel.app/en/attractions/mauerpark
- [9] BerlinEcho — Flohmarkt Mauerpark: https://berlinecho.de/maerkte/flohmarkt-mauerpark/
- [10] BerlinAuthority — Mauerpark: https://berlinauthority.com/en/attractions/marche-aux-puces-mauerpark
- [11] markt.de — Mauerpark Flohmarkt: https://www.markt.de/ratgeber/flohmaerkte/Berlin-Mauerpark-Flohmarkt-Troedelmarkt-mit-Atmosphaere/
- [12] Drucksache 19/26945 (Mauerpark Straftaten 2024): https://pardok.parlament-berlin.de/starweb/adis/citat/VT/19/SchrAnfr/S19-26945.pdf
- [13] Parks und Gärten — Viktoriapark: https://www.parks-und-gaerten.de/viktoriapark/
- [14] BerlinEcho — Viktoriapark: https://berlinecho.de/viktoriapark/
- [15] vonortzuort — Viktoriapark: https://vonortzuort.reisen/deutschland/berlin/viktoriapark/
- [16] Drucksache 19/25259 (Viktoriapark PKS 2020–2025): https://pardok.parlament-berlin.de/starweb/adis/citat/VT/19/SchrAnfr/S19-25259.pdf
- [17] B.Z. — Berliner Parks Kriminalität: https://www.bz-berlin.de/berlin/hier-machen-sie-besser-keinen-spaziergang
- Jaludex/VibeTaxi-Godot (MIT): https://github.com/Jaludex/VibeTaxi-Godot
- toxazol/crystal-taxi (CC BY-NC-ND, ausgeschlossen): https://github.com/toxazol/crystal-taxi
