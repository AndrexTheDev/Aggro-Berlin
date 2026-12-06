# Phase 30 — Justiz & Bewährung (Recherche)

## A. Scope & Priorisierung
**Auftrag:** „Weiter" → systematisch nächste Phase, die wichtigsten Dinge
zuerst. Knüpft an Phase 29 (Criminal-Profile/Asservatenkammer/Ergeben) an.
**Umgesetzt (3 Kern-Mechaniken, GTA-getreu, test-sicher, iGPU-Budget):**
1. **Bewährung (Probation):** Nach Busted eine Bewährungsfrist. Wer sauber
   bleibt, wird mit Profil-Abbau belohnt; wer rückfällig wird, verliert sie.
2. **Widerstand / Resisting Arrest:** Während der Festnahme-Countdown läuft,
   kann man loslaufen und sich losreißen — kostet aber +1★ (GTA IV/V).
3. **Rehabilitation / Sozialstunden:** Auf der Wache aktiv das Criminal-
   Profile senken (Geld + Zeit). Irredeemable bleibt permanent.
**Bewusst zurückgestellt (Kosmetik/Später):** volles Gefängnis-Interior
(GTA baut Gefängnisse als Orte, nicht als Spielsystem [2]), Metallic/Flip-
Lack, Reifendruck, Garage-Umbau, weitere Fahrzeuggattungen.
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets, gl_compatibility /
iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## B. GTA-Vorbilder (Recherche)
### Bewährung / Wiederholungstäter
- GTA VI: Busted = Bargeld weg, kleine Bail-Gebühr (ab Kap. 2), unregistrierte
  Waffen/Fahrzeuge weg, registrierte holbar, Fahrzeug → Impound [1][5].
- **Weder Surrender noch Busted verschlechtern das Criminal-Profile** — sie
  sind der sichere Weg im Vergleich zum Shootout [4]. Berlin: sauber bleiben
  nach Busted belohnt (Profil-Abbau), Rückfall widerruft die Bewährung.
- GTA hat kein offizielles „Probation"-System; Berlin-Adaption als leichte
  Status-Mechanik (kein Heat-/Bail-Multiplikator → keine Regression).
### Widerstand / Resisting Arrest
- GTA IV/V: Bei Festnahme (held at gunpoint) kann man sich losreißen, indem
  man wegläuft/zurückkämpft — das **erhöht sofort das Wanted-Level** (auf 2★
  bzw. +1) und die Polizei eröffnet das Feuer [GTA-Wiki Busted][V-Wanted].
- GTA VI: „If you resist arrest (and succeed), your wanted level will go up
  by 1 star and the police chase begins anew" [1]. Berlin: loslaufen während
  des Countdowns = Widerstand → +1★, Countdown abgebrochen.
### Rehabilitation / Profil-Agentur
- GTA VI: Profil sinkt durch nicht-tödliches Ausschalten/saubere Jobs [P29].
  Berlin: Sozialstunden auf der Wache (Geld + Zeit) als aktiver Profil-Abbau.
- Irredeemable ist permanent [P29] → Sozialstunden wirken dort nicht.
### Gefängnis
- GTA VI: Gefängnis ist ein **Ort** (Leonida Penitentiary, Cutscenes/Heists),
  kein spielbares Strafsystem; Busted → Respawn vor der Wache, nicht in eine
  Zelle [1][2][3]. Berlin folgt dem: kein erzwungenes Jail-Interior, sondern
  Bewährung + Rehabilitation als Spielsystem.

## C. Bestands-API (Inventur)
| Baustein | Vorhanden | Andocken für P30 |
|---|---|---|
| `Game.add_crime/clear_wanted` | Heat/Level, `_last_crime_time` | Bewährung-Status + Tick im `_physics_process` |
| `Game.add_profile/profile_tier` | Profil-Punkte, Irredeemable-Lock | Bewährung-Bonus (−10), Sozialstunden (−20) |
| `ArrestService._evaluate/_busted` | Countdown Fuß/Auto, Busted-Folgen | Widerstand bei Bewegung im Countdown; Bewährung nach Busted starten |
| `ArrestLib.can_arrest_foot/car` | Stillstand ≤1 m/s, Officer ≤3 m | Widerstand = horizontale Speed > STOP_SPEED während Countdown |
| `POIService` POLIZEI-Menü | Bestechen/Asservatenkammer/Zeugenaussage | + Sozialstunden-Button (`_rehab`) |
| `DayNight` (Gruppe `day_night`) | `advance_hours(h)`, `get_total_hours` | Sozialstunden kostet 2 Spielstunden |
| `ProfileSystem` HUD 660 | Profil-Label, Signal-Refresh | + Bewährungs-Label (Slot 690), Tick nur bei aktiv |
| Save `phase29` | Profil + Konfiskation | neuer Key `phase30` (Bewährung) |

