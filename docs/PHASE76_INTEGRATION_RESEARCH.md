# Phase 76 — Integration & Politur

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §9 AP 9 · Test: `tests/phase76_test.gd` (Slice `h`)

| Phase | Inhalt | CI |
|---|---|---|
| 68–73 | Körper, Rausch, Klamotten, Fraktionen, Hehlerei, Loot | grün |
| 74 | Verstecke + Fahndung | `docs/PHASE74_HIDEOUT_RESEARCH.md` |
| 75 | Nahkampf + Schusswaffen-Meldung | `docs/PHASE75_MELEE_RESEARCH.md` |
| 76 | Integration & Politur | diese Phase |

## 1. Ziel

Die Phasen 68–75 sind jeweils für sich gebaut; Phase 76 verdrahtet sie zu einem Spiel, das sich
selbst erklärt: einmalige Hinweise, Kartenmarker für Verstecke und Konflikte, ein wöchentliches
Kiez-Konflikt-Ereignis, ein Balance-Überblick und ein Perf-Audit. Leitplanken wie bisher: keine
externe Abhängigkeit, `SAVE_VERSION` bleibt 1, neue Systeme ticken ≤ 1 Hz.

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/world/kiez_conflict_lib.gd` (neu) | Reine Regeln: Bezirke mit zwei Fraktionen, Auswahl, Ort, Ausgang (Ruf/Kontrolle), Stärke |
| `scripts/world/kiez_conflict.gd` (neu) | `KiezConflictSystem` (1 Hz): 2 + 2 NPCs, Faustkampf, Unterstützung, Auflösung, HUD, Save |
| `scripts/ui/map_markers.gd` (neu) | `MapMarkers`: Haus-Symbol, Ring (aktives Versteck), Kreuz im Ring (Konflikt) — reines `Control.draw` |
| `scripts/npc/npc_ai.gd` | `State.KAMPF`, `start_brawl`/`stop_brawl`/`_tick_kampf`, `player_hit`-Hook (kein Ruf-Malus im Konflikt) |
| `scripts/npc/npc_pool.gd` | `ground_at` (Boden-Auflösung), `recycle` (NPC zurück in den Pool) |
| `scripts/core/game.gd` | `TUTORIAL` + `tutorial_hint(id)`, `discovered` + `discover`/`is_discovered` (1-Hz-Scan), Save-Block `phase76` |
| `scripts/ui/berlin_full_map.gd`, `berlin_minimap.gd` | Versteck-/Konflikt-Marker, unentdeckte Orte gedimmt, Hover nur für entdeckte Orte |
| `scripts/ui/kiez_phone.gd` | Kiez-Tab: Konflikt-Status + „unterstützen"-Buttons |
| `scripts/world/world.gd` | `KiezConflictSystem` in die Welt hängen |
| `tests/phase76_test.gd/.tscn` (neu) | 12 Checks, Slice `h` |

## 3. Kiez-Konflikt

| Regel | Wert |
|---|---|
| Abstand | alle 7 Spieltage (`INTERVAL_DAYS`), erstes Ereignis an Tag +2 |
| Dauer | 3 Spieltage, danach gewinnt die stärkere Seite |
| Ort | Bezirk, in dem zwei Fraktionen ≥ 10 % Präsenz haben (`RIVAL_MIN`; mit `PRESENCE_MIN` 0,2 gäbe es nur Neukölln); Spielerbezirk 3× gewichtet; Punkt im Bezirk (gewürfelt, bis `district_name` ihn bestätigt — die Rechtecke überlappen), per Raycast auf Boden geprüft |
| Besetzung | 2 + 2 Fraktions-NPCs aus dem Pool (aus der Pool-Verwaltung gelöst: kein Fern-Despawn) |
| Kampf | Faustschlag 9 Schaden, 1 Schlag/s, nur wenn der Spieler ≤ 70 m entfernt ist |
| Unterstützung | KiezFon ▸ Kiez oder vor Ort: wer eine Seite schlägt, steht auf der anderen; unterstützte Seite schlägt ×1,5 |
| Ruf | unterstützte Seite gewinnt +15 / verliert −10; ohne Eingreifen +5 / −5; nur der Sieger löst Spillover aus (klan +15 → links −1,5, neo −3,75) |
| Kontrolle | Sieger +0,05, Verlierer −0,05 im Bezirk |
| Treffer im Konflikt | kein Ruf-Malus (`NpcAI.apply_damage` → `KiezConflictSystem.player_hit`) — der Konflikt entscheidet über den Ruf; ein Tod durch die andere Fraktion ist kein Verbrechen des Spielers (`NpcDummy.crime_on_death`) |

Ablauf: `start()` → `_tick_conflict()` (1 Hz: Ziel-Zuweisung, Ausfall einer Seite, Frist) →
`_resolve(winner)` → `_cleanup()` (NPCs zurück in den Pool, nächster Termin). Ein laufender Konflikt
wird beim Laden nicht wiederhergestellt (die NPCs gehören dem Pool); er startet am nächsten Tag neu.

## 4. Hinweise (einmalig)

`Game.tutorial_hint(id)` zeigt einen Text aus `Game.TUTORIAL` genau einmal (6 s) und merkt sich die
ID im Save-Block. Auslöser sind die Stellen, an denen das Ereignis ohnehin passiert:

| id | Auslöser | Text (gekürzt) |
|---|---|---|
| `wanted` | Wanted-Level ≥ 1 | Sichtlinie brechen, im Versteck abtauchen |
| `carry` | Traglast voll | Beute verkaufen oder im Versteck lagern |
| `gun` | Schuss mit Zeugen | mindestens 2★, solange die Meldung läuft |
| `melee` | erster Nahkampf-Treffer | Linksklick schlägt zu, ohne Zeugen kaum Ruf |
| `hideout` | Versteck gekauft | Beute lagern, schlafen, Fahndung abklingen lassen |
| `fence` | erster Hehler-Verkauf | Schnitt hängt am Kiez-Ruf |
| `injury` | erste Verletzung | Verbandszeug, Schmerzmittel, Heilung im Versteck |
| `intox` | erste Dosis | Ausdauer und Treffer leiden |
| `phone` | KiezFon geöffnet | Tabs, Kiez-Tab |
| `conflict` | Konflikt startet | Seite unterstützen |
| `description` | erste Täterbeschreibung | Look wechseln |

## 5. Kartenmarker

- **Entdeckung:** POIs im Umkreis von 45 m werden „entdeckt" (`Game._discover_nearby`, 1 Hz, 49
  Distanzvergleiche). Unentdeckte Orte erscheinen auf Vollkarte und Minimap als kleines graues
  Quadrat, entdeckte in ihrer Typfarbe. Der Hover-Name bleibt immer sichtbar (Vertrag aus Phase 11:
  die Karte erklärt sich auch ohne Entdeckung).
- **Verstecke:** alle 12 Immobilien als Haus-Symbol — eigene grün, zu verkaufen grau, das aktive
  Safehouse mit gelbem Ring (Vollkarte + Minimap, Hover-Name mit Status).
- **Kiez-Konflikt:** oranges Kreuz im Ring am Ort des Geschehens (Vollkarte + Minimap).
- **Legende:** „Versteck" und „Konflikt" in der Vollkarte.

## 6. Balance-Pass (Überblick, keine Wertänderung)

| Bereich | Leitwerte | Einordnung |
|---|---|---|
| Kleingeld | Späti 2–4 €, Klamotten 15–60 €, Flasche 2 € | Taschengeld, jederzeit |
| Nahkampf | Rohr kostenlos (40 Treffer), Schlagstock 180 €, Schläger 220 € | eine halbe Mission |
| Schusswaffen | 550 / 1.200 / 1.500 / 2.500 € | 1–5 Missionen |
| Missionen | 300–650 € je Auftrag | Einkommen pro Stunde: niedrig |
| Zufallsereignisse | 90–200 € (Hilfe), 600 € (Überfall, 1★), 1.500 € (Geldtransporter, 2★) | einmalig je Typ |
| Hehler | Schnitt 30 / 25 / 18 % je Rufstufe | Beute ist die eigentliche Einnahmequelle |
| Verstecke | 7.500 / 12.000 / 85.000 / 320.000 € | Bude ≈ 5 Wochen Kneipen-Rate |
| Geschäfte | 28.000–180.000 €, 950–6.400 €/Woche | Break-even 28–30 Wochen (5,6 h Echtzeit je Woche) |
| Ruf | ±12/±30 Treffer/Tod, +18 Auftrag, +15 Konflikt, Wiedergutmachung 1.500 € | Ruf ist teurer als Geld |
| Fahndung | 20 Heat je Stern, Abbau 30/45/60/75/90 s, 2★-Floor 90 s nach Schuss | Schusswaffen sind die Eskalation |

Beobachtung: Der Break-even der Geschäfte (≈ 28 Wochen ≈ 157 h Echtzeit) ist sehr lang, die
Verstecke sind im Verhältnis dazu schnell erreichbar. Das ist der bestehende Entwurf aus Phase 15/22
und wurde bewusst nicht geändert (Tests und Bestandslogik hängen an den Zahlen); eine Anpassung
wäre eine eigene Entscheidung.

## 7. Perf-Audit

| System | Takt | Kosten |
|---|---|---|
| `KiezConflictSystem` | 1 Hz | 4 NPCs, ein Marker, ein Label; Kampf in der NpcAI |
| `Game._discover_nearby` | 1 Hz | 49 Distanzvergleiche, keine Allokation |
| Kartenmarker | nur beim Zeichnen | keine Textur, kein VRAM |
| `NpcAI` KAMPF | Physik-Tick der 4 Konflikt-NPCs | ein `apply_damage` je Schlag, kein Raycast |

`phase76_test` misst den 1-Hz-Takt des Konflikts (Ticks in 2 s). Die übrigen Systeme der Phasen
68–75 bleiben unverändert (BodySystem 4 Hz, IntoxSystem 1 Hz, HeatService 4 Hz, FactionSystem
ereignisgetrieben).

## 8. Tests & Verträge

`tests/phase76_test.gd` (12 Checks, zeitbasiert): Lib, Hinweise, Entdeckung, Kartenmarker,
Konflikt-Start (2 + 2 NPCs außerhalb der Pool-Verwaltung), Faustkampf (Schaden ohne Ruf),
Unterstützung (Bonus, Gegenseite ohne Ruf-Malus, eigene Seite −12), Auflösung (+15/−10,
Kontrolle ±0,05, NPCs recycelt), KiezFon, 1-Hz-Takt, Save-Block `phase76`.

**Bestehende Verträge:** `add_crime(amount)` ohne Ort, `phase3/19/27/28/38` (Waffe), `phase5/7/16/17`
(Wanted), `phase12/13/15` (POI-Zählungen) und `phase73` (Save) bleiben unverändert. Der
`NpcAI.State`-Enum hat einen neuen Wert am Ende (`KAMPF`); `phase74_test` wurde auf die
Möbel-Datenform `[Modell, Breite, Vector3, Drehung?]` korrigiert (gleiche Form wie
`SafehouseInterior`).

## 9. Grenzen / offen

- **Kein lokaler Laufzeittest** — geprüft per Parser, Querverweis-Check und CI.
- **Klamottenläden (optional, AP 9):** in Phase 76 nicht umgesetzt — Klamotten gab es nur im
  Kleiderschrank des Verstecks (Menü mit Kauf). Umgesetzt in Phase 77
  (`docs/PHASE77_KLAMOTTEN_RESEARCH.md`): neuer POI-Typ `KLAMOTTEN`, drei Läden.
- **NPC-Gegenwehr** im Nahkampf außerhalb des Konflikts gibt es nicht (siehe Phase 75).
- **Kiez-Konflikt ohne Spieler:** endet nach 3 Tagen nach Stärke; die NPCs kämpfen nur in der Nähe
  des Spielers (keine Simulation in der Ferne).
