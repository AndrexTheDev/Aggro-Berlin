# Phase 72 — Beute & Hehlerei (AP 5)

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.2, §9 (AP 5) · Test: `tests/phase72_test.gd`

| Phase | Inhalt | CI |
|---|---|---|
| 68 | Körper & Ausdauer | grün (Run 47820520545) |
| 70 | Klamotten | grün (Run 47828305677) |
| 71 | Fraktionen & Kiez-Ruf | grün (Run 47844347815, `fbcc193`) |
| 72 | Beute & Hehlerei | grün (Run 47852688186, `19d4283`) |

## 1. Ziel

Beute wird zur Ware: Überfälle, Einstürze und Bergung füllen das Inventar mit sieben Waren, die
**nur an Abgabeorten** gegen Bargeld verkauft werden können — mit Schnitt, Tageskurs, Sättigung,
Zuverlässigkeits-Pannen und Aufpassern. Kein Schwarzgeld-Konto, keine Geldwäsche (Nutzer-Entscheidung
2026-12-07): Ware → Hehler → Bargeld mit Schnitt. Der Reiz liegt im Schnitt- und Risikovergleich
der sechs Spots.

Leitplanken: keine externe Abhängigkeit, `SAVE_VERSION` bleibt 1, bestehende Tests bleiben grün
(ein Vertrag angepasst: Raub-Beträge Späti/Supermarkt, siehe §7), iGPU-Budget unverändert,
Hehler-Menü und Aufpasser-Tick ≤ 1 Hz.

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/world/goods_lib.gd` (neu) | Reine Daten/Mathe: 7 Waren, Traglast, Konfiszierbares, Raub-Beute je POI, Bergung |
| `scripts/world/fence_lib.gd` (neu) | Reine Daten/Mathe: 6 Abgabeorte, Kurs/Sättigung, Auszahlung, Ruf-Schnitt, Zuverlässigkeits-Würfel, Standort-Prüfung gegen Chunk-Daten |
| `scripts/world/fence_spot.gd` (neu) | `FenceSpot` (StaticBody3D, Layer 32, Gruppe `fence_spot`): Kiste + Namensschild, `on_interact` öffnet das Menü |
| `scripts/world/fence_system.gd` (neu) | Dünner Knoten (Gruppe `fence_system`, 1-Hz-Tick): Spots, Marktzustand, Aufpasser, Verkauf, Bergung, Menü, Save-Block |
| `scripts/core/game.gd` | `goods_count`/`carry_limit`/`carry_free`/`add_good`/`remove_good`/`confiscate_hot_goods`, Save-Block `phase72` |
| `scripts/world/poi_service.gd` | „Kasse knacken" → `GoodsLib.loot_for` (Bargeld + Ware), Juwelen-Tageslimit, Traglast-Check Asservatenkammer |
| `scripts/world/arrest_service.gd` | `_busted` konfisziert heiße Ware (hot ≥ 2) |
| `scripts/world/world.gd` | `FenceSystem` als Kindknoten |
| `scripts/destruction/destructible.gd` | Einsturz legt Kupfer + Schrott frei (bis zur Traglast) |
| `scripts/ui/berlin_full_map.gd`, `berlin_minimap.gd` | Violette Hehler-Rauten, Legende, Hover „Hehler: …" |
| `tests/phase72_test.gd/.tscn` (neu) | 18 Checks, Slice `g` |

## 3. Datenmodell (`GoodsLib`)

| id | Name | Basis € | hot | Kategorie |
|---|---|---|---|---|
| `scrap_metal` | Schrott | 12 | 0 | schrott |
| `copper` | Kupferkabel | 45 | 1 | schrott |
| `electronics` | Elektronik | 60 | 1 | technik |
| `car_parts` | Kfz-Teile | 180 | 2 | technik |
| `cigarettes` | Zigaretten (unversteuert) | 90 | 1 | schmuggel |
| `meds` | Apothekenware | 140 | 2 | schmuggel |
| `jewelry` | Juwelen | 900 | 3 | beute |

`hot`: 0 harmlos · 1 verdächtig · 2 Beweismittel · 3 heiß — ab 2 wird bei Busted konfisziert.
`scrap_metal`/`electronics` bleiben zusätzlich Werkbank-Material: Verkauf oder Verbauen ist eine
echte Entscheidung.

- **Traglast:** `CARRY_BASE` 12 Stück + Kleidung (`clothing_system.carry_bonus()`, Rucksack +4).
  `Game.add_good` nimmt nur auf, was frei ist; Rest bleibt liegen (Hinweis „Traglast voll —
  abgeben oder ins Versteck"). Komponenten wie `spring`/`bandage` zählen nicht.
- **Raub-Beute** (`loot_for`, deterministisch): Späti € 40 + 2 Zigaretten · Supermarkt € 125 +
  2 Zigaretten + 1 Elektronik + 1 Apothekenware (KaDeWe: 1 Juwel statt Apothekenware, höchstens
  1× pro Spieltag) · Döner € 120 (unverändert).
- **Bergung** am Schrottplatz: 1× Kfz-Teile, 2× Kupfer, 2× Schrott pro Spieltag.

## 4. Hehler-Netz (`FenceLib`)

| id | Art | Bezirk | Fraktion | min. Ruf | kauft | Schnitt | Zuverlässigkeit | Aufpasser | Besonderheit |
|---|---|---|---|---|---|---|---|---|---|
| `hof_kreuzberg` | Hinterhof | Kreuzberg | links | −19 | schrott, technik, beute | 30 % | 85 % | 18–24 h | — |
| `schrott_obsch` | Schrottplatz | Oberschöneweide | — | — | schrott, technik | 35 % | 95 % | nein | Bergung |
| `spaeti_wedding` | Späti/Bar | Wedding | klan | −19 | alles | 45 % | 90 % | nein | max. 5 Stück/Tag |
| `keller_fhain` | Untergrund | Friedrichshain | links | +20 | beute, schmuggel | 22 % | 70 % | 20–2 h | Pannen inkl. Kontakt/Tipp |
| `klan_treff` | Klan-Treff | Neukölln | klan | 0 | alles | 18 % | 90 % | nein | — |
| `neo_treff` | Neo-Treff | Marzahn | neo | 0 | technik, schmuggel | 22 % | 80 % | 16–22 h | — |

Soll-Positionen (Welt-XZ): (30, 342) · (976, 816) · (−202, −468) · (560, 192) · (318, 866) ·
(976, −144). `resolve_position` prüft den Soll-Platz mit `site_ok` (an Land, nicht im POI, nicht vor
einer Tür, nicht auf Straße, nicht in Gebäude/Baum/Prop) und sucht sonst ringförmig (2-m-Ringe bis
14 m). Chunks sind **zentriert** auf `coord × 64` — `_chunk_at` rundet deshalb (`roundi`), nicht
abrunden; mit `floor` hätte `site_ok` die Gebäude des Nachbarn geprüft.

**Preisformel** (reine Mathe, deterministisch):

```gdscript
market_price(id, day, sold_recent) = base × (1 + 0,18 · sin(day · 0,9 + hash(id) % 628 / 100))
                                        × max(0,6; 1 − 0,04 · sold_recent)
