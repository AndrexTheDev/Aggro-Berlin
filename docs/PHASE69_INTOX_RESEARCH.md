# Phase 69 — Rausch & Kater (AP 2)

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.5, §9 (AP 2) · Test: `tests/phase69_test.gd`

| Phase | Inhalt | CI |
|---|---|---|
| 68 | Körper & Ausdauer | grün (Run 47820520545) |
| 69 | Rausch & Kater | grün (Run 47890084643, `e67ec81`) |
| 70 | Klamotten | grün (Run 47828305677) |
| 71 | Fraktionen & Kiez-Ruf | grün (Run 47844347815, `fbcc193`) |
| 72 | Beute & Hehlerei | grün (Run 47852688186, `19d4283`) |
| 73 | Loot-System | grün (Run 47879953014, `b8471b9`) |

## 1. Ziel

Substanzen sollen kurzfristig stärker, ruhiger und schmerzfrei machen — und danach einen Kater
hinterlassen, der Ausdauer, Präzision und Farbe drückt. Toleranz verhindert Dauer-Spam, Mischrausch
bestraft das Stapeln. Alles klingt von selbst ab: **kein Sucht-/Entzugsmodell, keine Überdosis, kein
Tod** (Leitplanken §6). Darstellung ausschließlich über FOV, Kamera-Sway, vorhandenes
`Environment`-Adjustment, vorhandene Vignette, ein `ColorRect` und prozedurale Sounds — das
iGPU-Gesetz bleibt unangetastet (kein Shader, kein Screen-Read).

## 2. Dateien

| Datei | Inhalt |
|---|---|
| `scripts/player/intox_lib.gd` | **neu** — reine Daten/Mathe: Katalog, Kurven, Effektvektor + Klemmen, Toleranz, Mischrausch, HUD-Text, Tönung |
| `scripts/player/intox_system.gd` | **neu** — 1-Hz-Node (Gruppe `intox_system`): Dosen, Vorrat, Toleranz-Abbau, Verbraucher-Skalare, Hinweise, Audio, Persistenz |
| `scripts/world/day_night.gd` | `fx_sat`/`fx_contrast` (in `_apply()` addiert, 2 Hz), Konstanten `BASE_SAT`/`BASE_CONTRAST`/`SAT_CAP`/`CONTRAST_CAP` |
| `scripts/core/game.gd` | `fx_fov`, `fx_sway`, `fx_vignette`, `fx_tint`, `crime_aggro`; `_vignette_rect`, `_fx_tint`; `get_shake_offset` + Sway; `add_crime` × (1 + `crime_aggro`), `raise_heat_to`; Save-Block `phase69` |
| `scripts/player/body_system.gd` | `relief` (vorhanden) + `intox_speed`, `intox_regen`, `intox_cost`, `intox_spread`, `intox_melee`, `intox_status`; `spread_factor()` |
| `scripts/player/player_controller.gd` | FOV-Offset, Tritt-Faktor, `arrest_respawn` → `confiscate_for_arrest()`, `_respawn` → `clear_all()`, `last_confiscated` |
| `scripts/player/weapon_system.gd` | Streuung × `body.spread_factor()` |
| `scripts/npc/npc_dummy.gd`, `scripts/world/gas_bottle.gd` | `on_kicked(from_pos, melee_factor = 1.0)` |
| `scripts/world/poi_service.gd` | Substanz-Buttons (Späti: Bier/Korn/Koffein/Zigaretten, Döner: Bier, Supermarkt: Beruhigung), `_price_factor` × Rausch-Sympathie |
| `scripts/world/fence_lib.gd`, `scripts/world/fence_system.gd` | `sells_drugs(spot)` (Untergrund oder Fraktion `klan`), Kauf auf Vorrat + Einwerfen |
| `scripts/world/arrest_service.gd` | Hinweis „Substanzen beschlagnahmt" (`_drug_text`, Policy-Feld `confiscate_on_arrest`), `raise_heat_to` beim Widerstand |
| `scripts/world/safehouse_spot.gd` | Bett lässt Rausch ausklingen (`sleep_off`) |
| `scripts/core/sound_lib.gd`, `scripts/core/sound.gd` | Clips `heartbeat`, `tinnitus`, `breath` (jetzt 25 Clips), `play_heartbeat`, `play_tinnitus`, `play_breath` |
| `scripts/world/world.gd` | `IntoxSystem` als Welt-Knoten |
| `tests/phase69_test.gd` + `.tscn` | 15 Checks (Slice `g`) |
| `tests/phase38_test.gd`, `phase40_test.gd`, `phase61_test.gd` | Clip-Zahl 22 → 25 |