## D. Architektur-Entscheidungen
1. **Bewährung = Game-Felder + Tick (wie Profil), HUD in ProfileSystem.**
   `probation_active` (bool) + `probation_remaining` (float). Start nach
   Busted (90 s). Tick nur bei aktiv: Wanted >0 → **widerrufen** (kein Bonus);
   Wanted 0 → herunterzählen; bei 0 → **erfolgreich** (Profil −10, Bonus).
   **Kein Heat-/Bail-Multiplikator** (sonst Regression in P27/P29-Tests, die
   zwei Verhaftungen hintereinander prüfen). Signal `probation_changed`.
   Persistiert im `phase30`-Key. HUD-Label Slot 690, Update gedrosselt.
2. **Widerstand = ArrestService, nur zu Fuß.** Läuft der Countdown (>0) und
   der Spieler bewegt sich (horizontale Speed > STOP_SPEED) → Widerstand:
   Countdown/Pursuit reset, Wanted +1★ (Mitte des nächsten Bands, decay-robust),
   Hint, 2-s-Cooldown. Im Wagen = einfach weiterfahren (kein Extra-Malus).
   Reine Lib-Mathematik (`ArrestLib.resist_heat`), kein neuer Body/Timer.
3. **Rehabilitation = RehabLib + POIService-Button.** Auf der Wache:
   „Sozialstunden (€80)" → Profil −20 + `advance_hours(2)`. Irredeemable →
   verweigert. Kein neuer Node, nur Menü-Aktion. Gibt dem Spieler Agentur
   über das Profil (GTA VI: saubere Aktionen senken das Profil).
4. **iGPU:** Bewährung = 2 Game-Felder + 1 HUD-Label (Tick nur bei aktiv).
   Widerstand = Logik im bestehenden ArrestService-Tick. Sozialstunden =
   Menü-Aktion. **0 neue Bodies/Meshes/Lichter**, +1 Node (HUD-Label).

## E. Verträge (Lib-Konstanten)
- `ProbationLib`: `DURATION 90.0` (s), `CLEAN_BONUS 10.0` (Profil-Abbau bei
  Erfolg). `static func is_violation(level:int)->bool` (level>0),
  `static func hud_text(remaining:float)->String`.
- `ArrestLib` (Erweiterung): `RESIST_COOLDOWN 2.0`,
  `static func resist_heat(level:int)->float` = Mitte des nächsten Bands
  (`min(5,level+1)*20+10`, cap 100).
- `RehabLib`: `COST 80`, `PROFILE_REDUCE 20.0`, `HOURS 2.0`.
  `static func can_rehab(irredeemable:bool)->bool` (nicht irredeemable),
  `static func rehab_cost()->int`.
- `Game`: `probation_active`, `probation_remaining`, `signal
  probation_changed(active:bool)`, `start_probation()`, `_tick_probation(delta)`,
  `get/apply_phase30_save_data`.
- `ArrestService`: `_resist_cooldown`, `_resist_arrest()`; `_busted` →
  `Game.start_probation()`.
- `POIService`: `_rehab()` + Button im POLIZEI-Menü.

## F. Umsetzung und Verifikation

**Umgesetzt (100 % eigenes GDScript, keine Fremdassets):**
- `scripts/world/probation_lib.gd` — DURATION 90 s, CLEAN_BONUS 10,
  `is_violation(level)` (level>0), `hud_text(remaining)`.
- `scripts/world/rehab_lib.gd` — COST 80, PROFILE_REDUCE 20, HOURS 2,
  `can_rehab(irredeemable)` (nicht irredeemable), `rehab_cost()`.
- `ArrestLib` erweitert: `RESIST_COOLDOWN 2.0`, `resist_heat(level)` =
  Mitte des nächsten Bands (`min(5,level+1)*20+10`, cap 100).
