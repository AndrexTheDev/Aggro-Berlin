# Phase 77 — Klamottenläden (AP 9, Rest)

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.3 / §9 AP 9 · Test: `tests/phase77_test.gd` (Slice `i`)

| Phase | Inhalt | CI |
|---|---|---|
| 70 | Klamotten (Slots, Katalog, Sets, Kleiderschrank) | grün |
| 71 | Fraktionen & Kiez-Ruf (Preis-Faktor) | grün |
| 72/73 | Beute, Hehlerei, Loot-Spots | grün |
| 74–76 | Verstecke, Nahkampf, Integration | grün |
| 77 | Klamottenläden | diese Phase |

## 1. Ziel

Klamotten gab es bisher nur im Kleiderschrank des Verstecks (Kauf „heute noch“ ins Versteck)
und im KiezFon-Tab. Phase 77 macht daraus begehbare Orte: drei Läden mit eigenem POI-Typ,
Innenraum, Laden-Menü und Kasse. Leitplanken wie bisher: keine neue Abhängigkeit, kein neues
Asset, `SAVE_VERSION` bleibt 1, das Menü baut nur bei Öffnung/Klick neu.

Der Laden ist bewusst **kein** neues Regelsystem: Preise, Raub, Loot und Kartenmarker laufen
über die vorhandenen Pfade (`POIService._price`, `GoodsLib.loot_for`, `LootLib.loc_for_type`,
`BerlinPOI.color_for`). Neu ist nur der Ort.

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/world/berlin_poi.gd` | `Type.KLAMOTTEN` (18. Typ, am Enum-Ende), 3 Katalog-Einträge, `color_for`/`type_name`/`sign_mat` |
| `scripts/world/poi_builder.gd` | Boden „wood“, `_klamotten()` (Kasse, 2 Kleiderstangen, Umkleide, Spiegel, Neon), `_rack()` |
| `scripts/world/poi_service.gd` | `_clothes_buttons()`, `_piece_button()`, `_wear_piece()`, `_buy_piece()`, `_wear_set()`, `_buy_set()`, `_clothes_price()`, Hinweis beim Öffnen |
| `scripts/world/poi_service_point.gd` | Interaktions-Hinweis „[E] Klamottenladen — Klamotten kaufen / anprobieren“ |
| `scripts/player/clothing_system.gd` | `buy(piece_id, price = -1)` — Endpreis vom Aufrufer, `-1` = Katalogpreis |
| `scripts/loot/loot_lib.gd` | `loc_for_type(KLAMOTTEN) = „laden“`, Stufe 1 |
| `scripts/world/goods_lib.gd` | Raub-Beute: € 110 Bargeld, keine Hehler-Ware |
| `scripts/core/mat_lib.gd` | `poi_violet` (Schildband, Vorhang) |
| `scripts/world/chunk_generator.gd` | `GEN_VERSION` 6 → 7 (Platten-Cache neu, Layout-Seed stabil) |
| `scripts/core/game.gd` | Hinweis `klamotten` (einmalig) |
| `tests/phase77_test.gd` / `.tscn` (neu) | 13 Checks |
| `.github/workflows/headless-tests.yml` | Slice `i` |

## 3. Standorte

| ID | Name | Bezirk | Position | Größe |
|---|---|---|---|---|
| `klamotten_neukoelln` | Kiez-Klamotten Neukölln — Hoodies & Haltung | Neukölln | (384, 0, 716) | 10 × 4,5 × 8 |
| `klamotten_mitte` | Textilhaus Mitte — Anzug von der Stange | Mitte | (−112, 0, −52) | 10 × 4,5 × 8 |
| `klamotten_kreuzberg` | Secondhand Kreuzberg — Kapuze hoch, Blicke runter | Kreuzberg | (−112, 0, 384) | 10 × 4,5 × 8 |

Auswahlkriterien (mit dem Standort-Modell aus Phase 74 geprüft, vom Test noch einmal gegen
`WaterLib`, `Airfield`, `BerlinMap` und den Katalog nachgerechnet):

- Altbau-Chunk, nicht im Wasser (Spree/Kanal/Seen mit 10 m Puffer), abseits benannter Straßen,
  nicht in der Startbahn-/Helipad-Freihaltezone.
- Abstand ≥ 40 m zu anderen POIs (nächster: Bude Neukölln 51 m) und ≥ 60 m zu Landmarken
  (nächste: Checkpoint Charlie 76 m).
- `BerlinMap.district_name(pos)` stimmt mit dem Katalog-Bezirk überein (wichtig, weil
  `POIService._price_factor()` den Kiez-Ruf über genau dieses Feld zieht).

`GEN_VERSION` 7 invalidiert den Platten-Cache, damit die Chunk-Räumung (`BerlinPOI.blocks`)
die drei Flächen freihält; der Layout-Seed hängt nur an `MAP_VERSION` — die Welt bleibt.

## 4. Innenraum

Grundriss (Tür bei −Z, Koordinaten lokal, Größe 10 × 8):

- **Kasse** hinten rechts (2,5 / 2,4) mit ServicePoint davor (Layer 32).
- **Kleiderstange** an der Rückwand (2,6 m, entlang X) und an der linken Wand (1,6 m, entlang Z);
  hängende Teile in sechs Farben, alles in Material-Buckets gemergt (11 Meshes ≤ Budget 12).
- **Umkleide** vorne rechts: Trennwand, halb offener Vorhang (`poi_violet`), Spiegel (`glass`).
- **Loot-Spots** (3): Regal hinten links, Schrank an der linken Wand, Kiste rechts — dieselben
  Regeln wie in `phase73_test` (keine Wand, kein Türkorridor, kein Tresen, keine Überlappung).

## 5. Laden-Menü

`POIService._clothes_buttons()` hängt an den Standard-Menü-Kopf (Titel, Geld, Preis-Faktor-Zeile):

1. Look-Zeile + `ClothingSystem.status_line()` (Wärme, Beweglichkeit, Schutz, Auffälligkeit,
   Tarnung, Traglast).
2. **Sets** (6): vollständig → „Set „X“ anziehen“ (✓ am aktiven Set); unvollständig →
   „Set „X“ komplett — € N (fehlt: n)“ — kauft nur die fehlenden Stücke und zieht das Set an.
3. **Stücke je Slot** (23): angezogen → „✓“ (gesperrt), besessen → „— anziehen“ (gratis),
   sonst „— € N“ (gesperrt, wenn das Geld nicht reicht).
4. **Kasse knacken** wie in allen Läden (+€ 110, +Wanted).

Preise: `_clothes_price(base) = _price(base)` für `base > 0`, sonst 0. Damit greifen
Kiez-Ruf (dominante Fraktion im Bezirk), Business-Look (−5 %) und Rausch-Sympathie; Gratis-Stücke
(„Kapuze hoch“) bleiben gratis, weil `_price()` sonst mindestens 1 € verlangen würde.

`ClothingSystem.buy(piece_id, price = -1)` bleibt die einzige Kauf-Wahrheit: es prüft Besitz,
zieht das Geld ab, legt das Stück in `owned` und zieht es an. Der Kleiderschrank ruft weiter
`buy(piece_id)` mit Katalogpreis auf.

## 6. Tests & Verträge

`tests/phase77_test.gd` (13 Checks, eigener CI-Slice `i`):

| Check | Inhalt |
|---|---|
| `setup` | Welt lädt, Spieler/Garderobe/POI-Service/Fraktionen vorhanden, Spielstand gelöscht |
| `type` | Enum hat 18 Typen, Name, Schildmaterial, eigene Kartenfarbe, Loot-Profil „laden“ |
| `catalog` | 3 Läden, IDs eindeutig, Bezirk = Karte, `blocks()`, kein Wasser, keine Startbahn, Abstände, `GEN_VERSION ≥ 7` |
| `shell` | 5 Collider, Namensschild, violettes Schildband |
| `interior` | ServicePoint (Layer 32, Hinweis), ≥ 2 Life-Spots, Möbel-AABBs in der Hülle, ≤ 12 Meshes, Loot-Spots nach phase73-Regeln |
| `menu` | 23 Stück-Buttons, 6 Set-Buttons, Kasse, Schließen; Hinweis genau einmal; Menü schließt |
| `buy` | Lederjacke: Preis = `_price(160)`, Geldabbuchung, `owned`/`equipped`, „✓“; anziehen gratis; ohne Geld gesperrt und wirkungslos |
| `prices` | Kiez-Ruf −70 / 0 / +70 → Mantel teurer / 220 / billiger; Button-Preis = unabhängig berechneter Faktor |
| `sets` | Business-Set komplett kaufen (€ 365), angezogen, 5 % Rabatt; ohne Geld gesperrt |
| `wardrobe` | `buy()`-API: Katalogpreis, Doppelkauf, Gratis-Stück, unvollständiges Set, Save/Load |
| `map` | Laden in 10 m entdeckt, Vollkarten-Hover zeigt den Namen |
| `rob` | `loot_for` = € 110 ohne Ware; Raub gibt Geld + Wanted, Menü schließt |
| `perf` | 20 Frames Leerlauf: keine Menü-Änderung, kein Rebuild |

Angepasste Verträge: `tests/phase73_test.gd` zählt POI-Typen jetzt über
`BerlinPOI.Type.size()` statt 17; `tests/phase9_test.gd` prüft weiterhin „jeder Enum-Typ hat
einen POI“ (jetzt 18).

## 7. Grenzen / offen

- Kein Sortiment je Laden (alle drei führen den vollen Katalog) — eine Einschränkung auf
  Bezirks-Stile wäre denkbar, würde aber die Set-Buttons und die Tests komplizierter machen.
- Keine Anprobe-Mechanik; Kauf = Anziehen (wie im Kleiderschrank).
- Klamotten sind keine Hehler-Ware (Raub bringt nur Bargeld).
- KiezFon und Karte zeigen die Läden über die vorhandenen POI-Marker (violett); die Kartenlegende
  listet weiterhin nur die acht Haupttypen.
