# Phase 73 — Loot-System (Raster-Inventar, Behälter, Leichen-Beute)

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.2 (Beute & Hehlerei) · Test: `tests/phase73_test.gd`

| Phase | Inhalt | CI |
|---|---|---|
| 68 | Körper & Ausdauer | grün (Run 47820520545) |
| 70 | Klamotten | grün (Run 47828305677) |
| 71 | Fraktionen & Kiez-Ruf | grün (Run 47844347815, `fbcc193`) |
| 72 | Beute & Hehlerei | grün (Run 47852688186, `19d4283`) |
| 73 | Loot-System | grün (Run 47879953014, `b8471b9`) |

**Zur Nummerierung:** Die §9-AP-Tabelle des Architektur-Dokuments führte „73 — Fahndung & Abtauchen"
(AP 6) und kannte kein Loot-System. Diese Phase ist die räumliche Erweiterung von Phase 72
(§3.2) und trägt im Code die Nummer 73 (`phase73_test`, Save-Block `phase73`); „Fahndung &
Abtauchen" ist zusammen mit den Verstecken als **Phase 74** umgesetzt.

## 1. Ziel

Beute wird räumlich und sichtbar: Kisten, Regale, Spinde, Kühlschränke, Tresore, Müllcontainer
und Leichen haben einen **Inhalt, den man erst suchen muss**. Das Inventar ist ein **Raster**
(Taschen 6 × 4 Zellen + Rucksack-Slot), in dem jedes Stück Platz belegt, gedreht und gestapelt
werden kann. Zerstörbare Kisten geben ihren Inhalt frei, wenn man sie zerschießt.

Leitplanken: keine externe Abhängigkeit, `SAVE_VERSION` bleibt 1, bestehende Tests bleiben grün
(kein Vertrag angepasst — siehe §10), iGPU-Budget unverändert (Container = 1 Mesh + 1 Collider,
kein Tick), Menü-Tick nur bei Änderung.