## 3. Datenmodell (`IntoxLib`)

```gdscript
const KEYS: Array[String] = ["speed", "stamina_regen", "stamina_cost", "pain", "spread", "melee",
    "aggro", "social", "sway", "fov", "sat", "contrast", "vignette"]
# Dosis: {"id": String, "t": float, "scale": float, "tol": float}
```

| id | Name | Klasse | € | Use strafbar? | Erwerbskanäle | Beschlagnahme | onset / peak / duration / comedown (s) |
|---|---|---|---|---|---|---|---|
| `alk_bier` | Sternburg Export | alkohol | 2 | nein | retail | nein | 6 / 40 / 150 / 75 |
| `alk_korn` | Korn | alkohol | 4 | nein | retail | nein | 4 / 60 / 180 / 110 |
| `beruhigung` | Beruhigungstabletten | sedativ | 18 | nein | retail | nein | 12 / 120 / 240 / 45 |
| `koffein` | Koffein-Tabletten | stimulans | 6 | nein | retail | nein | 5 / 60 / 150 / 20 |
| `tabak` | Zigaretten (Schachtel) | stimulans | 8 | nein | retail | nein | 1 / 12 / 60 / 18 |
| `speed` | Speed | stimulans | 35 | ja | fence | ja | 3 / 90 / 200 / 60 |
| `pille` | Pille | party | 40 | ja | fence | ja | 15 / 150 / 300 / 120 |

`fx`-/`down`-Vektoren je Substanz: unverändert aus `RPG_CRIME_ARCHITECTURE.md` §3.5 übernommen.
`catalog_problems()` prüft eindeutige IDs, bekannte Klasse, `price > 0`, positive Zeiten und
unbekannte Effekt-Schlüssel (leer = in Ordnung).

## 4. Regeln

