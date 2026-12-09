# Phase 74 — Immobilien als Verstecke + Fahndung & Abtauchen

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.7 (Verstecke) und §3.8 (Fahndung) ·
Test: `tests/phase74_test.gd` (Slice `g`)

| Phase | Inhalt | CI |
|---|---|---|
| 68 | Körper & Ausdauer | grün |
| 69 | Rausch & Kater | grün (Run 47890084643, `e67ec81`) |
| 70 | Klamotten | grün |
| 71 | Fraktionen & Kiez-Ruf | grün |
| 72 | Beute & Hehlerei | grün |
| 73 | Loot-System | grün (Run 47879953014, `b8471b9`) |
| 74 | Verstecke + Fahndung | diese Phase |

**Zur Nummerierung:** Die §9-AP-Tabelle führte „73 — Fahndung & Abtauchen" (AP 6) und
„74 — Immobilien als Verstecke" (AP 7). Code-73 ist bereits das Loot-System. Beide Pakete gehören
inhaltlich zusammen (das Versteck ist der Ort, an dem die Fahndung abklingt) und werden deshalb
gemeinsam als **Phase 74** umgesetzt: `phase74_test`, Save-Block `phase74`. Offen bleiben
**Phase 75 — Nahkampf & Gewalt-Balance** und **Phase 76 — Integration & Politur**.

## 1. Ziel

1. **Jede gekaufte Immobilie ist ein Versteck.** Bisher war nur `safehouse_id` möbliert (ein
   Interior). Jetzt gibt es vier neue Objekte ohne Geschäftsmodell, drei Stufen (Stash
   20/40/80 Zellen, Abtauchen ×2/×3/×4), einen Stash und gestreamte Innenräume.
2. **Fahndung hängt an der Sichtlinie.** Solange ein Cop den Spieler sieht, sucht die Polizei
   nicht ins Leere: Cops laufen zur letzten bekannten Position (`lkp`), der Pool spawnt um sie,
   und ab 2★ stoppt der Abbau. Wer abtaucht und den Look wechselt, ist die Fahndung los.
3. **Täterbeschreibung + Verdacht.** Straftaten mit Zeugen hinterlassen eine Beschreibung
   (Look + Fahrzeug). Sieht ein Cop den Spieler später ohne laufende Fahndung, füllt sich ein
   Verdacht — gleicher Look 1,5 s, fremder Look deutlich langsamer. Der Kleiderschrank löscht sie.

Leitplanken: keine externe Abhängigkeit, `SAVE_VERSION` bleibt 1, bestehende Tests bleiben grün
(Verträge in §8), iGPU-Budget unverändert (Möbel = 1 Draw Call je Stück, HeatService 4 Hz mit
höchstens 5 Raycasts je Tick).