Muster (nur Ideen, eigener Code): DayZ (feste Rastergrößen, Rotation, kein Überlappen),
Tarkov (Inhalt erst nach dem Suchen sichtbar), ARC Raiders / Extractioncraft (Loot-Respawn
nach Tagen, Beutel am Boden).

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/loot/loot_lib.gd` (neu) | Reine Daten/Mathe: 28 Items, 3 Rucksäcke, 14 Container, Loot-Tabellen, Orts-Zusätze, Leichen-/Zerstörungs-Beute, Würfel |
| `scripts/loot/grid_inventory.gd` (neu) | `GridInventory` (RefCounted): Stapel, `fits`/`find_space`, `add`/`remove`, `move`/`rotate`, `transfer`/`transfer_auto`/`transfer_at` (mit `max_count`), Suche, Persistenz |
| `scripts/loot/loot_container.gd` (neu) | `LootContainer` (StaticBody3D, Layer 32, Gruppe `loot_container`): Regal, Schrank, Spind, Kühlschrank, Tresor, Beutel |
| `scripts/loot/loot_crate.gd` (neu) | `LootCrate` (extends `Destructible`, Layer 1\|32, Gruppe `loot_crate`): feste, zerstörbare Kiste/Fass/Palette |
| `scripts/loot/corpse_loot_point.gd` (neu) | `CorpseLootPoint` (Layer 32, Gruppe `corpse_loot`): E-Punkt an einer NPC-Leiche |
| `scripts/loot/loot_system.gd` (neu) | Dünner Knoten (Gruppe `loot_system`, 4-Hz-Tick): Zustand pro Container-ID, `populate`, Beutel, Erneuerung, Save-Block |
| `scripts/ui/loot_grid_view.gd` (neu) | `LootGridView` (Control, `_draw`): Raster-Zeichnung, Drag & Drop, Drehen, Signale |
| `scripts/ui/loot_menu.gd` (neu) | `LootMenu` (CanvasLayer 13): Behälter links, Taschen/Rucksack rechts, Suche, Alles nehmen, Ablegen, Benutzen |
| `scripts/core/game.gd` | Raster über `components` (`loot_sync`/`loot_commit`/`add_item`/`loot_take`/`equip_backpack`), Save-Block `phase73`, Start-Inventar |
| `scripts/core/skin_lib.gd` | `get_loot_skin(name, target_w)` — KayKit-Modell einheitlich skaliert, Unterkante y = 0 |
| `scripts/destruction/destructible.gd` | `add_decoration(…, keep_material)`; Einsturz-Beute aus Phase 72 entfällt für `loot_kind`-Kisten |
| `scripts/npc/npc_dummy.gd` | `loot`, `_roll_loot`, `_attach_loot_point`, `loot_corpse`, `commit_loot`, `_sync_loot_point`; `respawn()` leert |
| `scripts/world/berlin_poi.gd` | 4 neue Typen, 6 neue POIs (45 gesamt, 17 Typen) |
| `scripts/world/chunk_generator.gd` | `GEN_VERSION` 5 → 6 (neue POIs räumen Chunk-Flächen frei, Layout-Seed stabil) |
| `scripts/world/poi_builder.gd` | Meta `loot_spots` je Innenraum (2–8 Spots), 4 neue Innenräume (Lagerhalle, Schrotthandel, Tankstelle, Apotheke) |
| `scripts/world/poi_manager.gd` | `_spawn_loot(p)` beim Aktivieren des Innenraums |
| `scripts/world/world_streamer.gd` | `_spawn_interior(key, door, zone)`: 1–2 Container an der Rückwand, Ort je Zone |
| `scripts/world/world.gd` | `LootSystem` als Kindknoten |
| `scripts/world/poi_service.gd`, `poi_service_point.gd`, `goods_lib.gd` | Service der neuen Typen (Einkaufen/Raub/Info), Hinweistexte, Raub-Beute |
| `assets/models/loot/` (neu) | 68 GLBs (3,94 MB), KayKit CC0 — `CREDITS.md`; seit 2026-12-07: 37 GLBs (1,93 MB) nach Audit-Bereinigung |
| `assets/ui/loot_icons/` (neu) | 39 WebP-Icons (96 × 96), game-icons.net CC BY 3.0 — `CREDITS.md` |
| `tests/phase73_test.gd/.tscn` (neu) | 13 Checks, Slice `g` |

## 3. Datenmodell (`LootLib`)

**Items (28):** je `w × h` Zellen, Stapelgröße, Suchzeit, Kategorie (Farbe im Raster).

| Kategorie | IDs |
|---|---|
| Werkbank-Teil (9) | `scrap_metal` 1×1 · `spring` 1×1 · `gear` 1×1 · `electronics` 1×1 · `fuel_tank` 2×1 · `chain` 1×2 · `barrel_scrap` 2×2 · `lens` 1×1 · `cell` 1×1 |
| Hehler-Ware (5) | `copper` 1×1 · `car_parts` 2×2 · `cigarettes` 1×1 · `meds` 1×1 · `jewelry` 1×1 |
| Verbrauchsgüter (6) | `bandage` · `painkiller` · `canned_food` · `chocolate` · `ammo_pack` (je 1×1) · `armor_vest` 2×3 |
| Waffen (4) | `weapon_pistol` 2×1 · `weapon_mp` 3×2 · `weapon_pump` 4×1 · `weapon_ak` 4×2 |
| Rucksäcke (3) | `bp_sport` 2×2 · `bp_kiez` 2×2 · `bp_trek` 3×3 |
| Bargeld (1) | `cash` 1×1 (Stapel 9999) — wird beim Nehmen sofort zu `Game.money` |

Die 9 Werkbank-Komponenten und die 7 Waren aus Phase 72 behalten ihre IDs: `Game.components`
bleibt die **Stückzahl-Wahrheit** (Werkbank, Hehler, Raub, Tests), das Raster ist die
räumliche Schicht darüber.

**Rucksäcke im Slot:** `bp_sport` 3 × 2 Zellen (+0 Traglast) · `bp_kiez` 4 × 3 (+2) ·
`bp_trek` 5 × 4 (+4).

**Container (14):** `crate` 5×4 · `crate_small` 3×3 · `barrel` 3×3 · `pallet` 5×4 (diese vier
`solid` = zerstörbar) · `shelf` 6×4 · `cabinet` 4×4 · `locker` 3×6 · `fridge` 4×6 ·
`toolbox` 4×2 · `dumpster` 6×4 · `safe` 3×3 · `medbox` 3×2 · `bag` 6×6 · `corpse` 5×4.
Jeder Typ hat Modell (oder prozedurale Box), Zielbreite, Collider-Größe und Material.
Der Beutel ist bewusst größer als die größte Kiste (5×4): er muss deren Inhalt **plus**
Zerstörungs-Bonus fassen, sonst ginge Beute beim Aufreißen verloren.

**Tabellen:** je Containertyp `rolls = [min, max]` unabhängige Würfe aus einem gewichteten Pool
(`[id, Gewicht, min, max]`). `LOC_EXTRA` (15 Orte: polizei, klinik, apotheke, laden, gastro,
lager, tankstelle, schrott, baustelle, waffen, altbau, platte, industrie, bahnhof, buero)
ergänzt typgebundene Einträge (z. B. Kfz-Teile nur in Lagerhalle/Tankstelle/Schrott/Industrie).
`roll_container(ctype, loc, rng, tier)`: Tier 2 = 25 % mehr Würfe und seltene Einträge
(Gewicht ≤ 2) um 50 % angehoben. `roll_corpse(kind, rng)` (civ/cop/klan/neo/links) und
`roll_destruction(kind, rng)` (crate/barrel/pallet) sind eigenständig.

**Orts- und Stufen-Zuordnung:** `loc_for_type(poi_type)` (Default „buero"),
`tier_for_type(poi_type)` = 2 für Polizei, Waffenladen, Flughafen, Lagerhalle, Schrotthandel.

## 4. Raster (`GridInventory`)

Stapel `{id, count, x, y, rot, seen}`; 90°-Rotation tauscht Breite/Höhe. Alle Operationen
sind O(#Stapel), es gibt keine Frame-Arbeit.

- **Packen:** `add` füllt zuerst gleiche *gesehene* Stapel, legt dann neue an und liefert die
  tatsächlich aufgenommene Stückzahl. `auto_pack` packt dicht (große Teile zuerst) und
  verwirft die alte Anordnung, wenn nicht alles passt.
- **Bewegen:** `move`/`rotate` innerhalb des Rasters, `transfer` (Zielzelle), `transfer_at`
  (exakte Controller-Zielzelle ohne stilles Auto-Packen) und `transfer_auto` (erster freier Platz)
  zwischen Rastern; `max_count` begrenzt die Stückzahl
  (Traglast im Menü), der Rest bleibt im Quellstapel.
- **Suche:** `from_counts(counts, seen = false)` legt verdeckte Stapel an, `reveal_next`
  liefert die Suchzeit des nächsten Stapels, `reveal_all` deckt alles auf.
- **Persistenz:** `to_dict`/`from_dict` (ungültige Lagen werden neu gepackt),
  `apply_layout` übernimmt eine gespeicherte Anordnung für gleiche Stapel.

## 5. Game-Verträge

- **Taschen 6 × 4 Zellen** (immer vorhanden) + Rucksack-Raster im Slot. Start-Inventar
  (12 Schrott, 6 Federn, 4 Zahnräder, 5 Elektronik, 1 Kanister, 1 Kette, 2 Rohre/Fässer,
  2 Linsen, 4 Zellen) belegt 19 Zellen. Die Traglast (12 Stück Waren + Kleidung + Rucksack)
  bleibt die zweite, unabhängige Grenze.
- **`add_item(id, amount)`** bucht Bargeld direkt auf `Game.money`, deckelt Waren auf
  `carry_free()` und gibt die aufgenommene Stückzahl zurück. Was nicht ins Raster passt, bleibt
  als Stückzahl „lose" daneben (`loot_left`/`loot_overflow`) — **kein Verlust**; das Menü zeigt
  „ÜBERLADEN" und legt Lose auf Wunsch als Beutel ab.
- **`loot_sync(force)`** baut das Raster aus `components` neu auf, solange die Stückzahlen
  stimmen, bleibt eine manuelle Sortierung erhalten. **`loot_commit()`** schreibt das Raster
  zurück. **`loot_take(id, n)`** nimmt aus Rucksack, Taschen und Losen und lässt Lose in
  frei gewordene Zellen nachrücken (`_loot_settle`).
- **Bearbeitungsmodus (`loot_begin_edit`/`loot_end_edit`):** Während das Menü offen ist, wird
  das Raster direkt verändert (Drag & Drop, „Alles nehmen"). In dieser Zeit darf ein
  ungezwungenes `loot_sync()` **nicht** neu aufbauen — der Vergleich „Raster = Stückzahlen"
  wäre mitten in der Verschiebung falsch und würde die Beute verwerfen. Jede Menü-Aktion endet
  mit `loot_commit()`; `close()`/Esc beenden den Modus. `loot_sync(true)` (force) gewinnt immer,
  `loot_commit()` bei `_loot_dirty` ebenfalls (externe Stückzahl-Änderung schlägt Raster).
- **`equip_backpack`/`unequip_backpack`** mit Rollback, wenn der Rucksack nicht ins Raster passt.
- **`add_good`** (Phase 72) liefert weiterhin die traglastgedeckelte Stückzahl; der tote
  Hinweis-Zweig „Rucksack voll — Platz im Raster schaffen" entfiel, weil nichts mehr verloren geht.
- **Save-Block `phase73`:** `{backpack, pockets, pack, containers}`; `save_game()` schreibt,
  `load_game()` liest ihn, ein leerer Block überschreibt nichts. `SAVE_VERSION` bleibt 1.

## 6. `LootSystem`

- **Zustand pro Container-ID** `{items, seen, day, gone, ctype}`; der Würfel hängt nur an der
  ID (`hash(id) ^ WORLD_SEED`) → gleiche ID = gleiche Beute, auch nach Innenraum-Abbau.
- **`populate(spots, parent, base_id, loc, tier)`** setzt `LootCrate` (solid) bzw.
  `LootContainer` an die Spots `{type, pos, rot}` und überspringt als „weg" markierte Kisten.
- **`crate_destroyed`** markiert die Kiste als weg und legt Inhalt + Zerstörungs-Bonus als
  Beutel aus (`spill`, max. 16 Beutel, der älteste fällt weg). Leere Beutel verschwinden.
  Passt nicht alles in einen Beutel (6 × 6), legt `spill` den Rest in einen zweiten daneben —
  Beute geht nie verloren.
- **`open_container`/`open_corpse`** öffnen das Menü; `commit_container`/`commit_corpse`
  schreiben zurück.
- **Erneuerung:** alle 4 s geprüft, Container älter als 3 Spieltage werden neu gewürfelt
  (`respawn_all()` für Tests/Debug). Beutel sind flüchtig und werden beim Laden verworfen.
- **Tick 4 Hz**, keine Per-Frame-Arbeit; Container haben keinen Tick.

## 7. Menü (`LootMenu` + `LootGridView`)

Links der Behälter (Kiste, Regal, Leiche, Beutel), rechts Taschen und Rucksack. Gekoppelt an
`Game.travel_menu_active` (Esc schließt über `Game`), Aufbau nur bei Öffnung/Klick.

- **Suchen:** verdeckte Stapel werden nacheinander aufgedeckt; „Alles nehmen" ist gesperrt,
  solange etwas verdeckt ist.
- **Nehmen:** Linksklick/Rechtsklick verschiebt einen Stapel (erst Taschen, dann Rucksack),
  Drag & Drop legt ihn an eine Zelle. **Waren sind auf die Traglast gedeckelt** (Phase-72-Regel:
  „Über der Traglast keine Aufnahme") — bei voller Last bleibt die Ware im Behälter, ein
  Hinweis erscheint.
- **Ablegen:** markierten Stapel oder alle Losen als Beutel vor dem Spieler ablegen.
- **Benutzen (Rechtsklick, Spieler-Seite):** Verband/Schmerzmittel (`BodySystem`), Konserve/
  Schokolade (+20/+10 HP), Munitionspack (Magazin füllen), Schutzweste (Rüstung 100), Waffe
  ausrüsten, Rucksack anlegen.
- **Bargeld** wird bei jeder Raster-Änderung aus dem Raster entfernt und `Game.money` gutgeschrieben.
- **Controller-Bedienung:** D-Pad wählt Stapel bzw. wechselt zwischen Behälter, Taschen und Rucksack;
  A verschiebt automatisch, Y startet beim Behälter-Stapel den mausfreien Zielzellenmodus (D-Pad
  bewegt, A legt exakt ab, X/R dreht die Vorschau, B bricht den Modus ab) und benutzt Items auf
  der Spielerseite. Loot-Hinweise verwenden die aktuellen Joypad-Bindungen der Aktionen und
  aktualisieren sich nach Rebinding. Maus-Drag-and-drop bleibt unverändert.
  `GridInventory.transfer_at` lehnt blockierte Zellen ab, statt wie automatisches Transfer-
  Packen an eine andere Position auszuweichen. Phase 73 prüft Modellkoordinaten, Prompt-Update
  und den Controllerpfad headless; reale Geräte-
  und Usability-Abnahme bleibt separat offen.

## 8. Andockpunkte

- **POI-Innenräume:** `POIBuilder.build_interior` setzt `loot_spots` (2–8 je Typ, 193 Spots
  über 45 POIs), `POIManager._spawn_loot` bestückt sie beim Aktivieren. Neue Innenräume:
  Lagerhalle (Paletten, Kisten, Fässer, Regale, Werkzeugkiste), Schrotthandel, Tankstelle,
  Apotheke.
- **Gebäude-Innenräume (`WorldStreamer`):** 1–2 Container an der Rückwand, stabil pro Tür-
  Schlüssel, Ort nach Zone (Altbau/Plattenbau/Industrie, sonst Büro).
- **Leichen:** `NpcDummy.die()` würfelt einmalig Beute nach Art (Polizei/Fraktion/Zivilist) und
  hängt einen Layer-32-E-Punkt an, der dem Rumpf folgt (4 Hz). `respawn()` leert Beute und
  E-Punkt. Die Leiche selbst hat keine Kollision mehr.
- **Zerstörung:** `LootCrate.collapse()` → Inhalt + Bonus als Beutel; die Phase-72-Einsturzbeute
  (2 Kupfer + 2 Schrott) entfällt für Loot-Kisten.
- **Neue POIs:** `lager_obsch` (976, 874) · `lager_wittenau` (−944, −618) ·
  `schrott_lichtenberg` (700, −110) · `tankstelle_neukoelln` (300, 724) ·
  `tankstelle_spandau` (−1214, −214) · `apotheke_kotti` (80, 346). Service: Apotheke
  (Placebo 6 €, Verbandszeug 8 €, Schmerzmittel 12 €, Kasse knacken), Tankstelle (Kaltgetränk
  4 €, Snack 6 €, Verbandszeug 10 €, Kasse knacken), Lagerhalle/Schrotthandel nur Info.
  Raub-Beute: Apotheke 90 € + 2 Apothekenware, Tankstelle 150 € + 2 Zigaretten.

## 9. Assets & Lizenzen

- **`assets/models/loot/`** — 68 GLBs (3,94 MB), **KayKit, CC0** (Bezug über
  `WishsmithAI/wishsmith-pantry` mit SHA-256-Prüfung sowie `KayKit-Furniture-Bits-1.0` /
  `KayKit-Prototype-Bits-1.0`, zu self-contained GLBs gepackt). Details: `CREDITS.md`.
  *Nachtrag 2026-12-07: 31 GLBs ohne Code-Referenz entfernt (Audit „toter Speicher“),
  Bestand 37 GLBs / 1,93 MB — Liste in `assets/models/loot/CREDITS.md`.*
- **Normalisierung (36 Dateien):** Die Blender-exportierten KayKit-GLBs trugen an den
  Mesh-Knoten `OMI_physics_body`/`OMI_physics_shape` (+ `KHR_physics_rigid_bodies`,
  `KHR_implicit_shapes`). Godots `GLTFDocument` erzeugt für solche Knoten einen `StaticBody3D`
  **statt** der `MeshInstance3D` — das Modell wäre unsichtbar geblieben (im ersten CI-Lauf
  fiel das als „LootCrate: … Dekoration falsch" auf). Die Physik-Extensions wurden deshalb aus
  dem JSON-Chunk entfernt; Geometrie, Materialien und eingebettete PNGs (BIN-Chunk) sind
  unverändert. `tests/phase73_test.gd` prüft jetzt, dass jedes Containermodell wirklich lädt.
- **`assets/ui/loot_icons/`** — 39 Icons (96 × 96 WebP), **game-icons.net, CC BY 3.0**;
  Namensnennung je Icon in `CREDITS.md` (Pflicht). Beide Quellen sind in
  `THIRD_PARTY_NOTICES.md` eingetragen.

## 10. Tests & Verträge

`tests/phase73_test.gd` (13 Checks, Frames 20–150, lädt `world.tscn`): Assets/Katalog
(39 Icons, 28 Items, 14 Container, 3 Rucksäcke, jedes Containermodell lädt wirklich),
Raster-Logik (Stapel, Drehen, Transfer mit
`max_count`, Suche, Layout, Persistenz), Tabellen (Determinismus, Stufe 2, Orts-Zusätze,
Leiche, Zerstörung), Game-Verträge (Raster ↔ Stückzahlen, Rucksack, Überladung ohne Verlust,
Bargeld, Save-Block), Loot-Spots aller 17 POI-Typen (keine Wand-/Tür-/Tresen-Konflikte),
Container-Spawn (feste Kiste Layer 1\|32, Spind Layer 32, Beute stabil pro ID), Menü
(verdeckt → gesucht → Alles nehmen → Zustand geleert, Bargeld gebucht, Traglast gedeckelt),
zerstörte Kiste → Beutel + Erneuerung, Leichen-Beute, POI-Innenräume (Späti 2, Lagerhalle 8),
Gebäude-Innenräume (1–2 Container), Save-Roundtrip über den Gesamt-Save.

**Lauf-Schutz:** Jeder Check markiert sich am Ende selbst (`_mark(id)`); `_finish()` meldet
jeden Check, der sich nicht markiert hat, als Fehler (Laufzeitfehler werden so nicht als
„grün" verschluckt). Die Menü-Checks schließen zuerst ein noch offenes Menü (`_close_menu()`),
damit ein früher Fehlschlag nicht alle folgenden Checks stört.

**Bestehende Verträge:** unverändert. `phase72_test` (`add_good` liefert die traglastgedeckelte
Stückzahl, volle Traglast nimmt nichts auf) und `phase3_test` (Langlauf braucht 2 `barrel_scrap`,
Manipulator 2 Elektronik + 2 Federn + 3 Schrott + 2 Zellen) laufen mit dem neuen Start-Inventar
weiter. `phase9_test` (alle `BerlinPOI.Type`-Werte, Hülle/Interior/Spots) deckt die vier neuen
Typen über dieselben generischen Prüfungen ab.

## 11. Grenzen / offen

- **Kein lokaler Laufzeittest** — die Verdrahtung (Spawn, Menü, Zerstörung, Leiche, Save) war
  lokal nur per `gdparse`, Querverweis-Check und Python-Vorprüfung der Spots prüfbar; die
  Wahrheit ist der CI-Lauf. Der erste Lauf (47871951647, `9294a41`) war rot und deckte zwei
  echte Fehler auf (Loot-Menü verlor Beute, KayKit-Modelle luden ohne Mesh — siehe §5 und §9);
  nach den Korrekturen ist Run 47879953014 (`b8471b9`) grün.
- **Traglast im Menü** gilt für Waren (`GoodsLib`); Teile, Waffen, Medizin und Rucksäcke
  wiegen nichts. `add_component` (Belohnungen, Asservatenkammer) umgeht die Traglast wie bisher.
- **Versteck/Stash** gibt es seit Phase 74 (`PropertySystem.open_stash`) — „abgeben" heißt
  weiterhin Verkauf am Abgabeort, Ablegen als Beutel oder Einlagern im eigenen Versteck.
- **Leichen-Beute** ist einmalig pro Tod und wird nicht gespeichert (der Pool-NPC leert sie
  beim Respawn).
- **Gebäude-Innenräume:** die zweite Kiste (solid) steht an der Rückwand auf derselben
  X-Achse wie die dekorative Prop-Kiste; in sehr flachen Räumen kann sie diese berühren.
- **Balance** (Beutemengen, Suchzeiten, Preise) ist ein erster Wurf und nicht ausbalanciert.