- `Game`: `probation_active`/`probation_remaining`, `start_probation()`,
  `_tick_probation(delta)` (Rückfall widerruft, sauber zählt herunter,
  bei 0 → Profil −10), Signal `probation_changed`, Save-Key `phase30`.
  **Kein Heat-/Bail-Multiplikator** (hält P27/P29-Regression stabil).
- `ArrestService`: `_resist_cooldown`, `_resist_arrest()` (Countdown abbrechen,
  Wanted +1★, Hint, 2-s-Sperre); Widerstand-Erkennung im Fuß-`_evaluate`
  (Countdown >0 + horizontale Speed > STOP_SPEED). `_busted` →
  `Game.start_probation()`.
- `ProfileSystem`: Bewährungs-Label (Slot 690), `_physics_process` tickt
  nur bei aktiver Bewährung (0,25 s gedrosselt), Signal-Refresh.
- `POIService`: Sozialstunden-Button im POLIZEI-Menü + `_rehab()`
  (€80 → Profil −20 + `advance_hours(2)`; Irredeemable verweigert).

**Verifikation:** `tests/phase30_test.tscn` **PASS, 21 Checks, EXIT 0**
(beim ersten Lauf, keine Fixes nötig). **Voll-Regression 30/30 PASS**
(smoke + P2–P30, je EXIT 0, 0 SCRIPT ERROR, 0 FAIL). Welt-Smoke EXIT 0.
Perf (sauberer Save): **587 Surfaces · 34.924 Tris · 354 Shapes ·
81,8 MB · 2.018 Nodes · 280 Chunks** — Delta P29→P30: ±0 Geometrie,
±0 Shapes, +1 Node (Bewährungs-HUD-Label), +0,1 MB. Widerstand/Sozialstunden
sind reine Logik bzw. Menü-Aktion (0 neue Bodies/Meshes/Lichter).

## Quellen
- [1] GameRant — What Happens When You're Arrested in GTA 6 (Busted): Bail ab Kap. 2, unregistrierte Waffen/Fahrzeuge weg, registrierte holbar, Impound; „resist arrest → +1 star, chase anew; surrender → wanted unchanged, profile unchanged": https://gamerant.com/gta-6-arrested-busted-what-happens/
- [2] gta6gta6.com — Can You Go to Jail in GTA 6? Lucia, Prison and Busted: Gefängnis = Ort (Cutscenes/Heists), kein spielbares Strafsystem; Busted → Respawn vor Wache: https://gta6gta6.com/gta-6-jail/
- [3] GTA 6 Wiki — Wanted Level in GTA VI: 1★ Patrol verhaftet ohne Waffe, 2★ Taser/hostiler, 3★ tödlich; Trespass Leonida State Prison → 4★: https://gta.wiki/w/Wanted_Level_in_GTA_VI
- [4] Steam Community — All Wanted Levels Database GTA VI: Wanted vs Heat, Surrender/Busted schaden dem Profil nicht, Psycho/Irredeemable kein Surrender: https://steamcommunity.com/sharedfiles/filedetails/?id=3845267900
- [5] Red Bull — GTA 6 Wanted & Heat levels: Busted = Bargeld/unregistrierte Waffen weg, BuckMe-Gebühr, Impound, owned weapons aus Trunk/Locker: https://www.redbull.com/int-en/gta-6-wanted-heat-levels
- [6] GTA Wiki (Fandom) — Police (law enforcement): Busted → nächste Wache, Waffen/Geld weg; höhere Level tödlich statt Verhaftung: https://gta.fandom.com/wiki/Police_(law_enforcement)
- [7] GTA Wiki (Fandom) — Wanted Level in GTA V: 1★ held at gunpoint, resist → 2★; vehicular arrest nach ~1 min ohne Cop-Treffer + Stillstand: https://gta.fandom.com/wiki/Wanted_Level_in_GTA_V
- [8] Grand Theft Wiki — Wanted Level in GTA V: arrest at gunpoint, resist → 3★ (Fuß), bail + ammo/armor confiscated, cooldown/FOV: https://www.grandtheftwiki.com/Wanted_Level_in_GTA_V
- GitHub-Lizenzcheck: Suchen „godot probation parole system" / „godot police
  arrest resist" leer → keine Referenz-Repos, 100 % eigenes GDScript, keine
  Fremdassets.