payout(price, cut, factor)         = round(price × (1 − cut) × factor)
quote(id, n, …)                    = Σ payout(market_price(id, day, sold_recent + i), …)   # jedes Stück sättigt weiter
```

- **Ruf-Schnitt:** Spot-Schnitt + `FactionLib.FENCE_CUTS`-Verschiebung (neutral ±0, akzeptiert
  −5 Pp., verbündet −12 Pp.); unerwünscht/Todfeind = gesperrt (Schnitt 1,0). Neutrale Spots
  haben immer ihren Fest-Schnitt.
- **Zuverlässigkeit:** `roll_visit(spot_id, day, visit_index, reliability, underground)`, geseedet
  über `hash("id|day|visit")` → reproduzierbar. Unter 100 %: 70 % „schlechter Kurs" (×0,7),
  20 % „Kontakt nicht da" (Spot 6 Spielstunden zu), 10 % „Polizei-Tipp" (+20 Heat) — die letzten
  beiden nur bei Untergrund-Spots. Jeder Deal +2 Pp. (bis 95 %).
- **Aufpasser:** sichtbare Person + Parkwagen am Spot (nur in der Nähe, 1 Hz). Verkauf trotzdem →
  +25 Heat (mind. 1★) und Spot 2 Spieltage „verbrannt". Vertreiben kostet −10 Ruf bei der Fraktion
  des Spots, danach ist der Spot heute unbewacht.

## 5. System (`FenceSystem`)

- **Tick 1 Hz:** Aufpasser für den nächsten bewachten Spot in Reichweite (110 m) ein-/ausblenden,
  Sättigungs-Historie pflegen. Flucht über 14 m Leash oder Tod → heute keine Bewachung.
- **`sell()`-Reihenfolge:** verbrannt → geschlossen → Zugang (Ruf) → Tageslimit → Besuchs-Würfel
  (einmal je Besuch) → Quote → `remove_good`/`add_money`/Sättigung → Zuverlässigkeit +2 Pp. (einmal
  je Besuch) → Aufpasser-Folgen.
- **`salvage()`:** 1× pro Spieltag am Schrottplatz, zählt gegen die Traglast.
- **Menü:** Titel, Geld, Traglast, Schnitt/Zuverlässigkeit/Rufstufe, Aufpasser-Hinweis,
  Kurs/Sättigung/Hitze je Ware, „1× verkaufen"/„alles verkaufen", „Teile bergen", „Schließen".
  Gekoppelt an `Game.travel_menu_active` (Esc schließt).
- **Persistenz:** `Game`-Block `phase72` → `{"fence": {"sold", "spots", "salvage_day"}}`; leerer
  Block (alter Spielstand) überschreibt nichts. `SAVE_VERSION` bleibt 1.

## 6. Andockpunkte

- **Raub:** `POIService._rob()` — Bargeld + Ware bis zur Traglast, +30 Heat, `emit_danger`;
  übrige Ware bleibt liegen. Juwelen höchstens 1× pro Spieltag.
- **Asservatenkammer:** Schrott/Elektronik-Kauf prüft die Traglast.
- **Busted:** `Game.confiscate_hot_goods()` — Ware mit hot ≥ 2 weg, harmlose Ware und Komponenten
  bleiben, Kaution wie bisher.
- **Einsturz:** `Destructible.collapse()` → +2 Kupfer, +2 Schrott (bis zur Traglast).
- **Karten:** violette Rauten (`Color(0.75, 0.4, 0.95)`) an den tatsächlichen Standorten.

## 7. Tests & Verträge

`tests/phase72_test.gd` (18 Checks, Frames 20–200): Warenkatalog, Traglast, Abgabeorte
(Stammdaten + Standorte an Land, frei, richtiger Bezirk, `FenceSpot` auf Layer 32), Markt
(±18 %, Sättigung, Boden, Auszahlung, Mehrstück-Quote), Zugang/Schnitt/Zeitfenster, Würfel
(geseedet, 85 % ≈ 340/400, alle Untergrund-Ausgänge, 100 % immer sauber), Verkauf, Sättigung,
Tageslimit, Aufpasser, Vertreiben, Pannen, Raub-Beute, Busted-Konfiskation, Bergung, Menü,
Save-Roundtrip (inkl. Gesamt-Save).

**Angepasster Vertrag:** Späti-Raub € 80 → € 40 + 2 Zigaretten, Supermarkt € 250 → € 125 + Ware.
`tests/phase9_test.gd` prüft nur den Döner-Raub (€ 120, Wanted ≥ 1, Menü zu) und bleibt unverändert.

**Lauf-Schutz:** Jeder Check markiert sich am Ende selbst (`_mark(id)`); `_finish()` meldet jeden
Check, der sich nicht markiert hat, als Fehler.

**CI-Verlauf:** Erstlauf 47852194937 (`10fc564`) rot — zwei falsche Testerwartungen, kein
Code-Fehler: nach dem Abgeben bleiben 8 Plätze frei (nicht 2), und nach drei Überfällen liegen
6 Zigaretten im Inventar (nicht 4). Behoben in `19d4283`; 47852688186 grün (alle Slices, 11/11).

## 8. Grenzen / offen

- **Start-Inventar über der Traglast:** 12 Schrott + 5 Elektronik = 17 Waren, mit Rucksack sind
  16 Plätze frei. Doc-konform umgesetzt (keine Aufnahme, bis abgegeben/verbaut ist); das Menü zeigt
  „Traglast 17/16 — übervoll, erst abgeben". Ein Anheben von `CARRY_BASE` wäre eine Balance-Entscheidung.
- **Versteck/Stash** (Phase 74) gibt es noch nicht — der Hinweis „abgeben oder ins Versteck" meint
  aktuell den Verkauf am Abgabeort.
- **Aufpasser-Parkwagen** ist ein `SandboxVehicle` (Layer 16, eigene Physik) und wird wie der
  Aufpasser-NPC nur in der Nähe des Spielers eingeblendet.
- **Standort-Prüfung** nutzt die Chunk-Daten (Gebäude/Bäume/Props), nicht die tatsächlich
  gestreamte Szene; verschobene Standorte erscheinen über `resolved_positions()` auf den Karten.
- **Einsturz-Beute** ist pauschal (2 Kupfer + 2 Schrott je Einsturz) und durch Traglast/Sättigung
  begrenzt.