| Thema | Regel |
|---|---|
| Rausch-Kurve | `level(t)`: smoothstep über `onset`, Plateau 1,0 über `peak`, linearer Abfall über `duration` |
| Kater | `down_level(t)`: startet nach dem Rausch, Anstieg auf 1 über 25 % der Kater-Dauer, linearer Abfall |
| Kater-Dauer | `comedown × (1 + Toleranz)`, **gedeckelt auf 120 s** (§6: „Kater ≤ 2 min real") |
| Effektvektor | `Σ level × fx × scale + Σ down × down_fx` (+ Mischrausch), dann hart geklemmt |
| Klemmen | `speed ±0,15` · `spread [−0,30, +0,50]` · `fov [−5, +8]` · `sat [−0,10, +0,02]` · `contrast [−0,08, +0,05]` · `vignette [0, 0,45]` · `sway [0, 0,60]` · `pain [0, 1]` |
| Toleranz | je Klasse `+0,2` pro Dosis (max. `0,6`), `−0,1` je Spielstunde; Wirkung × (1 − Toleranz), min. 40 % |
| Mischrausch | ≥ 3 **verschiedene** aktive Substanzen (Level > 0,1): `spread +0,20`, `sway +0,30`, `stamina_regen −0,30`, Hinweis „Mischrausch — Kopf schwirrt" |
| Speed bei wenig HP | bei Einnahme mit HP < 25 einmalig −5 HP, nie unter 1 HP |
| Überdosis | gibt es nicht |

**Lesart der Toleranz:** zustandsbasiert — jede Dosis hebt die Klassentoleranz um 0,2 (bis 0,6), die
Spielzeit senkt sie um 0,1 pro Stunde. Die volle Toleranz ist damit nach 6 Spielstunden abgebaut
(„innerhalb von 6 Spielstunden" aus §3.5). Wirkung und Kater-Dauer einer Dosis richten sich nach der
Toleranz **bei der Einnahme** (vor dieser Dosis): erstes Bier ×1,0, zweites ×0,8, drittes ×0,6,
viertes ×0,4.

**Verbraucher der Schlüssel:**

| Schlüssel | Verbraucher |
|---|---|
| `speed` | `BodySystem.speed_factor() × (1 + speed)` → `PlayerController` |
| `stamina_regen` | `BodySystem.force_tick`: Regen × `max(0, 1 + stamina_regen)` |
| `stamina_cost` | `BodySystem.spend()`: Kosten × `max(0, 1 + stamina_cost)` (Sprint, Sprung, Tritt, Mantle) |
| `pain` | `BodySystem.relief` (Verletzungs-Mali × (1 − 0,7 × relief)) |
| `spread` | `BodySystem.spread_factor()` → `WeaponSystem` |
| `melee` | `BodySystem.intox_melee` → Tritt-Impuls und `on_kicked`-Schaden |
| `aggro` | `Game.crime_aggro` → `Game.add_crime(amount × (1 + aggro))`, gedeckelt auf ×2 |
| `social` | `POIService._price_factor() × clamp(1 − 0,5 × social, 0,75, 1,10)` |
| `sway` | `Game.get_shake_offset` (Sinus, auch ohne Trauma) |
| `fov` | `PlayerController._fov_target` |
| `sat` / `contrast` | `DayNight.fx_sat`/`fx_contrast` → `Environment`-Adjustment |
| `vignette` | `modulate.a` der vorhandenen Vignette-`TextureRect` (1 + Offset) |

## 5. Bezug, Vorrat, Zurücksetzen

- **Retail-Kanal** (Bier, Korn, Koffein, Beruhigung, Tabak): POI-Button „kaufen & sofort konsumieren"
  (`IntoxSystem.buy_and_take`). Das bestehende Sternburg-Angebot (`_shop_item`, +10 HP) ist jetzt
  zusätzlich eine Dosis `alk_bier` — Button-Text unverändert (Vertrag aus `phase71_test`).
- **Fence-Kanal** (aktuell Speed, Pille): nur an Hehler-Spots mit `underground = true` oder Fraktion `klan`
  (`FenceLib.sells_drugs`: Untergrund Friedrichshain, Klan-Treff Neukölln, Späti-Bar Wedding).
  Kauf legt auf **Vorrat**; Einwerfen im Hehler-Menü oder per **`I`**
  (`take_next()`, Katalog-Reihenfolge). Der Vorrat steht in der HUD-Statuszeile.
- **Festnahme** (`arrest_respawn`): nur Vorrat/Dosen mit `confiscate_on_arrest = true` werden entfernt;
  andere Policy-Dimensionen (`use_illegal`, Erwerbskanäle) sind davon unabhängig.
- **Tod/Respawn** (`_respawn`): Rausch und Kater weg, Vorrat bleibt.
- **Bett**: `sleep_off()` — Rausch weg; die 6 Spielstunden bauen die Toleranz von selbst ab.
- Signal `dose_taken(id)` für die Verdachtslogik; `HeatService` ermittelt die Regel selbst über
  `IntoxLib.is_use_illegal(id)` statt ein mehrdeutiges Legalitäts-Bool weiterzureichen.

## 6. Präsentation innerhalb des iGPU-Gesetzes

| Effekt | Umsetzung | Mehrkosten |
|---|---|---|
| FOV | Offset auf `_fov_target` | 0 |
| Sway/Rollen | additiv in `Game.get_shake_offset` (Sinus, keine Allokation) | 0 |
| Farbe | `DayNight.fx_sat`/`fx_contrast` im vorhandenen Adjustment (2 Hz) | 0 |
| Vignette | `modulate.a` der vorhandenen Vignette | 0 |
| Tönung | ein `ColorRect` in der Vignette-Ebene, nur bei Rausch sichtbar; Klassenfarbe, Alpha = 0,10 × Σ Rausch-Level (max. 0,22) | 1 Draw Call |
| Audio | `heartbeat` (ab Stimulans-/Party-Level 0,15; Intervall 1,1 → 0,55 s), `tinnitus` (Mischrausch oder Vignette ≥ 0,2; alle 9 s), `breath` (Sedativ-Level > 0,15 alle 3,4 s; im Kater alle 2,2 s) | 0 GPU |

**Deckel 1,099 / 1,199:** Die Tests `phase35`/`phase45` prüfen `adjustment_saturation > 1.1` bzw.
`adjustment_contrast > 1.2`. Die Properties sind 32-Bit-Floats, `float32(1.1)` ist aber größer als das
double-Literal `1.1` — bei exakt 1,10 würde der Vergleich fehlschlagen. `DayNight` deckelt deshalb auf
1,099/1,199.

## 7. Persistenz

`Game.save_game`/`load_game`: Block `phase69` = `{"intox": {doses, tolerance, stock, hours}}`
(`SAVE_VERSION` bleibt 1). Alte Spielstände laden nüchtern. Ungültige Einträge (unbekannte Substanz,
negative Zeit, Toleranz außerhalb [0, 0,6], negativer Vorrat) werden beim Laden verworfen.

## 8. Tests & Verträge

`tests/phase69_test.gd` (15 Checks, Slice `g`): `setup`, `catalog`, `curve`, `effects`, `tolerance`,
`system`, `time`, `body`, `world`, `poi`, `fence`, `busted`, `respawn`, `audio`, `save`. Jeder Check
markiert sich am Ende; `_finish` bricht ab, wenn einer fehlt.

Verträge mit bestehenden Tests:

- `phase71_test`: Späti-Button „Sternburg Export (0,5 l) — € 2  (+10 HP)" bleibt (jetzt mit Rausch).
- `phase9_test`: Shop-Kauf (Sternburg: +10 HP, −€ 2) unverändert.
- `phase38_test`/`phase40_test`/`phase61_test`: `SoundLib.IDS` hat jetzt 25 statt 22 Clips.
- `phase35_test`/`phase45_test`: Adjustment bleibt unter 1,1/1,2 — auch bei 6× Pille oder 6× Speed.
- `phase68_test`: `arrest_respawn`/`reset` setzen zusätzlich die Rausch-Skalare zurück.
- `phase27`/`phase30`: Widerstand gegen die Festnahme nutzt `Game.raise_heat_to` (Zielwert, kein
  Rausch-Faktor) — Heat identisch wie vorher.

Der Test schreibt keinen Spielstand mit aktivem Rausch (Bett-Check speichert nüchtern), damit
Folgetests im selben Slice keine Dosis aus dem Save laden.

## 9. Grenzen / offen

- **Kein Verdachts-Modell:** „Verdacht ↑ (auffällig)" aus §5 braucht den HeatService (Phase 74); das
  Signal `dose_taken` ist der Andockpunkt.
- **Kein HP-kritischer Herzschlag:** §3.4 nennt „Kritisch (HP ≤ 20): Herzschlag, Vignette +,
  Sättigung −0,04" — das ist ein offener Punkt aus Phase 68, nicht Teil dieser Phase. Der
  Rausch-Herzschlag hängt nur am Stimulanz-/Party-Level.
- **Keine KiezFon-Anzeige:** Rausch steht in der Statuszeile des `BodySystem`; der Kiez-Tab (Ruf,
  Inventar, Look, Zustand) kommt mit Phase 76.
- **Stapelung derselben Substanz** addiert sich (6× Bier ⇒ alle Klemmen greifen). Ein „nüchtern
  werden"-Button gibt es nicht — Zeit, Bett, Tod oder Verhaftung.
- **Balance erster Wurf:** Dauer/Kater-Längen stammen aus §3.5; das Feel gehört dem Nutzer.

## 10. CI-Läufe

| Run | Commit | Ergebnis | Ursache |
|---|---|---|---|
| 47888129285 | `dfa3f93` | rot | Parse-Error im Test: `float.is_equal_approx()` gibt es in Godot 4.7 nicht (nur `Color`/`Vector` haben die Methode; sonst global `is_equal_approx(a, b)`) |
| 47889322735 | `128db3d` | rot | Zwei falsche Test-Erwartungen: Tönungs-Alpha gegen die Klassenfarbe (Alpha 1,0) verglichen; Statuszeile zeigt nach dem Respawn den behaltenen Vorrat |
| 47890084643 | `e67ec81` | **grün** | alle Slices + Audit + Perf-Probe |

Lokal gab es in dieser Umgebung kein Godot-Binary — `gdparse` prüft nur die Syntax, nicht den
Analyzer (Typ-/Member-Fehler wie `float.is_equal_approx` sieht erst der CI-Lauf).

### Nachträgliches Inkrement — Tabak (noch nicht CI-verifiziert)

Der Arbeitsbaum ergänzt `tabak` als siebten Katalogeintrag, verkauft eine Schachtel Zigaretten
am Späti und routet die Einnahme auf den nicht-loopenden Upper-Body-Clip `consume_smoke`.
Die Policy markiert Tabak als nicht strafbare Einnahme, Retail-Erwerb und nicht
beschlagnahmbar; die Kurvenwerte sind abstrahierte Spielwerte, keine medizinische Aussage.
Das aktuelle Folgeinkrement ersetzt das alte Sammel-Bool durch `use_illegal`,
`purchase_channels` und `confiscate_on_arrest`. `phase69_test` prüft die unabhängige Policy,
Retail-/Fence-Routen und dass nicht beschlagnahmbare Vorräte eine Festnahme überstehen;
`phase88_test` prüft Clip-/Zuordnungsintegrität. Generator-Check, `gdparse` und
`git diff --check` liefen lokal erfolgreich. Godot-Analyzer und Headless-Lauf bleiben
CI-Gates. Cannabis, Kokain und Ecstasy sind bewusst noch nicht ergänzt; für Cannabis ist die
Policy erst nach konkreter Quellenprüfung festzulegen.