Muster (nur Ideen, eigener Code): GTA V — Wanted-Level hängt an der Sichtlinie, Cops suchen die
letzte bekannte Position, Kleider-/Fahrzeugwechsel senken die Wiedererkennung; GTA Online —
Apartments/Mansions mit Stash, Garage und Upgrades.

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/world/heat_lib.gd` (neu) | Reine Regeln: Sichtweite (60/40 m, Kegel 140°, Nah 8 m), Look-Ähnlichkeit, Fahrzeug-Faktor, Zeugen-Faktor, Verdachts-Rate, Texte |
| `scripts/world/heat_service.gd` (neu) | Dünner Knoten (Gruppe `heat_service`, 4 Hz): Sichtlinie, `lkp`, Beschreibung, Verdacht, Versteck, HUD-Text, Save |
| `scripts/world/property_lib.gd` | `Kind` um `BUDE, GARAGE, HAUS` erweitert (am Ende → alte Spielstände gültig), 4 Katalog-Einträge, Tier-/Stash-/Abtauch-/Schlaf-/Garage-Funktionen |
| `scripts/world/property_system.gd` | `_interiors` (id → Interior) mit Streaming 60/90 m, `_stash` (id → `GridInventory`), `open_stash`, `hideout_at`, 2 Stellplätze, Verkauf räumt ab |
| `scripts/world/safehouse_lib.gd` | `layout(p)` (Spots), `furniture(p)` (Möbel je Art), Upgrade `spind`, `STREAM_IN/OUT` |
| `scripts/world/safehouse_interior.gd` | Stash-Kiste + Möbel als GLB (SkinLib), Spots `bed/locker/stash/tv/wardrobe`, Kollision |
| `scripts/world/safehouse_spot.gd` | Spot `stash` (öffnet das Lager), Schlafdauer nach Art, Kleiderschrank löscht die Beschreibung |
| `scripts/core/skin_lib.gd` | `get_furniture_skin(name, target_w)` — Möbel-Cache getrennt vom Container-Cache |
| `scripts/core/game.gd` | Skalare `heat_seen/heat_lkp/heat_lkp_valid/heat_lkp_node/heat_hidden/heat_hide_factor`, `add_crime(amount, pos, kind)`, Decay-Gate, HUD-Zeile, Save-Block `phase74` |
| `scripts/npc/npc_ai.gd`, `npc_pool.gd` | Cops zielen ohne Sicht auf die `lkp` (Suchmodus statt Schuss ins Leere), Pool spawnt um die `lkp` |
| `scripts/npc/npc_dummy.gd`, `scripts/gore/gore.gd` | Straftaten mit Ort: `add_crime(25, pos, "kill")`, `add_crime(15, pos, "explosion")` |
| `scripts/world/berlin_poi.gd` | 4 neue POIs (49 gesamt) |
| `scripts/world/poi_builder.gd` | `_versteck()` — leerer Raum + „Zu verkaufen"-Schild, eine Kiste des Vormieters |
| `scripts/world/poi_manager.gd` | Verstecke ohne Personal/Kundschaft, keine Beute im eigenen Versteck |
| `scripts/world/poi_service.gd` | Menü zeigt Stash/Abtauchen/Schlaf, Garage inklusive bzw. nicht angeboten, `spind` |
| `scripts/loot/loot_system.gd`, `loot_crate.gd` | `open_grid` (Stash im Loot-Menü), `clear_poi` (Kauf entfernt die Kiste des Vormieters) |
| `scripts/world/world.gd` | `HeatService` als Kindknoten |
| `scripts/player/intox_lib.gd`, `intox_system.gd` | `CRIT_HP` (20) + HP-kritischer Herzschlag; `dose_taken` hängt am HeatService |
| `scripts/ui/kiez_phone.gd` | Rausch/Kater/Vorrat im Kiez-Tab |
| `scripts/world/world_streamer.gd` | Deko-Kiste im Gebäude-Innenraum nach vorne rechts (kollidiert nicht mehr mit der zweiten Loot-Kiste) |
| `tests/phase74_test.gd/.tscn` (neu) | 16 Checks, Slice `g` |
| `tests/phase22_test.gd` | Katalog 8 → 12 |

## 3. Katalog & Stufen (`PropertyLib`)

| id | Name | Art | Bezirk | Preis | Wochenrate | Stash | Abtauchen | Schlaf |
|---|---|---|---|---|---|---|---|---|
| `prop_bude_neukoelln` | Hinterhof-Bude | BUDE | Neukölln | € 7.500 | 0 | 20 (5 × 4) | ×2 | 3 h |
| `prop_garage_kreuzberg` | Garage am Landwehrkanal | GARAGE | Kreuzberg | € 12.000 | 0 | 20 (5 × 4) | ×2 | 3 h |
| `prop_wohnung_charlotte` | Altbau-Apartment | WOHNUNG | Charlottenburg | € 85.000 | € 1.600 | 40 (8 × 5) | ×3 | 6 h |
| `prop_villa_grunewald` | Stadtvilla | HAUS | Grunewald | € 320.000 | 0 | 80 (10 × 8) | ×4 | 8 h |
| Business (8 Objekte) | Kneipe/Späti/Club/Werkstatt/Hangar/Wohnung | — | — | — | — | 30 (6 × 5) | ×2 | 6 h |

- **Kleiderschrank:** Stufe 2/3 und Business immer, Stufe 1 nur mit dem neuen Upgrade `spind`
  (€ 1.500).
- **Stellplätze:** Garage 1 inklusive · Wohnung 1 mit Upgrade `garage` · Stadtvilla 2 mit
  Upgrade · Bude/Garage kein Upgrade-Stellplatz.
- **Altbestand:** `prop_wohnung_prenzlberg` (Art WOHNUNG, € 52.000, € 1.100/Woche) ist jetzt
  Stufe 2 — der Innenraum wird wie bei allen Verstecken ohne Tresen/Personal gebaut.
- **Lagen** (per Test geprüft): Land, ≥ 25 m zu anderen POIs, ≥ 40 m zu Landmarken, Stellplatz
  an Land, nicht im Fahrbahn-Korridor.

## 4. Stash & Innenraum

- `PropertySystem.stash_for(id)` legt das Raster beim ersten Zugriff an; `open_stash(id)` öffnet
  es im vorhandenen `LootMenu` (links Lager, rechts Taschen/Rucksack).
- **Verkauf:** die gelagerte Beute geht nicht verloren, sondern fällt als Beutel vor die Tür
  (`LootSystem.spill`).
- **Streaming:** das aktive Safehouse ist immer möbliert, weitere gekaufte Objekte werden in
  60 m auf- und ab 90 m abgebaut. `get_interior()` (Vertrag aus Phase 15/26) bleibt erhalten.
- **Möbel:** `SafehouseLib.furniture(p)` liefert `[Modell, Zielbreite, x, y, z, Drehung]` je
  Immobilie — 78 Stück, alle aus `assets/models/loot/` (KayKit/Quaternius CC0). Damit sind die
  13 zuvor ungenutzten Loot-GLBs und die KayKit-Möbel als echte Einrichtung im Einsatz (Audit
  „toter Speicher" für diese Dateien erloschen). Fehlt ein Modell, entfällt das Stück; Bett,
  Schrank und TV bleiben als Box-Buckets erhalten.

## 5. Fahndung (`HeatLib` / `HeatService`)

| Regel | Wert |
|---|---|
| Sichtweite Cop | 60 m tags / 40 m nachts, Kegel 140°, Rundumsicht < 8 m |
| Abtauchen | eigenes Objekt (Grundriss + 1 m) und ≥ 5 s ohne Sicht |
| Decay | Sicht stoppt ab 2★; im Versteck ×2/×3/×4 |
| Zeugen-Faktor | ≥ 1 Cop oder ≥ 2 Zivilisten ×1,0 · 1 Zivilist ×0,5 · keine ×0,25 (`kill` bleibt 25) |
| Wiedererkennung | gleicher Look (≥ 0,8) 1,5 s; sonst 12 s Basis (Bezirk, Auffälligkeit, Tarnung, Entfernung) |
| Beschreibung | Look + Fahrzeug, Konfidenz, Bezirk, Heat; verfällt nach 3 Spieltagen |
| Limit | Wiedererkennung höchstens 3★ (Heat 60) |

Ablauf je Tick (0,25 s): Versteck prüfen → bei Fahndung/Beschreibung höchstens 5 Cops testen
(Entfernung, Winkel, Raycast Kopf → Brust) → `lkp` fortschreiben → Verdacht integrieren →
Skalare an `Game` veröffentlichen. Cops laufen ohne Sicht zur `lkp` und fallen dort in den
Suchmodus; der Pool spawnt um die `lkp`. `clear_wanted()` löscht Beschreibung, Verdacht und `lkp`.

## 6. Game-Verträge

- `add_crime(amount)` bleibt unverändert (skriptete Ereignisse, Tests). Mit `pos` und `kind`
  reicht der Aufrufer die Straftat an den HeatService weiter.
- `heat_*`-Skalare werden nur vom HeatService geschrieben; NPC-Hot-Loops lesen sie, ohne einen
  Knoten zu suchen.
- Save-Block `phase74 = {"stash": {id: Raster}, "heat": {description, suspicion, lkp}}`.

## 7. Tests & Verträge

`tests/phase74_test.gd` (18 Checks, Frames 20–270, lädt `world.tscn`): HeatLib-Regeln, Katalog
und Stufen, Lagen der 4 Verstecke, Möbel (Modelle laden, kein Wand-/Tür-/Spot-Konflikt), Kauf +
Interior (Spots, Spind, Stash-Maße, Villa), Streaming, Stash (Menü, Roundtrip), Kleiderschrank
löscht die Beschreibung, Abtauchen (×2/×4, draußen ×1), Verkauf (Beutel, Safehouse wechselt),
Sichtlinie → `lkp`, Decay-Stopp ab 2★, Zeugen-Faktor, Wiedererkennung, Rausch-Verdacht
(`dose_taken`: legal still, Zeugen → Beschreibung + Verdacht, Cop → Straftat), HP-kritischer
Herzschlag, Save-Roundtrip. Jeder
Check markiert sich selbst (`_mark`), fehlende Marken sind ein Fehler.

**Bestehende Verträge:** `phase22_test` prüft jetzt 12 Objekte. `phase23_test` (Decay ohne Cops
bleibt positiv), `phase24_test`, `phase25–28_test`, `phase70_test` (Safehouse-Spots, Bett 6 h,
Deko, Kleiderschrank) laufen unverändert. `phase33_test` zählt nach dem Entfernen der vier
ungenutzten Blaster-Receiver 68 GLBs.

**CI-Nebenbefund:** Der Lauf zu `dced75a` war trotz „success" faktisch rot (`continue-on-error`).
Nach dem Workflow-Fix wurden drei echte Fehler sichtbar und behoben: `phase33_test` (GLB-Zahl),
Audit-Regel „Todespfad" (akzeptiert jetzt die Delegation an `_enter_death`) und ein nicht
reproduzierbarer `validate_world`-Fehler (ein Verkehrsauto schob das Mess-Fixture von der
Straße — Fixture ist jetzt eingefroren, Verkehr und Pool sind für die Messung stillgelegt).

## 8. Grenzen / offen

- **Kein lokaler Laufzeittest** — geprüft per Parser, Querverweis-Check und CI.
- **Sichtlinie** ist ein Kegel + Raycast, kein Sichtbarkeits-Polygon; Fahrzeuge und Gebäude
  blockieren, Büsche nicht.
- **Rausch-Verdacht** (`dose_taken`) ist verdrahtet: illegal + Zeugen → Beschreibung und
  Verdacht +0,25; vor einem Cop +10 Heat. Bei laufender Fahndung ändert die Dosis nichts.
- **HP-kritischer Herzschlag** (HP ≤ 20) ist umgesetzt; die Vignette bleibt unverändert, weil
  `phase69_test` die FX-Skalare exakt prüft (die Decke aus §3.4 „Vignette +" ist damit offen).
- **Rausch-Anzeige:** HUD zeigt sie über `BodySystem.hud_text()`, das KiezFon jetzt im Kiez-Tab.
- **Balance** (Stash-Größen, Verdachtszeiten, Zeugen-Faktor) ist ein erster Wurf.
- **Kartenmarker** für Verstecke und Kiez-Tab: Phase 76. Klamottenläden: Phase 77.
