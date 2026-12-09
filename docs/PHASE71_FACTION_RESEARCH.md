# Phase 71 — Fraktionen & Kiez-Ruf (AP 4)

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.1, §9 (AP 4) · Test: `tests/phase71_test.gd`

| Phase | Inhalt | CI |
|---|---|---|
| 68 | Körper & Ausdauer | grün (Run 47820520545) |
| 70 | Klamotten | grün (Run 47828305677) |
| 71 | Fraktionen & Kiez-Ruf | grün (Run 47844347815, `fbcc193`) |

## 1. Ziel

Der Kiez-Ruf ist die dritte Säule neben Geld und Klamotten: **wer im Viertel etwas tut, wird
dort bekannt.** Drei Fraktionen mit je einem Kiez-Schwerpunkt, fünf Rufstufen, Spillover auf
Rivalen, Präsenz je Bezirk, Fraktions-NPCs, Preis-Effekte, Fraktions-Aufträge und ein
Anti-Frust-Ventil („Wiedergutmachung"). Keine neuen Assets, keine neue Hardware-Last.

Leitplanken: keine externe Abhängigkeit, `SAVE_VERSION` bleibt 1, bestehende Tests bleiben grün
(eine explizit angepasste Vertragszeile in `phase11_test`, siehe §7), iGPU-Budget unverändert.

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/world/faction_lib.gd` (neu) | Reine Daten/Mathe: Stammdaten, Stufen, Spillover, Präsenz, Kontrolle, Reaktionen, Preis-Faktoren, Sprechblasen-Texte |
| `scripts/world/faction_system.gd` (neu) | Dünner Knoten am Spieler (Gruppe `faction_system`): `change()`, Signale, Wiedergutmachung, Save-Block |
| `scripts/npc/npc_ai.gd` | `faction`/`home_district`/`provoked`, 1-Hz-Reaktion, Armband, Sprechblase, Hilfe-FSM |
| `scripts/npc/npc_pool.gd` | Fraktions-Spawn nach Präsenz, Cap `MAX_FACTION = 4` (aus den 16 Zivil-Slots) |
| `scripts/npc/npc_dummy.gd` | Statisches Flag `attacker_is_player` (Schadensquelle), Tritt des Spielers |
| `scripts/player/weapon_system.gd`, `grenade.gd`, `sandbox_boat.gd`, `sandbox_vehicle.gd`, `sandbox_tank.gd`, `sandbox_tram.gd`, `tank_shell.gd`, `gore.gd` | Spielerschaden markieren (Kugeln, Tritt, Ram, Granate, Werfer, Panzer) |
| `scripts/core/mission_system.gd` | 4 Fraktions-Aufträge (`faction`, `min_rep`), `get_available_catalog()`, Ruf bei Abschluss/Abbruch |
| `scripts/world/poi_service.gd` | `_price()`: Kiez-Ruf-Faktor der dominanten Fraktion im Bezirk × Business-Look (Phase 70) |
| `scripts/ui/kiez_phone.gd` | Kiez-Tab: Ruf + Stufe je Fraktion, „Wiedergutmachung"; Auftrags-Tab: nur verfügbare Aufträge |
| `scripts/core/game.gd` | Save-Block `phase71` |
| `scripts/player/player_controller.gd` | `FactionSystem` als Kindknoten, `get_faction_system()` |
| `tests/phase71_test.gd/.tscn` (neu) | 15 Checks, Slice `g` |

## 3. Datenmodell (`FactionLib`)

```gdscript
const IDS := ["neo", "links", "klan"]          # Neo-Nazis, Linksautonome, Arabischer Familienklan
const TIER_FEIND := -60.0; TIER_UNERWUENSCHT := -20.0; TIER_AKZEPTIERT := 20.0; TIER_VERBUENDET := 60.0
const RIVALRY := {"neo": {"links": -1.0, "klan": -0.5}, "links": {"neo": -1.0, "klan": -0.2},
                  "klan": {"neo": -0.5, "links": -0.2}}
const SPILL := 0.5; const SPILL_CAP := 60.0
```

- **Ruf** ∈ [−100, +100], Start 0, **kein Zeitverfall** (Entscheidungsbilanz, kein Timer).
- **Spillover:** Δ × `RIVALRY` × 0,5, je Ereignis auf ±60 gedeckelt; am Rand geklemmt.
  Beispiel: Links-Mitglied getötet (−30) → Links −30, Neo +15, Klan +3.
- **Stufen:** Todfeind ≤ −60 · Unerwünscht −59…−20 · Neutral −19…19 · Akzeptiert 20…59 · Verbündet ≥ 60.
- **Präsenz** (13 Bezirke, Rest neutral): Kreuzberg links 0,55 · Neukölln klan 0,45/links 0,25 ·
  Marzahn/Hellersdorf neo 0,50 · Gropiusstadt neo 0,40 · Spandau neo 0,35 · Moabit klan 0,35 ·
  Wedding klan 0,30 · Prenzlauer Berg links 0,30 · Friedrichshain links 0,50 · Mitte klan 0,20 …
  `PRESENCE_MIN = 0,2` = „eigener Kiez", `DOMINANT_MIN = 0,3` = Preis-Dominanz.
- **Kontrolle:** `control[bezirk][fraktion]`, Start = Präsenz, `shift_control(±0,03…0,05)`,
  geklemmt 0…1. Steuert Spawn-Mix und Preise; das wöchentliche Kiez-Konflikt-Ereignis folgt in
  Phase 76.

### Ruf-Änderungen

| Aktion | Δ | Spillover |
|---|---|---|
| Fraktionsmitglied verletzt (Spieler) | −12 | ja |
| Fraktionsmitglied getötet (Spieler) | −30 | ja |
| Fraktions-Auftrag erfüllt | +18 | ja |
| Fraktions-Auftrag abgebrochen | −8 | nein |
| Eigener Stil im eigenen Kiez (1× je Begegnung) | +1 | nein |
| Erzrivalen-Stil im eigenen Kiez (1× je Begegnung) | −2 | nein |
| Wiedergutmachung (€ 1.500, nur bis Neutral) | +25 | nein |

Nicht umgesetzt (bewusst, für spätere APs): „Fraktions-Spot überfallen" (kommt mit den
Hehler-Spots in Phase 72) und „Mitglied verteidigt" (+10, braucht eine Verteidigungs-Erkennung).

## 4. Fraktions-NPCs

- **Spawn:** `NpcPool._roll_faction()` — im Bezirk des Spielers je Fraktion mit Wahrscheinlichkeit
  ihrer Live-Präsenz (≥ 0,2), hart gedeckelt auf 4. Ohne `FactionSystem` im Baum (Standalone-Pools
  in Tests) bleibt alles wie bisher.
- **Rolle:** `set_faction(id, bezirk)` setzt Archetyp „gangster", ein **Schulterband** in
  Fraktionsfarbe (1 geteiltes Box-Mesh, 1 Surface je Fraktions-NPC, max. 4) und merkt sich den
  Heimatbezirk. `set_faction("")` räumt die Rolle ab (Pool-Reuse).
- **Reaktion (1 Hz, nur < 25 m):** `FactionLib.reaction(rep, eigener_kiez, nachts, look, provoziert)`
  - Todfeind: nachts oder mit Erzrivalen-Stil sofort **Angriff**, tags Pöbelei, außerhalb des
    eigenen Kiez ignoriert.
  - Unerwünscht: **Pöbelei** (Sprechblase, 8 s Cooldown) — der eigene Stil des Spielers besänftigt.
  - Provokation (Spieler hat ihn getroffen): **Angriff**, außer bei Verbündeten.
  - Akzeptiert: Gruß bzw. Polizei-Warnung bei Fahndung; Verbündet: **schließt sich 45 s an**
    (FOLLOW wie Gang), greift Polizei ab 2★ an, löst sich bei > 60 m oder Provokation.
  - De-Eskalation: ohne Angriffs-Reaktion zurück in den Alltag.
- **Keine Panik:** Fraktions-NPCs reagieren nicht auf `Game.danger_event` (wie Gang-Mitglieder).
- **Schadensquelle:** Nur **Spielerschaden** zählt (Kugeln, Tritt, Ram mit einem vom Spieler
  gefahrenen Fahrzeug, Granate/Werfer/Panzer). Polizei- und Gang-Kämpfe, Kettenreaktionen und
  Trümmer ändern den Ruf nicht. Technik: statisches Flag `NpcDummy.attacker_is_player`, das jede
  Aufrufstelle unmittelbar vor `apply_damage` setzt und danach löscht.

## 5. Preise, Aufträge, KiezFon

- **Läden** (`POIService._price`): Faktor der dominanten Fraktion im Bezirk des POIs
  (Todfeind ×1,5 · Unerwünscht ×1,3 · Neutral ×1,0 · Akzeptiert ×0,9 · Verbündet ×0,8) ×
  Business-Look ×0,95. Neutraler Bezirk (z. B. Mitte) und neutraler Ruf = exakter Grundpreis →
  bestehende POI-Tests bleiben unverändert. Wirkt auf Späti/Supermarkt/Döner, Verbandszeug,
  Schmerzmittel, Munition, Schutzweste, Krankenhaus. Eine Zeile „Preise ×1,30 (Kiez-Ruf …)"
  erklärt den Faktor im Menü.
- **Leistungen** (`service_factor`): Feind/unerwünscht gesperrt (0,0) — für die Hehler-Spots in
  Phase 72; `fence_cut` 30/25/18 % liegt ebenfalls bereit.
- **Aufträge:** 4 neue Einträge — „Flugblätter verteilen" (LINKS, +20, Kreuzberg), „Kiez-Runde
  gehen" (NEO, +20, Marzahn), „Schutzgeld kassieren" (KLAN, +20, Neukölln), „Ware über die Spree"
  (KLAN, +60, Oberschöneweide). Sie erscheinen im KiezFon-Tab „Aufträge" und im [M]-Menü erst ab
  `min_rep`; `accept_mission` lehnt gesperrte Aufträge ab.
- **KiezFon, Tab „Kiez":** Ruf + Stufe je Fraktion; bei Ruf ≤ −20 ein Button
  „Wiedergutmachung — € 1.500 (+25, bis Neutral)".

## 6. Persistenz

`Game`-Block `phase71` → `{"factions": {"rep": {…}, "control": {…}}}`; leerer Block (alter
Spielstand) überschreibt nichts. `SAVE_VERSION` bleibt 1.

## 7. Tests & Verträge

`tests/phase71_test.gd` (15 Checks, Frames 20–180): Stufen/Grenzen, Spillover inkl. Klemmung und
Cap, Präsenz/`factions_in`/`dominant`, Kontroll-Vektor, Reaktions-Matrix (14 Fälle), Preis-/
Leistungs-/Hehler-Faktoren, `change()` + Signal + Klemmung + Wiedergutmachung, Look-Resonanz
(+1/−2, nur im eigenen Kiez, einmal je Begegnung), NPC-Reaktion am echten Pool-NPC (Pöbeln,
Angriff nachts, De-Eskalation, Hilfe + Polizei-Angriff ab 2★), Provokation (nur Spielerschaden,
−12/−30), Fraktions-Aufträge (10 gesamt / 6 neutral / 7 ab +20 / 8 ab +60, +18/−8), POI-Preise
(Grundpreis, ×1,5, ×0,8, ×0,95, neutraler Bezirk), KiezFon, Save-Roundtrip, Pool-Cap.

**Angepasster Vertrag:** `tests/phase11_test.gd` zählt die Auftrags-Buttons im KiezFon jetzt gegen
`Missions.get_available_catalog().size()` (bei neutralem Ruf weiterhin 6).

**Lauf-Schutz:** Jeder Check markiert sich am Ende selbst (`_mark(id)`); `_finish()` meldet jeden
Check, der sich nicht markiert hat, als Fehler. Ein Laufzeitfehler, der eine Check-Funktion
vorzeitig abbricht, kann so nicht mehr als „grün" durchrutschen.

**CI-Verlauf:** Erstlauf 47841906668 (`923fb52`) rot — Enum-Wert war als `Tier.VERBUNDET`
geschrieben statt `Tier.VERBUENDET`, dadurch brach schon das Laden von `game.gd` ab. Behoben in
`fbcc193`; 47844347815 grün (alle Slices, 11/11).

## 8. Grenzen / offen

- Fraktions-NPCs nutzen den vorhandenen Schuss-Angriff (8 Schaden, 0,8 s Cooldown) — kein
  Nahkampf-Verhalten (kommt mit Phase 75).
- Kiez-Konflikt-Ereignis und Kartenmarker: Phase 76. Klamottenläden: Phase 77.
- Sprechblase = 1 `Label3D` je Fraktions-NPC (nur sichtbar, wenn gesprochen wird).
- `scripts/npc/npc_ai.gd` wächst auf 672 Zeilen (Audit: Warnung „Monolith > 500", kein Fehler).
