# RPG- & Kriminalitäts-System — Architektur, Datenmodelle, Arbeitspakete

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · **Entwurf, kein Spielcode**
Geltungsbereich: Fraktionen & Kiez-Ruf · Beute & Hehlerei (Bargeld, kein Schwarzgeld-Konto) · Klamotten ·
Körper/Verletzungen/Rausch · Gewalt-Balance · Immobilien als Verstecke · Fahndung & Abtauchen.

Dieses Dokument ist die Vorstufe zur Implementierung (Phasen 68–76). Es legt Datenmodelle,
Regeln, Spielschleifen und Andockpunkte fest. Detail-Logik und Code entstehen erst in den
Arbeitspaketen (Abschnitt 9), jeweils mit eigenem Headless-Test und grüner CI.

---

## 0. Leitplanken

| Leitplanke | Konsequenz für den Entwurf |
|---|---|
| **Düster, kriminell, rau, logisch — aber nicht zu bestrafend** | Jede Strafe hat Deckel und Ausweg (Abschnitt 6). Kein Permadeath, kein Schulden-Spiral-Effekt, keine dauerhaften Attributverluste. |
| **Kein Bloat** | Keine neue Engine-Abhängigkeit, kein Addon, kein Asset-Import. Alles baut auf vorhandenen Bausteinen (Abschnitt 2). Neue Subsysteme folgen dem bestehenden Muster *Lib (reine Daten/Mathe) + System (dünner Node) + Game-Persistenz*. |
| **GitHub-only für Externe Komponenten** | Effektiv **null** Pflichtabhängigkeiten. Verifizierte Muster-Repos und Suchziele in Abschnitt 7. |
| **iGPU-Gesetz** (Audit `audit_materials_and_shaders`: keine Screen-/Depth-Reads, keine Post-FX) | Rausch-Effekte ausschließlich über FOV, Kamera-Sway, vorhandenes `Environment`-Adjustment, vorhandene Vignette und ein `ColorRect`. Kein Shader. |
| **Performance** | Alle neuen Systeme ticken ≤ 4 Hz, keine Per-Frame-Allokationen, Fraktions-NPCs kommen aus dem bestehenden `NpcPool` (Cap 4), Surface-Budget ≤ 550 (aktuell 487). |
| **Nutzer-Entscheidungen 2026-12-07** | MVP zuerst (AP 1, 3, 4, 5 = Phasen 68, 70, 71, 72) · **kein** Schwarzgeld-Konto (Hehler zahlen Bargeld) · kein Wanted-Decay bei Cop-Sichtlinie **ab 2★** · jede Immobilie ist Versteck, inkl. vier neuer Objekte. |
| **Regressionsschutz** | Bestehende Verträge bleiben grün: `SAVE_VERSION` wird **nicht** erhöht (neue Keys optional), `add_crime(amount)` bleibt aufrufbar wie bisher, `Game._process` baut weiter nach `PoliceLib.decay_rate` ab. |
| **Inhaltliche Linie** | Fraktionen werden als Milieus mit eigenen Regeln dargestellt, nicht verherrlicht. Fiktive Namen, keine realen Personen/Familien, keine realen Hasssymboliken oder Abzeichen. Gewalt hat Folgen (Fahndung, Ruf, Profil). |

---

## 1. Systemlandkarte

```
                         ┌──────────────────────────────────────────────┐
                         │                Game (Autoload)               │
                         │  money · wanted_heat · armor      │
                         │  components (Inventar) · Signale · Save      │
                         └──────┬───────────────┬───────────────┬───────┘
                                │               │               │
        ┌───────────────────────▼──┐   ┌────────▼────────┐   ┌──▼─────────────────────┐
        │ BodySystem (4 Hz)       │   │ IntoxSystem     │   │ HeatService (4 Hz)     │
        │  Ausdauer, Verletzungen │◄──┤  Rausch/Kater   │   │  Sichtlinie, Verdacht, │
        │  Blutung, Regen         │   │  Kamera-FX      │   │  Täterbeschreibung     │
        └───────────┬─────────────┘   └────────┬────────┘   └──┬─────────────────────┘
                    │                          │               │  braucht
                    │                          │               ▼
        ┌───────────▼─────────────┐   ┌────────▼────────┐   ┌────────────────────────┐
        │ PlayerController        │   │ DayNight        │   │ ClothingSystem         │
        │  Tempo, Sprint, Zielen, │   │  fx_sat/fx_contrast   │  Slots, Werte, Look    │
        │  apply_damage, Kamera   │   │  (2-Hz-_apply)  │   │  → Beschreibung        │
        └───────────┬─────────────┘   └─────────────────┘   └──────────┬─────────────┘
                    │                                                  │
                    ▼                                                  ▼
        ┌─────────────────────────┐   ┌────────────────────┐   ┌────────────────────────┐
        │ FactionSystem (1 Hz)    │   │ FenceSystem        │   │ PropertySystem (1 Hz)  │
        │  Ruf, Kiez-Präsenz,     │──►│  Abgabeorte, Preise│──►│  Safehouses, Stash,    │
        │  Fraktions-NPCs         │   │  Aufpasser, Schnitt│   │  Abtauchen, Stash      │
        └───────────┬─────────────┘   └────────┬───────────┘   └────────────────────────┘
                    │                          │
                    ▼                          ▼
        ┌─────────────────────────┐   ┌────────────────────┐   ┌────────────────────────┐
        │ NpcAI / NpcPool         │   │ POIService /       │   │ MeleeLib / WeaponSystem│
        │  Reaktion, Aggression   │   │ KiezFon / HUD      │   │  Nahkampf vs. Schuss   │
        └─────────────────────────┘   └────────────────────┘   └────────────────────────┘

Datenfluss einer Straftat (Beispiel):
  Schlag → BodySystem (Verletzung) → NpcAI (Reaktion) → Game.add_crime(pos, kind)
       → HeatService (Zeugen? Beschreibung) → FactionSystem (Ruf, Spillover)
       → FenceSystem (Beute) → PropertySystem (Versteck, Stash) → nächste Entscheidung
```

**Schichtenregel:** Libs sind reine Statik (headless testbar, keine Nodes). Systeme sind dünne
Nodes mit Tick ≤ 4 Hz und einer Gruppe (`"body_system"` usw.). Systeme lesen einander über
Gruppen-Lookups oder `Game`-Signale; Libs dürfen andere Libs aufrufen, Systeme nie zyklisch.

---

## 2. Vorhanden vs. neu erfunden

| Bereich | **Vorhanden** (verifiziert im Repo) | **Neu** (dieser Entwurf) |
|---|---|---|
| Geld | `Game.money`, `add_money`, `spend_money`, `money_changed`; POI-Preise, Bestechung €300, Kaution `ArrestLib.fine_for` | Hehler zahlen Bargeld mit Schnitt — **kein** zweiter Kontostand (Nutzer-Entscheidung) |
| Inventar | `Game.components` (Schrott/Elektronik für Werkbank), `Game.weapon_locker`, Munition | Waren-Katalog `GoodsLib`, Traglast, Stash pro Immobilie |
| Fahndung | `wanted_heat` 0–100 → 0–5★, `PoliceLib.decay_rate` (30/45/60/75/90 s), Unterwasser ×3, Sperren ab 3★, Heli, SEK, `clear_wanted` (Bestechung/Heist-Versteck), `ArrestService` (Busted), `ProfileLib` (5 Stufen, Irredeemable permanent), `ProbationLib` | Sichtlinie, letzte bekannte Position, Täterbeschreibung, Verdacht, Zeugen-Faktor, Abtauchen im Versteck |
| Klamotten | `OutfitLib` (4 Farb-Looks, 1 Material für alle Rig-Teile), `Game.set_outfit`, Kleiderschrank-Spot (zyklisch) | 5 Slots, Stück-Katalog mit Werten, Stil-Tags, Sets, Look-Signatur, Trage-Visualisierung |
| Körper | `player.health` (0–100), `Game.armor`, `apply_damage(amount, hit_pos, dir, type, can_dismember)` mit Typen bullet/ram/fall/crash/explosion/kick, Schwimm-Ausdauer (`_swim_stamina`), Treffer-Stun, Ragdoll-Tod, Respawn | Ausdauer (Land), Verletzungen pro Region, Blutung, natürliche Regen, Verbandszeug/Schmerzmittel |
| Rausch | — | `IntoxLib`/`IntoxSystem`: 4 Substanzklassen, Kurven, Toleranz, Kater, Kamera-/Farb-FX |
| Gewalt | Tritt (`KICK_*`), 4 Schusswaffen (`AmmuLib`), Hitscan mit Streuung/Rückstoß, `emit_danger` (Passanten-Panik 45 m, Polizei 90 m), `add_crime` (Kill +25, Explosion +15, Raub +30) | Nahkampfmittel (Flasche/Rohr/Schlagstock/Schläger), Schusswaffen-Meldung (Heat-Floor 2★), Zeugen-Skalierung |
| Immobilien | `PropertyLib.CATALOG` (8 Objekte, 28k–180k €, Wochenrate, Verfall), `PropertySystem` (Kauf/Verkauf/Instandhaltung, **ein** aktives Safehouse), Upgrades Garage/Waffenkammer/Sanitätsstation/Deko, `SafehouseInterior` (Bett/Schrank/Kleiderschrank/TV), `GarageSystem` (Kiez-Garage per Telefon) | Jede Immobilie = Versteck, 3 Tier (Bude/Garage, Wohnung, Haus), Stash, Abtauch-Faktor |
| NPCs | `NpcAI` (ALLTAG/PANIK/FLUCHT/ANGRIFF/FOLLOW, `is_gang`, `is_police`, `is_noose`), `NpcPool` (16 Zivil, 5 Polizei), `NpcDummy` (POI-Leben), `GangSystem` (eigene Crew, max. 3) | `faction`-Feld, Ruf-/Kiez-Logik, Fraktions-Spawn (Cap 4), Kontakt-NPCs an Abgabeorten |
| Welt | `BerlinMap.DISTRICTS` (20 Bezirke + Ortsteile), `BerlinPOI.CATALOG` (40 POIs, 13 Typen, Layer-32-Interaktion), `SeasonLib` (4 Jahreszeiten), `LifeLib` (Dichte nach Uhrzeit), `DayNight` (2-Hz-`_apply`, Adjustment 1.08/1.12) | Kiez-Präsenz je Bezirk, Abgabeorte, Klamotten-/Apotheken-Verkauf, Lookout-Objekte |
| UI/Audio | HUD-Labels (4 Hz), KiezFon (Kontakte/Aufträge/Börse), Vollkarte, `UIIcons` (CC0), `SoundLib` (prozedurale `AudioStreamWAV`), `VoiceManager` | Statuszeile (Ausdauer/Verletzung/Rausch), Kiez-Tab, Karten-Marker, Herzschlag/Tinnitus/Schlag-Sounds (prozedural) |
| Persistenz | `Game.save_game`/`load_game` (`user://save.bin`, `SAVE_VERSION = 1`, 30-s-Autosave), `get_phaseNN_save_data`/`apply_phaseNN_save_data` | Neue optionale Blöcke `phase68`…`phase76`; Migration alter `outfit_id` |

**Namenskonflikt beachten:** `GangSystem` ist die *rekrutierbare Spieler-Crew* (Phase 10). Die drei
Fraktionen heißen im Code `Faction*` / „Kiez-Ruf", nie `Gang`.

---

## 3. Datenmodelle & Regeln

Alle Tabellen sind `const`/`static var` in einer `*_lib.gd` (reine Daten + Mathe, headless testbar).
Werte sind Startwerte für die Balance (Abschnitt 6) und bewusst klein gehalten.

### 3.1 Fraktionen & Kiez-Ruf

```gdscript
class_name FactionLib
extends RefCounted
## Eine Wahrheit für Fraktionen, Rufstufen, Kiez-Präsenz und Ruf-Änderungen.

const REP_MIN := -100.0
const REP_MAX := 100.0

const FACTIONS: Array[Dictionary] = [
    {"id": "neo",   "name": "Neo-Nazis",                "short": "NEO",  "color": Color(0.46, 0.40, 0.32),
     "desc": "Rechtes Milieu, harte Schläger, revierorientiert"},
    {"id": "links", "name": "Linksautonome",            "short": "LIN",  "color": Color(0.78, 0.16, 0.12),
     "desc": "Autonome Szene, Straßenkonfrontation, Gegenkultur"},
    {"id": "klan",  "name": "Arabischer Familienklan",  "short": "KLAN", "color": Color(0.86, 0.66, 0.22),
     "desc": "Organisierte Kriminalität: Schutz, Einfluss, illegale Geschäfte"},
]

## Symmetrische Beziehung: wie eine Rufänderung bei A auf B überschwappt.
## -1 = erbitterte Feinde, 0 = gleichgültig.
const RIVALRY := {
    "neo":   {"links": -1.0, "klan": -0.5},
    "links": {"neo": -1.0,   "klan": -0.2},
    "klan":  {"neo": -0.5,   "links": -0.2},
}
const SPILL := 0.5          # Anteil der eigenen Rufänderung, der über RIVALRY weitergereicht wird
const SPILL_CAP := 60.0     # Spillover kann nie „Verbündeter" werden

## Rufstufen (Grenzen inklusive).
const TIER_FEIND := -60.0       # <= : Todfeind
const TIER_UNERWUENSCHT := -20.0 # <= : unerwünscht
const TIER_AKZEPTIERT := 20.0   # >= : akzeptiert
const TIER_VERBUENDET := 60.0   # >= : Verbündeter
enum Tier { FEIND, UNERWUENSCHT, NEUTRAL, AKZEPTIERT, VERBUENDET }
```

**Wirkung je Stufe** (gilt für Fraktions-NPCs, Fraktions-Leistungen und Kontakte):

| | FEIND ≤ −60 | UNERWÜNSCHT −59…−20 | NEUTRAL −19…19 | AKZEPTIERT 20…59 | VERBÜNDET ≥ 60 |
|---|---|---|---|---|---|
| NPC im eigenen Kiez | Angriff auf Sicht (nachts sofort, tags nur bei Provokation/allein) | Pöbelei, verweigert Hilfe; Angriff bei Provokation | ignoriert | grüßt, warnt vor Polizei | hilft: kämpft bei Fahndung mit, verpetzt nicht |
| Preise für Fraktions-Leistungen | kein Handel | +30 % | ±0 | −10 % | −20 % |
| Hehler-Schnitt (Fraktions-Spots) | gesperrt | gesperrt | 30 % | 25 % | 18 % |
| Zugang | — | — | Basis-Spots | +1 Spot | alle Spots + Fraktions-Aufträge |
| Ruf-Ausweg | „Wiedergutmachung" (€) | „Wiedergutmachung" (€) | — | — | — |

**Kiez-Präsenz** (steuert, welche Fraktions-NPCs wo spawnen und wie stark der Kiez auf den Look reagiert):

```gdscript
## Bezirk -> Präsenz 0..1 (Rest = neutral). Schlüssel = BerlinMap.DISTRICTS[5].
const PRESENCE := {
    "Kreuzberg":        {"links": 0.55, "klan": 0.15},
    "Friedrichshain":   {"links": 0.50, "klan": 0.10, "neo": 0.05},
    "Neukölln":         {"klan": 0.45, "links": 0.25, "neo": 0.05},
    "Prenzlauer Berg":  {"links": 0.30},
    "Marzahn":          {"neo": 0.50},
    "Hellersdorf":      {"neo": 0.50},
    "Gropiusstadt":     {"neo": 0.40, "klan": 0.10},
    "Spandau":          {"neo": 0.35},
    "Moabit":           {"klan": 0.35},
    "Wedding":          {"klan": 0.30, "neo": 0.10},
    "Mitte":            {"klan": 0.20, "links": 0.10},
    "Schöneberg":       {"klan": 0.15, "links": 0.10},
    "Oberschöneweide":  {"klan": 0.10},
    # Charlottenburg, Tiergarten, Treptow, Grunewald, Wannsee, Müggelsee,
    # Köpenicker Forst, Umland: neutral (keine Einträge nötig)
}
```

**Ruf-Änderungen** (eine Tabelle, jeder Aufrufer geht über `FactionSystem.change(id, delta, reason)`):

| Aktion | Δ eigener Ruf | Spillover |
|---|---|---|
| Fraktionsmitglied verletzt | −12 | ×`RIVALRY` × 0.5 auf die anderen |
| Fraktionsmitglied getötet | −30 | ebenso |
| Fraktions-Spot überfallen / verraten | −20 | ebenso |
| Fraktions-Auftrag erfüllt | +18 | ebenso (Gegner verlieren) |
| Fraktions-Auftrag abgebrochen | −8 | — |
| Fraktionsmitglied gegen Polizei/Rivalen verteidigt | +10 | — |
| Verkauf an Fraktions-Hehler | +0,5 je €500 (max. +6 pro Deal) | — |
| Kiez-Konflikt gewonnen (Partei unterstützt) | +15 | Verlierer −10 |
| Eigener Stil im eigenen Kiez getragen (Interaktion) | +1 | — |
| Rivalen-Stil im Kiez getragen (Interaktion) | −2 | — |
| Wiedergutmachung (€1.500) | +25 (nur bis Stufe NEUTRAL) | — |

Regeln: Ruf wird auf [−100, +100] geklemmt; Spillover ist auf `SPILL_CAP` gedeckelt; kein Zeitverfall
(Ruf ist eine Entscheidungsbilanz, kein Timer). „Wiedergutmachung" ist das Anti-Frust-Ventil: wer
einmal Todfeind ist, kommt mit Geld oder Diensten wieder auf Neutral.

**Kiez-Vorherrschaft (dynamisch, leichtgewichtig):** je Bezirk ein Kontrollvektor
`control[district][faction]` (Start = `PRESENCE`). Fraktions-Aufträge und Kiez-Konflikte verschieben
Kontrolle um ±0,03; ein wöchentliches Zufallsereignis „Kiez-Konflikt" (zwei Fraktionen, ein Bezirk,
Spieler kann sich einmischen) verschiebt ±0,05. Kontrolle steuert Spawn-Mix und Aggressivität.
Kein Echtzeit-Tick: Berechnung nur bei Ereignissen und beim Speichern.

**Fraktions-NPCs:** `NpcAI` erhält `faction: String = ""`. `NpcPool` spawnt bei Präsenz ≥ 0,2 im
Bezirk des Spielers mit Wahrscheinlichkeit `presence` einen Fraktions-NPC **statt** eines Zivilisten
(Cap `MAX_FACTION := 4`, aus den 16 Zivil-Slots). Verhalten (1-Hz-Check nur bei Distanz < 25 m):
- `rep ≤ TIER_FEIND` und im eigenen Kiez → `ANGRIFF` (nachts/aggressiver Look sofort, sonst bei Provokation).
- `TIER_UNERWUENSCHT` → Pöbelei (Sprechblase), verweigert Hilfe, Angriff bei Provokation.
- `TIER_VERBUENDET` → schließt sich kurz an (wie `GangSystem`-Follow), greift Polizei an, wenn Fahndung ≥ 2★.
- Look-Abgleich: Stil des Spielers (3.3) verschiebt die Aggressions- und Sympathie-Schwelle.

**Fraktions-Aufträge:** Erweiterung des `MissionSystem`-Katalogs um `faction` + `min_rep`; Aufträge
erscheinen im KiezFon-Tab „Aufträge" erst ab `min_rep`. Typen bleiben dieselben (DELIVERY/TARGET/
SABOTAGE/ESCAPE). Beispiele (neutral formuliert): „Flugblätter verteilen" (LINKS), „Kiez-Runde
gehen" (NEO), „Schutzgeld kassieren" (KLAN), „Ware über die Spree" (KLAN, optional Boot).

### 3.2 Beute & Hehlerei

**Zwei klar getrennte Wertzustände** (Nutzer-Entscheidung 2026-12-07: **kein** Schwarzgeld-Konto,
**keine** Geldwäsche — Hehler zahlen Bargeld mit Schnitt):

| Zustand | Wo | Verwendung |
|---|---|---|
| **Beute / Schwarzware** | Inventar (`Game.components`, neue IDs) | nur an Abgabeorten verkäuflich; „heiße" Ware bei Busted weg |
| **Bargeld** | `Game.money` (unverändert) | überall (Läden, Bestechung, Kaution, Immobilien) |

```gdscript
class_name GoodsLib
extends RefCounted

const CARRY_BASE := 12      # Traglast in Stück (Rucksack +4)
const GOODS: Array[Dictionary] = [
    {"id": "scrap_metal", "name": "Schrott",                "base": 12,  "hot": 0, "cat": "schrott"},
    {"id": "copper",      "name": "Kupferkabel",            "base": 45,  "hot": 1, "cat": "schrott"},
    {"id": "electronics", "name": "Elektronik",             "base": 60,  "hot": 1, "cat": "technik"},
    {"id": "car_parts",   "name": "Kfz-Teile",              "base": 180, "hot": 2, "cat": "technik"},
    {"id": "cigarettes",  "name": "Zigaretten (unversteuert)", "base": 90, "hot": 1, "cat": "schmuggel"},
    {"id": "meds",        "name": "Apothekenware",          "base": 140, "hot": 2, "cat": "schmuggel"},
    {"id": "jewelry",     "name": "Juwelen",                "base": 900, "hot": 3, "cat": "beute"},
]
## hot: 0 = harmlos, 1 = verdächtig, 2 = Beweismittel, 3 = heiß (bei Busted konfisziert ab 2)
```

**Abgabeorte** (`FenceLib.SPOTS`, Layer-32-Interagierbare wie `SafehouseSpot`/`POIServicePoint`):

| id | Art | Bezirk | Fraktion | min. Ruf | kauft | Schnitt | Zuverlässigkeit | Aufpasser |
|---|---|---|---|---|---|---|---|---|
| `hof_kreuzberg` | Hinterhof | Kreuzberg | links | −19 | schrott, technik, beute | 30 % | 85 % | 18–24 h |
| `schrott_obsch` | Schrottplatz | Oberschöneweide | — | — | schrott, technik | 35 % | 95 % | nein |
| `spaeti_wedding` | Späti/Bar | Wedding | klan | −19 | alles (max. 5 Stück/Tag) | 45 % | 90 % | nein |
| `keller_fhain` | Untergrund | Friedrichshain | links | +20 | beute, schmuggel | 22 % | 70 % | 20–2 h |
| `klan_treff` | Klan-Treff | Neukölln | klan | 0 | alles | 18 % | 90 % | nein |
| `neo_treff` | Neo-Treff | Marzahn | neo | 0 | technik, schmuggel | 22 % | 80 % | 16–22 h |

Alle Spots zahlen **Bargeld** (`Game.add_money`); der Schnitt (18–45 %) ist der Preis für die Abnahme.

Positionen werden wie POIs gegen `BerlinPOI.blocks()`/Wasser/Straßenraster geprüft (Test: jeder Spot
liegt an Land, nicht im Gebäude, nicht auf Wasser; `layout_validator` läuft mit).

**Preisformel (reine Mathe, deterministisch):**

```gdscript
static func market_price(good_id: String, day: int, sold_recent: int) -> float:
    var base := float(GoodsLib.by_id(good_id)["base"])
    var trend := 1.0 + 0.18 * sin(float(day) * 0.9 + float(hash(good_id) % 628) / 100.0)  # ±18 %
    var saturation := maxf(0.6, 1.0 - 0.04 * float(sold_recent))                             # −4 % je Stück, Boden 60 %
    return base * trend * saturation

static func payout(price: float, cut: float, reliability_factor: float) -> int:
    return int(round(price * (1.0 - cut) * reliability_factor))
```

`sold_recent` = Stückzahl desselben Guts in den letzten 2 Spieltagen (Sättigung erholt sich).
Marktpreise sind im Hehler-Menü sichtbar („Kurs heute: 86 €"), damit die Entscheidung lesbar ist.

**Risiken (einfach und nachvollziehbar):**
- **Preisänderung:** Tageskurs ±18 %, Sättigung −4 % je verkauftem Stück (Boden 60 %). Wer alles
  auf einmal abstößt, verliert bis zu 40 % — wer verteilt, verdient mehr.
- **Aufpasser:** Zu `watch_hours` steht sichtbar ein Aufpasser (Parkplatz-PKW + stehende Person,
  aus `NpcDummy`/Prop-Pool) am Spot. Verkauf trotzdem → +25 Heat (1★+) und der Spot ist 2 Spieltage
  „verbrannt". Der Spieler kann warten, woanders hin oder den Aufpasser vorher vertreiben (Kosten: Ruf).
- **Zuverlässigkeit:** `reliability` < 100 % → Würfel: 70 % „schlechter Kurs" (×0,7 Auszahlung),
  20 % „Kontakt nicht da" (Spot 6 Spielstunden zu), 10 % „Polizei-Tipp" (+20 Heat) — nur bei
  Untergrund-Spots; Hinterhof/Schrottplatz haben nur den schlechten Kurs. Der Würfel ist über
  `(spot_id, day, visit_index)` geseedet (Tests reproduzierbar). Wiederholte Deals erhöhen die
  Zuverlässigkeit um +2 % pro Deal (bis 95 %).

**Keine Geldwäsche** (Nutzer-Entscheidung): Ware → Hehler → Bargeld mit Schnitt. Der Reiz liegt im
Schnitt- und Risikovergleich der Spots, nicht in einem zweiten Kontostand.

**Quellen für Ware:** Überfall auf Späti/Supermarkt (Kasse → teils Bargeld, teils Ware
`cigarettes`/`meds`/`electronics`), Schrott/Elektronik aus der Zerstörung und
Asservatenkammer (vorhanden), Kfz-Teile aus Werkstatt/Schrottplatz, Kupfer von zerstörten
Leitungen/Props. `scrap_metal`/`electronics` bleiben zusätzlich Werkbank-Material — Verkauf oder
Verbauen ist eine echte Entscheidung.

**Traglast:** `CARRY_BASE` 12 Stück (+4 mit Rucksack). Über der Traglast: keine Aufnahme mehr
(Hinweis „Traglast voll — abgeben oder ins Versteck"). Stash im Safehouse ist unbegrenzt (je Tier).

**Busted:** Ware mit `hot ≥ 2` wird konfisziert; Stash bleibt unangetastet; Bargeld nur Kaution wie
bisher. Der Heist bleibt unverändert (saubere Auszahlung, `phase24_test` unberührt).

### 3.3 Klamottensystem

```gdscript
class_name WardrobeLib
extends RefCounted

const SLOTS: Array[String] = ["top", "bottom", "head", "outer", "acc"]
## Stil-Tags: "zivil", "business", "neo", "links", "klan", "kriminal"
## Werte: warmth (Kälteschutz), mobility (Tempo-Faktor), armor (Nahkampf-Schutz 0..0.15),
## conspicuous (0..1 Blicke/Verdacht), conceal (0..1 Tarnung), carry (+Traglast), price (€).
const PIECES: Array[Dictionary] = [
    {"id": "top_tshirt",   "slot": "top",    "name": "T-Shirt",          "price": 15,  "warmth": 1, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.10, "conceal": 0.00, "style": "zivil",   "color": Color(0.80, 0.80, 0.78)},
    {"id": "top_hoodie",   "slot": "top",    "name": "Kapuzenpulli",     "price": 45,  "warmth": 3, "mobility": 1.00, "armor": 0.03, "conspicuous": 0.25, "conceal": 0.10, "style": "links",  "color": Color(0.16, 0.16, 0.18), "mesh": "hood"},
    {"id": "top_polo",     "slot": "top",    "name": "Polo-Shirt",       "price": 35,  "warmth": 2, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.08, "conceal": 0.00, "style": "zivil",   "color": Color(0.20, 0.30, 0.55)},
    {"id": "top_hemd",     "slot": "top",    "name": "Hemd",             "price": 55,  "warmth": 2, "mobility": 0.99, "armor": 0.00, "conspicuous": 0.05, "conceal": 0.00, "style": "business", "color": Color(0.90, 0.90, 0.92)},
    {"id": "bottom_jeans", "slot": "bottom", "name": "Jeans",            "price": 40,  "warmth": 2, "mobility": 0.98, "armor": 0.02, "conspicuous": 0.10, "conceal": 0.00, "style": "zivil",   "color": Color(0.18, 0.24, 0.38)},
    {"id": "bottom_cargo", "slot": "bottom", "name": "Cargohose",        "price": 60,  "warmth": 3, "mobility": 1.00, "armor": 0.03, "conspicuous": 0.20, "conceal": 0.00, "style": "neo",    "color": Color(0.32, 0.34, 0.26), "carry": 2},
    {"id": "bottom_jogging","slot": "bottom","name": "Jogginghose",      "price": 35,  "warmth": 2, "mobility": 1.03, "armor": 0.00, "conspicuous": 0.20, "conceal": 0.00, "style": "links",  "color": Color(0.22, 0.22, 0.24)},
    {"id": "bottom_anzug", "slot": "bottom", "name": "Anzughose",        "price": 90,  "warmth": 2, "mobility": 0.97, "armor": 0.00, "conspicuous": 0.05, "conceal": 0.00, "style": "business", "color": Color(0.12, 0.12, 0.14)},
    {"id": "head_none",    "slot": "head",   "name": "Ohne Kopfbedeckung", "price": 0, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.00, "conceal": 0.00, "style": "zivil",   "color": Color(0, 0, 0, 0)},
    {"id": "head_muetze",  "slot": "head",   "name": "Mütze",            "price": 12,  "warmth": 2, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.10, "conceal": 0.15, "style": "links",  "color": Color(0.60, 0.12, 0.10), "mesh": "cap"},
    {"id": "head_brille",  "slot": "head",   "name": "Sonnenbrille",     "price": 25,  "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.15, "conceal": 0.20, "style": "klan",   "color": Color(0.05, 0.05, 0.05), "mesh": "glasses"},
    {"id": "head_kapuze",  "slot": "head",   "name": "Kapuze hoch",      "price": 0,   "warmth": 1, "mobility": 0.99, "armor": 0.00, "conspicuous": 0.30, "conceal": 0.30, "style": "links",  "color": Color(0.16, 0.16, 0.18), "mesh": "hood_up"},
    {"id": "head_sturm",   "slot": "head",   "name": "Sturmhaube",       "price": 30,  "warmth": 2, "mobility": 0.99, "armor": 0.02, "conspicuous": 0.80, "conceal": 0.60, "style": "kriminal", "color": Color(0.08, 0.08, 0.08), "mesh": "mask"},
    {"id": "outer_none",   "slot": "outer",  "name": "Ohne Jacke",       "price": 0,  "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.00, "conceal": 0.00, "style": "zivil",   "color": Color(0, 0, 0, 0)},
    {"id": "outer_bomber", "slot": "outer",  "name": "Bomberjacke",      "price": 90,  "warmth": 4, "mobility": 0.99, "armor": 0.06, "conspicuous": 0.35, "conceal": 0.00, "style": "neo",    "color": Color(0.30, 0.33, 0.26), "mesh": "jacket"},
    {"id": "outer_leder",  "slot": "outer",  "name": "Lederjacke",       "price": 160, "warmth": 3, "mobility": 0.99, "armor": 0.08, "conspicuous": 0.30, "conceal": 0.00, "style": "klan",   "color": Color(0.14, 0.10, 0.08), "mesh": "jacket"},
    {"id": "outer_regen",  "slot": "outer",  "name": "Regenjacke",       "price": 60,  "warmth": 2, "mobility": 1.00, "armor": 0.02, "conspicuous": 0.10, "conceal": 0.05, "style": "zivil",   "color": Color(0.75, 0.70, 0.20), "mesh": "jacket"},
    {"id": "outer_daunen", "slot": "outer",  "name": "Daunenjacke",      "price": 120, "warmth": 6, "mobility": 0.96, "armor": 0.05, "conspicuous": 0.15, "conceal": 0.00, "style": "zivil",   "color": Color(0.25, 0.28, 0.34), "mesh": "jacket"},
    {"id": "outer_mantel", "slot": "outer",  "name": "Mantel",           "price": 220, "warmth": 5, "mobility": 0.95, "armor": 0.04, "conspicuous": 0.05, "conceal": 0.00, "style": "business", "color": Color(0.20, 0.20, 0.22), "mesh": "coat"},
    {"id": "acc_none",     "slot": "acc",    "name": "Ohne Accessoire",  "price": 0,  "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.00, "conceal": 0.00, "style": "zivil",   "color": Color(0, 0, 0, 0)},
    {"id": "acc_rucksack", "slot": "acc",    "name": "Rucksack",         "price": 35,  "warmth": 0, "mobility": 0.99, "armor": 0.00, "conspicuous": 0.20, "conceal": 0.00, "style": "links",  "color": Color(0.22, 0.26, 0.20), "mesh": "backpack", "carry": 4},
    {"id": "acc_kette",    "slot": "acc",    "name": "Goldkette",        "price": 300, "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.40, "conceal": 0.00, "style": "klan",   "color": Color(0.90, 0.72, 0.20), "mesh": "chain"},
    {"id": "acc_bauch",    "slot": "acc",    "name": "Bauchtasche",      "price": 15,  "warmth": 0, "mobility": 1.00, "armor": 0.00, "conspicuous": 0.30, "conceal": 0.00, "style": "zivil",   "color": Color(0.10, 0.10, 0.12), "mesh": "pouch", "carry": 1},
]
```

**Aggregatfunktionen (rein, getestet):**

```gdscript
static func warmth(equipped: Dictionary) -> int            # Summe
static func warmth_needed(season: int, hour: float) -> int # Winter 9, Herbst 6, Frühling 5, Sommer 2; nachts +2
static func cold_stress(equipped, season, hour) -> float   # clamp((needed - warmth) / 4, 0, 1)
static func mobility(equipped: Dictionary) -> float        # Produkt, geklemmt 0.90..1.05
static func armor(equipped: Dictionary) -> float           # 1 - Π(1 - a_i), gedeckelt 0.15
static func conspicuous(equipped: Dictionary) -> float     # Summe, geklemmt 0..1
static func conceal(equipped: Dictionary) -> float        # 1 - Π(1 - c_i), gedeckelt 0.8
static func carry_bonus(equipped: Dictionary) -> int
static func style_vector(equipped: Dictionary) -> Dictionary  # Anteil je Stil-Tag
static func dominant_style(equipped: Dictionary) -> String    # Gleichstand -> "zivil"
static func look_signature(equipped: Dictionary) -> Array[String]  # Slot-IDs in SLOTS-Reihenfolge
```

**Sets** (Presets + kleiner Bonus): `kiez` (Hoodie/Jeans/Mütze/Rucksack, −0,10 conspicuous),
`business` (Hemd/Anzughose/Mantel, −0,10 conspicuous, −5 % Preise), `tarnung` (T-Shirt/Jeans/
Kapuze/Regenjacke, +0,10 conceal), `neo_kiez`, `links_kiez`, `klan_kiez` (Stil-affin).
Migration: alte `outfit_id` (`kiez_blau`, `kreuzberg_rot`, `mitte_grau`, `neon_gruen`) → Set
`kiez`/`links_kiez`/`business`/`kiez` mit gleicher Farbe; `""` → `kiez`.

**Wirkung:**

| Funktion | Regel |
|---|---|
| **Erkennbarkeit** | `look_signature` ist der Kern der Täterbeschreibung (3.8). Wechsel = andere Signatur. `conceal` senkt die Zeugen-Sicherheit (Beschreibung unschärfer), `conspicuous` erhöht den Verdacht bei Cops. |
| **Milieu-Wirkung** | `dominant_style` im Kiez: eigener Stil → Sympathie (+1 je Interaktion), Rivalen-Stil → Feindseligkeit (−2, Aggressions-Schwelle sinkt). `business` → Rabatt in Läden, Zugang zu „seriösen" Kontakten; `kriminal` (Sturmhaube) → Zivilisten meiden, Cops werden aufmerksam, Zeugen beschreiben schlechter. |
| **Kälteschutz** | `cold_stress` > 0: Ausdauer-Regen ×(1 − 0,5·stress), leichtes Zittern (Ziel-Sway), ab 0,75 zusätzlich −0,3 HP/s bis 60 HP (nie tödlich). |
| **Bewegungsfreiheit** | `mobility` skaliert Lauf-/Sprint-Tempo und Mantle-Zeit. |
| **Nahkampfschutz** | `armor` reduziert nur Nahkampf-/Tritt-Schaden (max. 15 %), keine Kugeln (dafür `Game.armor`). |
| **Traglast** | `carry_bonus` addiert auf `GoodsLib.CARRY_BASE`. |

**Visualisierung (ohne Asset-Import):** `ClothingSystem` setzt pro Slot ein geteiltes
`StandardMaterial3D` (Farb-Cache) auf die passenden Rig-Teile (`HumanoidRig.parts` /
`GLBHumanoidRig._meshes` — Zuordnung body/head/thigh/shin ist beim GLB-Rig zu prüfen, Fallback:
ein Material + Aufsätze) und hängt ≤ 5 kleine Box-Meshes (Kapuze, Mütze, Brille, Maske, Jacke,
Rucksack, Kette) an die Bone-Pivots. Kosten: ≤ 6 zusätzliche Surfaces, nur am Spieler.

**Kauf/Wechsel:** Kleiderschrank im Safehouse (vorhandener Spot) öffnet ein Menü (Slots, Sets,
Kauf aus dem Katalog — Lieferung ins Versteck). KiezFon-Tab „Kiez“ zeigt den
aktuellen Look und die Werte. **Physische Klamottenläden (Phase 77, AP 9):** drei begehbare
POIs (`klamotten_neukoelln`, `klamotten_mitte`, `klamotten_kreuzberg`) mit eigenem Typ
`KLAMOTTEN`; das Laden-Menü (`POIService._clothes_buttons`) verkauft Stücke und Sets zum
Laden-Preis (`_price()`: Kiez-Ruf × Business-Look × Rausch), zieht Besessenes kostenlos an und
hat eine Kasse zum Knacken. `ClothingSystem.buy(piece_id, price = -1)` nimmt dafür den Endpreis
entgegen (`-1` = Katalogpreis, wie im Kleiderschrank).

### 3.4 Körperzustand, Verletzungen & Ausdauer

```gdscript
class_name BodyLib
extends RefCounted

const REGIONS: Array[String] = ["kopf", "torso", "arm_l", "arm_r", "bein_l", "bein_r"]
enum Kind { PRELLUNG, BLUTUNG, BRAND }
const INJURY_THRESHOLD := 12.0   # Schaden, ab dem eine Verletzung entsteht
const BLEED_FLOOR := 10.0        # Blutung entzieht nie unter 10 HP (kein Billig-Tod)
const STAMINA_MAX := 100.0
const EXHAUST_RECOVER := 30.0    # ab hier endet „erschöpft"
```

**Verletzungs-Datensatz:** `{"region": String, "kind": int, "sev": float}`; max. 2 pro Region
(gleiche Art wird verschmolzen, Schwere addiert, gedeckelt 1,0).

**Entstehung** (`BodyLib.injury_from_hit(amount, type, region_hint)`, aufgerufen aus
`PlayerController.apply_damage`):

| Schadenstyp | Region | Art | Schwere |
|---|---|---|---|
| `fall`, `crash` | Bein (ab 40 Schaden zusätzlich Torso) | Prellung | `clamp((amount − 12) / 60, 0.1, 1.0)` |
| `ram` | 60 % Bein, 40 % Torso | Prellung | ebenso |
| `bullet`, `explosion` | nächste Region zum `hit_pos` (über `rig.bones`) | Blutung | ebenso |
| `kick`, Nahkampf | Torso/Kopf | Prellung | ebenso, Kopf ×1,3 |

**Wirkung (spürbar, aber begrenzt):**

| Faktor | Formel |
|---|---|
| Tempo | `1 − 0,30 × max(bein_sev) − 0,05 × torso_sev` (min. 0,70); Humpel-Gangbild ab Bein ≥ 0,3 |
| Sprint-Kosten | `× (1 + 0,5 × bein_sev)` |
| Ziel-Sway | `+ 0,25 × max(arm_sev) + 0,30 × kopf_sev` |
| Nahkampf-Schaden | `× (1 − 0,20 × max(arm_sev))` |
| Blutungs-DPS | `Σ blutungs_sev × 1,2` (max. 2,0 HP/s), Untergrenze `BLEED_FLOOR` |
| Ausdauer-Regen | `× (1 − 0,3 × torso_sev) × (0,6 wenn Blutung)` |
| Kritisch (HP ≤ 20) | Herzschlag-Sound, Vignette +, Sättigung −0,04 (innerhalb der Test-Decke) |

**Heilung:** Zeit: Schwere −0,008/s (≈ 2 min real je 1,0), ×2,5 in Ruhe (stehend, Ausdauer > 50),
×4 im Safehouse; Blutung heilt **nicht** von selbst. Mittel: **Verbandszeug** (stillt Blutung,
−0,35 Schwere), **Schmerzmittel** (90 s: alle Verletzungs-Mali × 0,3), **Krankenhaus** (vorhanden:
€40/€120 → volle HP + alle Verletzungen weg), **Bett** (vorhanden: 6 h → alles weg).
Natürliche HP-Regen: +0,5 HP/s bei Ausdauer > 50 und ohne Blutung bis Deckel 60 (100 ohne
Verletzungen) — das Basisspiel hat bisher keine Regen.

**Ausdauer (Land):** Kosten: Sprint 9/s, Sprung 5, Tritt 7, Nahkampf-Hieb 6–10, Mantle 4.
Regen: Stehen 16/s, Gehen 11/s, Sprint 0; 0,8 s Karenz nach Belastung. Modifikatoren: Kälte,
Verletzung, Rausch (3.5). **Erschöpfung** (Ausdauer 0 bis wieder 30): kein Sprint, Tempo × 0,85,
Nahkampf × 0,7, Ziel-Sway + 0,15. Die vorhandene Schwimm-Ausdauer (`_swim_stamina`) bleibt
unangetastet (eigener Pool, Phase-Tests).

**Andockpunkte:** `PlayerController` (Tempo-Multiplikator, Sprint-Gate, Sway in
`get_shake_offset`, `apply_damage` → `BodySystem.on_hit`), `SafehouseSpot` (Bett/Medstation),
`POIService` (Krankenhaus, Kauf von Verbandszeug/Schmerzmittel), HUD-Statuszeile.

### 3.5 Drogenrausch & Kater

```gdscript
class_name IntoxLib
extends RefCounted

## Effekt-Schlüssel: speed (Tempo ±), stamina_regen (±), stamina_cost (±), pain (0..1 Unterdrückung
## der Verletzungs-Mali), spread (Waffen-Streuung ±), melee (Nahkampf-Schaden ±), aggro (Aggression ±),
## social (Preise/Sympathie ±), sway (Kamera), fov (Grad), sat/contrast (Environment-Offset),
## vignette (Alpha-Offset).
const SUBSTANCES: Array[Dictionary] = [
    {"id": "alk_bier",    "name": "Sternburg Export",       "class": "alkohol",  "price": 2,  "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},  "onset": 6.0,  "peak": 40.0,  "duration": 150.0, "comedown": 75.0,
     "fx": {"speed": -0.03, "stamina_regen": -0.15, "pain": 0.7, "spread": 0.15, "melee": 0.10, "sway": 0.25, "social": 0.15, "fov": -1.0, "sat": -0.03, "vignette": 0.05},
     "down": {"stamina_regen": -0.35, "spread": 0.05, "vignette": 0.15, "speed": -0.04, "sat": -0.02}},
    {"id": "alk_korn",    "name": "Korn",                   "class": "alkohol",  "price": 4,  "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},  "onset": 4.0,  "peak": 60.0,  "duration": 180.0, "comedown": 110.0,
     "fx": {"speed": -0.05, "stamina_regen": -0.25, "pain": 0.6, "spread": 0.25, "melee": 0.15, "sway": 0.40, "social": 0.20, "fov": -2.0, "sat": -0.05, "vignette": 0.10},
     "down": {"stamina_regen": -0.45, "spread": 0.08, "vignette": 0.25, "speed": -0.06, "sat": -0.03}},
    {"id": "beruhigung",  "name": "Beruhigungstabletten",   "class": "sedativ",  "price": 18, "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},  "onset": 12.0, "peak": 120.0, "duration": 240.0, "comedown": 45.0,
     "fx": {"speed": -0.06, "stamina_regen": -0.20, "pain": 0.5, "spread": -0.20, "sway": 0.05, "social": 0.05, "fov": -3.0, "sat": -0.05, "vignette": 0.10},
     "down": {"spread": 0.08, "sway": 0.10, "stamina_regen": -0.10}},
    {"id": "koffein",     "name": "Koffein-Tabletten",      "class": "stimulans","price": 6,  "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},  "onset": 5.0,  "peak": 60.0,  "duration": 150.0, "comedown": 20.0,
     "fx": {"stamina_regen": 0.25, "spread": 0.04, "fov": 1.0},
     "down": {"stamina_regen": -0.15}},
    {"id": "tabak",       "name": "Zigaretten (Schachtel)", "class": "stimulans","price": 8,  "policy": {"use_illegal": false, "purchase_channels": ["retail"], "confiscate_on_arrest": false},  "onset": 1.0,  "peak": 12.0,  "duration": 60.0,  "comedown": 18.0,
     "fx": {"stamina_regen": -0.05, "sway": 0.04},
     "down": {"stamina_regen": -0.03}},
    {"id": "speed",       "name": "Speed",                  "class": "stimulans","price": 35, "policy": {"use_illegal": true, "purchase_channels": ["fence"], "confiscate_on_arrest": true}, "onset": 3.0,  "peak": 90.0,  "duration": 200.0, "comedown": 60.0,
     "fx": {"speed": 0.08, "stamina_regen": 0.50, "stamina_cost": -0.20, "pain": 0.4, "spread": 0.08, "melee": 0.15, "aggro": 0.30, "sway": 0.08, "fov": 4.0, "contrast": 0.03},
     "down": {"stamina_regen": -0.50, "speed": -0.06, "sat": -0.04, "vignette": 0.20, "sway": 0.10}},
    {"id": "pille",       "name": "Pille",                  "class": "party",    "price": 40, "policy": {"use_illegal": true, "purchase_channels": ["fence"], "confiscate_on_arrest": true}, "onset": 15.0, "peak": 150.0, "duration": 300.0, "comedown": 120.0,
     "fx": {"speed": 0.02, "stamina_cost": -0.30, "pain": 0.3, "spread": 0.12, "social": 0.40, "sway": 0.20, "fov": 6.0, "sat": 0.02, "contrast": -0.02},
     "down": {"stamina_regen": -0.60, "speed": -0.05, "sat": -0.06, "vignette": 0.25}},
]
```

**Kurven (rein):** `level(t)` = Anstieg über `onset` (smoothstep), Plateau 1,0 über `peak`, linearer
Abfall über `duration` auf 0. Danach `down(t)`: Anstieg auf 1 über 25 % von `comedown`, Abfall auf 0.
Der Effektvektor ist `Σ level_i × fx_i + Σ down_i × down_i_fx`, hart geklemmt auf
`speed ∈ [−0.15, +0.15]`, `spread ∈ [−0.30, +0.50]`, `fov ∈ [−5, +8]`,
`sat ∈ [−0.10, +0.02]` (Decke 1,10), `contrast ∈ [−0.08, +0.05]` (Decke 1,20),
`vignette ∈ [0, 0.45]`, `sway ∈ [0, 0.60]`.

**Toleranz:** je Klasse +0,2 pro Dosis innerhalb von 6 Spielstunden (max. 0,6), −0,1 je Spielstunde.
Wirkung × (1 − Toleranz) (min. 40 %), Kater-Dauer × (1 + Toleranz). Verhindert Dauer-Spam, bestraft
aber nicht dauerhaft.

**Mischrausch:** ≥ 3 aktive Substanzen → zusätzlich `spread +0.20`, `sway +0.30`,
`stamina_regen −0.30`, Hinweis „Mischrausch — Kopf schwirrt". Keine Überdosis, kein Tod.
Speed bei HP < 25: einmalig −5 HP.

**Bezug:** Alkohol/Koffein/Zigaretten im Späti (Bier auch Döner), Beruhigung im Supermarkt,
Speed/Pille über Untergrund- und Klan-Kontakte (Fence-Kanal, strafbare Einnahme und Beschlagnahme laut Policy). Tabak-Kurven sind
abstrahierte Spielwerte und keine medizinische Aussage. Bei Busted greift je Eintrag
`confiscate_on_arrest`, unabhängig von strafbarer Einnahme oder Erwerbskanal.

**Präsentation innerhalb des iGPU-Gesetzes:**

| Effekt | Umsetzung | Mehrkosten |
|---|---|---|
| FOV | Offset auf `_fov_target` im `PlayerController` | 0 |
| Sway/Rollen | additiv zu `Game.get_shake_offset` (Sinus, keine Noise-Allokation) | 0 |
| Farbe | `DayNight.fx_sat`/`fx_contrast` (neue Felder, in `_apply()` addiert; 2 Hz) | 0 (Adjustment existiert) |
| Vignette | `modulate.a` der vorhandenen Vignette-`TextureRect` | 0 (1 Draw Call existiert) |
| Tönung | 1 `ColorRect` (Muster `_water_tint`) | 1 Draw Call |
| Audio | prozedurale Streams in `SoundLib` (Herzschlag, Tinnitus, Atem) | 0 GPU |

Kein Shader, kein Screen-Read, kein Glow/Blur — sonst greift das Audit.

### 3.6 Gewalt: Nahkampf vs. Schusswaffen

```gdscript
class_name MeleeLib
extends RefCounted

const MELEE: Array[Dictionary] = [
    {"id": "fists",    "name": "Fäuste",            "damage": 14.0, "range": 1.6, "arc": 0.60, "cooldown": 0.45, "stamina": 6.0,  "knock": 3.0, "durability": -1, "noise": 8.0,  "heat": 4.0, "kind": "blunt", "price": 0},
    {"id": "flasche",  "name": "Flasche",           "damage": 22.0, "range": 1.7, "arc": 0.55, "cooldown": 0.60, "stamina": 7.0,  "knock": 2.0, "durability": 3,  "noise": 14.0, "heat": 6.0, "kind": "blunt", "price": 2},
    {"id": "rohr",     "name": "Rohr",              "damage": 30.0, "range": 2.0, "arc": 0.70, "cooldown": 0.75, "stamina": 9.0,  "knock": 5.0, "durability": 40, "noise": 16.0, "heat": 8.0, "kind": "blunt", "price": 0},
    {"id": "stock",    "name": "Schlagstock",       "damage": 26.0, "range": 2.0, "arc": 0.65, "cooldown": 0.55, "stamina": 8.0,  "knock": 4.0, "durability": 80, "noise": 12.0, "heat": 6.0, "kind": "blunt", "price": 180},
    {"id": "schlaeger","name": "Baseballschläger",  "damage": 34.0, "range": 2.2, "arc": 0.75, "cooldown": 0.85, "stamina": 10.0, "knock": 7.0, "durability": 60, "noise": 18.0, "heat": 8.0, "kind": "blunt", "price": 220},
]
```

**Nahkampf-Design:** wuchtig, alltagstauglich, leise. Jeder Treffer: Schaden, Rückstoß-Impuls
(`knock` m/s, NPC taumelt/ragdollt wie beim Tritt), `Game.add_shake`, prozeduraler Schlag-Sound,
Blut-Effekt aus `Gore`. Ausdauer-Kosten je Hieb; bei Erschöpfung × 0,7 Schaden. Haltbarkeit:
Flasche zerbricht nach 3 Treffern, Rohr/Schläger verschleißen. Lärm-Radius 8–18 m (Panik nur in
der Nähe), Heat je Treffer 4–8 (Zeugen-Faktor aus 3.8). Improvisierte Mittel: Flasche (Späti/Kneipe
kaufen), Rohr (an Schrottplatz/Industrie-POI aufnehmen) — beides ohne Waffenschein-Bürokratie.

**Schusswaffen:** seltener, lauter, gefährlicher, schneller Polizei — als Werkzeug/Spielzeug
nutzbar. Neue Regeln:
- **Schusswaffen-Meldung:** erster Schuss einer Episode mit Zeugen +12 Heat, jeder weitere +2
  (max. +20 je Episode); `gun_alert_s` = 90 s. Solange `gun_alert_s > 0`, gilt ein Heat-Floor von
  40 (2★): `wanted_heat = max(wanted_heat, 40)` in `Game._process` (nur wenn > 0 — Tests mit
  `gun_alert_s = 0` bleiben unverändert).
- Kill +25 (vorhanden), Explosion +15 (vorhanden), Sperren/Heli/SEK ab 3★/4★ (vorhanden).
- Munition bleibt knapp (Preis/Nachladen vorhanden), Waffe bei Busted weg (Asservatenkammer €150).

**Konsequenzen moderat:** Kaution `min(Geld, 100 × Level)` (vorhanden), Waffe wieder auslösbar,
Wagen aus der Verwahrstelle (€250), Bewährung (vorhanden), heiße Ware (3.2).
Kein Vermögensverlust über die Kaution hinaus, kein Fähigkeitsverlust, kein Permadeath.

### 3.7 Immobilien als Verstecke (Safehouses)

**Jede gekaufte Immobilie ist ein Versteck.** Bisher ist nur `safehouse_id` aktiv (ein Interior).
Neu: `PropertySystem` verwaltet `_interiors: Dictionary` (id → `SafehouseInterior`), gestreamt nach
Nähe (aufbauen < 60 m, abbauen > 90 m, wie POIs). `safehouse_id` bleibt als „Startpunkt/Respawn"
erhalten (Vertrag aus Phase 15).

**Neue Katalog-Einträge** (`PropertyLib.Kind` am **Ende** erweitert: `BUDE, GARAGE, HAUS`; je
Eintrag ein passender `BerlinPOI`-Eintrag mit `size`, damit `SafehouseInterior.setup()` wie bisher
arbeitet):

| id | Name | Art | Bezirk | Preis | Wochenrate | Zweck |
|---|---|---|---|---|---|---|
| `prop_bude_neukoelln` | Hinterhof-Bude | BUDE | Neukölln | €7.500 | 0 | Einstiegs-Versteck |
| `prop_garage_kreuzberg` | Garage am Landwehrkanal | GARAGE | Kreuzberg | €12.000 | 0 | Auto + Stash |
| `prop_wohnung_charlotte` | Altbau-Apartment | WOHNUNG | Charlottenburg | €85.000 | €1.600 | Mittelklasse |
| `prop_villa_grunewald` | Stadtvilla | HAUS | Grunewald | €320.000 | 0 | Endgame-Versteck |

> **Entschieden (2026-12-07):** ja, mit vier neuen Objekten. `tests/phase22_test.gd` prüft aktuell
> `CATALOG.size() != 8` → die Zahl wird im selben Commit auf 12 angepasst; `phase15_test` (`>= 6`)
> bleibt gültig.

**Tier-Funktionen:**

| Tier | Stash | Kleiderschrank | Bett | Garage | Abtauch-Faktor |
|---|---|---|---|---|---|
| 1 — Bude/Garage | 20 | nur mit Upgrade | Schlafsack 3 h (speichert) | Garage: 1 (vorhandenes Upgrade) | ×2 |
| 2 — Wohnung | 40 | ja | 6 h | Upgrade | ×3 |
| 3 — Haus | 80 | ja | 8 h | 2 | ×4 |
| Business (Kneipe/Späti/Club/Werkstatt/Hangar) | 30 | ja | 6 h | — | ×2 |

**Funktionen je Versteck (klarer Nutzen):**
- **Abtauchen:** im Versteck (≤ 8 m um den Innenraum) und seit ≥ 5 s ohne Cop-Sichtlinie →
  Wanted-Decay × Tier-Faktor; bei ≤ 2★ ist die Fahndung in wenigen Sekunden weg. Wer beim
  Betreten gesehen wird, bekommt keinen Bonus.
- **Klamotten wechseln:** Kleiderschrank (3.3) — setzt zugleich die Täterbeschreibung zurück.
- **Beute lagern:** neue Kiste (`SafehouseSpot.kind = "stash"`) mit ±-Transfer-Menü; Stash ist
  bei Busted sicher.
- **Heilen/Erholen:** Bett (vorhanden) heilt HP + Verletzungen + Ausdauer, lässt Rausch ausklingen
  (Zeit vergeht: Miete, Kurse, Fahndung).
- **Speichern:** Bett (vorhanden) + Autosave.
- **Garage:** vorhandenes Upgrade; `GarageSystem` (Kiez-Garage per Telefon) bleibt.

Geldwäsche entfällt (kein Schwarzgeld-Konto, Nutzer-Entscheidung).

### 3.8 Fahndung & Abtauchen

```gdscript
class_name HeatLib
extends RefCounted

const VISION_DAY := 60.0
const VISION_NIGHT := 40.0
const VISION_FOV_DEG := 140.0
const VISION_NEAR := 8.0          # Rundumsicht
const SEEN_HIDE_DELAY := 5.0      # s ohne Sichtlinie, bis „abgetaucht" gilt
const SIMILARITY_HIT := 0.8       # ab hier gilt der Look als „derselbe Täter"
const RECOGNIZE_HEAT_CAP := 60.0  # Wiedererkennung kostet höchstens 3★

static func slot_weight(slot: String) -> float        # top 0.35, head 0.25, bottom 0.20, outer 0.15, acc 0.05
static func similarity(a: Array, b: Array) -> float   # Σ Gewicht gleicher Slots (fehlende zählen als „unbekannt" = 0)
static func suspicion_rate(sim, conspicuous, conceal, same_district, confidence, dist, level) -> float
static func witness_factor(cops: int, civs: int) -> float  # ≥1 Cop oder ≥2 Zivilisten: 1.0; 1 Zivilist: 0.5; keine: 0.25
```

**Zustand** (`HeatService`, 4 Hz, Gruppe `"heat_service"`):

```gdscript
var seen: bool = false             # aktuell Sichtlinie eines Cops
var unseen_s: float = 999.0        # s seit letztem Sichtkontakt
var lkp: Vector3                   # letzte bekannte Position
var description: Dictionary = {}   # {"look": Array, "vehicle": String, "confidence": float, "district": String, "heat": float}
var suspicion: float = 0.0         # 0..1 Verdacht bei abweichendem Look
var hidden: bool = false           # in eigenem Versteck
```

**Regeln:**
1. **Sichtlinie:** je Tick für jeden Polizei-NPC (≤ 5) in Reichweite (60 m tags / 40 m nachts),
   innerhalb ±70° der Blickrichtung oder < 8 m, ein Raycast Kopf → Spieler-Brust. `seen = true`
   → `unseen_s = 0`, `lkp` = Spielerposition, Beschreibung wird mit dem aktuellen Look/Fahrzeug
   aktualisiert (Confidence +0,25 je Sichtung, max. 1,0; `conceal` senkt sie).
2. **Kein Decay bei Sicht ab 2★** (Nutzer-Entscheidung 2026-12-07): `seen` und `wanted_level ≥ 2`
   → kein Wanted-Abbau; bei 1★ klingt die Fahndung wie bisher rein zeitlich ab. Ohne Sicht →
   `PoliceLib.decay_rate(level)` wie bisher, × Unterwasser 3 (vorhanden), × Abtauch-Faktor im
   Versteck (3.7).
3. **Suche:** Cops ohne Sicht laufen zur `lkp` und suchen dort (Ziel-Wechsel in
   `NpcAI._pick_police_target`: gesehen → Spieler, sonst → `lkp`); `NpcPool` spawnt Cops um die
   `lkp` statt um den Spieler, wenn dieser nicht gesehen wird.
4. **Täterbeschreibung & Verdacht:** nach einer Straftat mit Zeugen bleibt die Beschreibung
   gespeichert (auch wenn Wanted auf 0 fällt). Sieht ein Cop den Spieler, gilt
   `similarity(aktueller Look, Beschreibung) ≥ 0.8` → Wiedererkennung: `suspicion` füllt sich in
   ~1,5 s → Wanted springt auf `min(description.heat, 60)`. Bei geringer Ähnlichkeit (Klamotten
   gewechselt, anderes Fahrzeug, zu Fuß statt im gesuchten Wagen) füllt sich der Verdacht nur
   langsam (Basis 12 s, ×0,5 außerhalb des Tatbezirks, ×(1 + 1,5·conspicuous), −25 % je 0,1
   `conceal`) und klingt ohne Sicht mit 0,05/s ab.
5. **Zeugen:** `Game.add_crime(amount, pos, kind)` (neue optionale Parameter, alte Aufrufer
   unverändert): `kind` in `["assault", "gunfire", "robbery", "vandalism"]` → Heat ×
   `witness_factor`; Beschreibung wird nur mit Zeugen angelegt. Kills bleiben +25 (Leichenfund),
   legen aber ebenfalls eine Beschreibung an, wenn Zeugen da waren.
6. **Fahrzeug:** `description.vehicle` = Modell + Lack des Tatfahrzeugs; Wechsel des Wagens
   (oder Aussteigen) senkt die Ähnlichkeit wie ein Klamottenwechsel.
7. **Versteck:** `hidden` (3.7) → schnellerer Decay; Kleiderschrank löscht die Beschreibung.

**HUD:** vorhandene Wanted-Anzeige + neue Zeile: „GESUCHT: schwarze Jacke, rote Mütze · roter
Kombi" (nur Slots mit Confidence ≥ 0,5) und „VERDACHT ▮▮▯▯▯", solange ein Cop prüft. Der Spieler
sieht damit immer, was er ändern muss.

---

## 4. Spielschleifen

**4.1 Fraktionen & Kiez-Ruf**
Aktion: Fraktions-Auftrag annehmen oder ein Fraktionsmitglied angreifen → Zustand: Ruf +18 /
−12, Spillover auf Rivalen, Kiez-Kontrolle ±0,03 → Belohnung/Gegenreaktion: Zugang zu Spots,
Rabatt, Schutz — oder Angriff auf Sicht, Pöbelei, gesperrte Hehler → nächste Entscheidung: für
wen arbeiten, wo einkaufen/verkaufen, welchen Look tragen.

**4.2 Beute & Hehlerei**
Aktion: Raub/Schrott sammeln → Zustand: Ware im Inventar (Traglast, heiß = Beweismittel) →
Belohnung/Gegenreaktion: Verkauf am Abgabeort nach Tageskurs gegen Bargeld, Schnitt,
Aufpasser-/Zuverlässigkeits-Risiko, Ruf beim Hehler → nächste Entscheidung: welchen Spot, wie
viel auf einmal, was im Versteck lagern.

**4.3 Klamotten**
Aktion: Look wählen (Kiez, Business, Tarnung, Fraktions-Stil) → Zustand: Wärme, Beweglichkeit,
Nahkampfschutz, Auffälligkeit, Tarnung, Stil-Vektor → Belohnung/Gegenreaktion: bessere Preise/
Sympathie, weniger Verdacht, Kälteschutz — oder Blicke, Feindseligkeit im Rivalen-Kiez, langsamer
→ nächste Entscheidung: vor der Tat tarnen, nach der Tat wechseln, im Kiez den passenden Stil tragen.

**4.4 Körper & Verletzungen**
Aktion: kämpfen, springen, stürzen, rennen → Zustand: Ausdauer sinkt, Verletzung (Humpeln,
Ziel-Sway, Blutung), Erschöpfung → Belohnung/Gegenreaktion: Sieg/Beute — oder langsamer, verwundbar,
Heilung durch Ruhe/Verband/Schmerzmittel/Krankenhaus/Bett → nächste Entscheidung: weiterkämpfen,
sich zurückziehen, ins Versteck, zum Arzt.

**4.5 Rausch**
Aktion: Substanz nehmen (Alkohol, Beruhigung, Stimulanz, Party) → Zustand: Rausch-Kurve
(Tempo, Schmerz, Präzision, Farbe/Kamera, Aggression) → Belohnung/Gegenreaktion: kurz stärker,
ruhiger, schmerzfrei — dann Kater (Ausdauer, Stimmung) und Toleranz → nächste Entscheidung:
nachlegen (Toleranz/Mischrausch) oder ausnüchtern (Bett, Zeit).

**4.6 Gewalt**
Aktion: Nahkampf (Fäuste/Flasche/Rohr/Schläger) oder Schusswaffe → Zustand: Schaden, Knockback,
Lärm, Heat (Zeugen), Ausdauer-Kosten → Belohnung/Gegenreaktion: Beute/Ruf/Schutz — oder Fahndung,
Verletzung, Verhaftung (Kaution, Waffe weg, heiße Ware weg) → nächste Entscheidung: abtauchen,
Klamotten wechseln, Bestechung, Versteck.

**4.7 Immobilien**
Aktion: Immobilie kaufen → Zustand: Versteck mit Stash, Kleiderschrank, Bett, Garage →
Belohnung/Gegenreaktion: Fahndung klingt schneller ab, Ware sicher, Erholung, Speichern,
Mieteinnahmen (mit Instandhaltung) → nächste Entscheidung: welche Immobilie, welches Upgrade.

**4.8 Fahndung & Abtauchen**
Aktion: Straftat (mit/ohne Zeugen) → Zustand: Heat, Beschreibung (Look/Fahrzeug), letzte bekannte
Position → Belohnung/Gegenreaktion: Flucht gelingt, wenn Sichtlinie gebrochen, Look/Fahrzeug
gewechselt, Bezirk verlassen, Versteck erreicht — sonst Wiedererkennung, Festnahme oder Tod →
nächste Entscheidung: wechseln, verstecken, bestechen, abwarten.

---

## 5. Querverbindungen (Einfluss-Matrix)

| Auslöser ↓ / wirkt auf → | Ruf | Beute/Geld | Klamotten | Körper | Rausch | Fahndung | Immobilien |
|---|---|---|---|---|---|---|---|
| Fraktionsmitglied angegriffen | −12, Spillover | — | — | Treffer-Verletzung möglich | Aggression ↑ | Heat + Zeugen | — |
| Fraktions-Auftrag erfüllt | +18, Kontrolle | Bargeld + Ware | — | Ausdauer-Verbrauch | — | ggf. Heat | — |
| Verkauf am Abgabeort | +0,5/€500 (Fraktions-Spot) | Bargeld abzgl. Schnitt, Sättigung | — | — | — | Aufpasser/Tipp → Heat | Stash frei |
| Klamottenwechsel | ±1/Interaktion je Stil | — | neue Signatur | Wärme/Schutz | — | Beschreibung gelöscht | Kleiderschrank nötig |
| Sturz/Treffer | — | — | — | Verletzung, Blutung | Schmerz dämpft | — | Bett/Medstation heilt |
| Substanz genommen | `social`/`aggro` | — | — | Ausdauer, Schmerz | Kurve + Kater | Verdacht ↑ (auffällig) | Bett klingt aus |
| Schusswaffe abgefeuert | − (Zeugen, Opfer) | — | — | Rückstoß, Ausdauer | — | +12, Floor 2★, Beschreibung | — |
| Busted | −8 (Auftrag abgebrochen) | Kaution, heiße Ware weg | — | HP voll | illegale Substanzen weg | Wanted 0, Bewährung | Stash sicher |
| Im Versteck | — | Stash | Wechsel | Heilung | Ausklingen | Decay ×2–4 | Einnahmen laufen |

---

## 6. Balance-Leitplanken („nicht zu bestrafend")

| Thema | Deckel / Ausweg |
|---|---|
| **Geld** | Kaution = `min(Geld, 100 × Level)` (vorhanden). Heiße Ware bei Busted weg, Stash sicher. Hehler-Schnitt 18–45 % — kein Totalverlust, kein zweiter Kontostand. |
| **Tod** | Kein Geldverlust (vorhanden). Verletzungen/Rausch weg, Respawn am Safehouse. |
| **Verletzungen** | Max. 1,0 Schwere, heilen in ≈ 2 min real (Ruhe ×2,5, Safehouse ×4) oder sofort per Verband/Schmerzmittel/Krankenhaus (€40). Blutung nie unter 10 HP. |
| **Ausdauer** | Erschöpfung endet bei 30 Ausdauer (≈ 3 s Stehen). Kein dauerhafter Malus. |
| **Rausch** | Kater ≤ 2 min real, klingt von selbst ab. Toleranz mindert Wirkung auf min. 40 %, erholt sich. Kein Sucht-/Entzugsmodell, keine Überdosis. |
| **Ruf** | Auf [−100, +100] geklemmt, kein Zeitverfall. Spillover kann nie Verbündete schaffen. „Wiedergutmachung" (€1.500 → +25 bis Neutral) und Aufträge führen aus der Feindschaft. |
| **Fahndung** | Wiedererkennung kostet höchstens 3★. Zeugenlose Taten kosten nur 25 % Heat. Versteck löscht ≤ 2★ in Sekunden. Bestechung (€300) wie bisher. Decay-Stopp bei Sicht erst ab 2★. |
| **Markt** | Kurs ±18 %, Sättigung Boden 60 %, erholt sich in 2 Tagen. |
| **Irredeemable** (vorhanden, permanent) | Bleibt unverändert. Fraktionen bieten Schutz und Zugang, ohne die Regel anzufassen. |
| **Lernkurve** | HUD zeigt Klartext: „GESUCHT: schwarze Jacke, rote Mütze", „Aufpasser am Hof", „Kurs heute 86 €". |

---

## 7. Externe Komponenten (GitHub-only)

**Ergebnis: keine einzige externe Pflichtabhängigkeit.** Alle Systeme nutzen vorhandene
Bausteine (MatLib, SoundLib, POI-Layer-32-Interaktion, `Game`-Save, `NpcPool`, `MissionSystem`,
KiezFon-UI, `UIIcons`). Es werden keine Assets, Addons, Plugins oder Bibliotheken importiert —
das hält die Projektkonvention „100 % prozedural, kein Bloat" und das iGPU-Budget intakt.

**Verifizierte Muster-Repos** (GitHub-API, 2026-12-07; Lizenz am Repo geprüft). Wie in
`docs/GITHUB_RESEARCH.md` gilt: **nur Muster/Ideen adaptieren, kein Code- oder Asset-Import.**

| Repo | Lizenz | Stand | Wofür (nur Muster) |
|---|---|---|---|
| [dgm55/open-theft-auto](https://github.com/dgm55/open-theft-auto) | MIT | aktiv | Wanted-Abbau am Safehouse, Ökonomie (im Repo schon referenziert) |
| [mehulkapadia5/open-theft-auto](https://github.com/mehulkapadia5/open-theft-auto) | MIT | 19 ★ | GTA-Sandbox in reinem GDScript: Wanted/Polizei, Shops, Fahrzeuge |
| [gamespice-platform/economy](https://github.com/gamespice-platform/economy) | MIT | aktiv | Geld/Shop/Buy-Window (im Repo schon referenziert) |
| [gamespice-platform/npc-ai](https://github.com/gamespice-platform/npc-ai) | MIT | aktiv | Squad-/Ziel-Logik für Fraktions-NPCs (im Repo schon referenziert) |
| [CodingQuests/godot-inventory-system](https://github.com/CodingQuests/godot-inventory-system) | MIT | aktiv | Slot-Inventar-Muster (wir bleiben beim Komponenten-Inventar) |
| [don-tnowe/godot-wyvernbox-inventory](https://github.com/don-tnowe/godot-wyvernbox-inventory) | MIT | 164 ★ | Inventar-UI-Muster, falls das Stash-Menü komplexer wird |
| [ClarkWain/godot-arpg-kit](https://github.com/ClarkWain/godot-arpg-kit) | MIT | 23 ★ | Status-Effekt-/Buff-Muster (2D-Kit, nur als Idee für Rausch/Verletzung) |
| [derkork/godot-statecharts](https://github.com/derkork/godot-statecharts) | MIT | 1 638 ★ | Zustandsmodell (wir nutzen eigene schlanke FSM in `NpcAI`/Systemen) |
| [nathanhoad/godot_dialogue_manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT | 4 028 ★ | Dialog-/Kontakt-Muster für Fraktionskontakte (KiezFon reicht vorerst) |
| [a6xdev/Pedestrian-AI-System-Godot](https://github.com/a6xdev/Pedestrian-AI-System-Godot) | MIT | 20 ★ | gepooltes Pedestrian-Spawning (im Repo schon referenziert) |

> Korrekturhinweis zu `docs/GITHUB_RESEARCH.md`: dort steht `a6xdev/PedAI-System-Godot`; der
> tatsächliche Repo-Name ist `a6xdev/Pedestrian-AI-System-Godot` (MIT). Sollte beim nächsten
> Doc-Pflegen korrigiert werden.

**Suchziele, falls später doch ein Baustein nötig wird** (vor Nutzung Lizenz im Repo prüfen;
erlaubt bleiben MIT / Apache-2.0 / BSD-3-Clause / CC0 / ODbL, reines GDScript, keine
C#/GDExtension, kein Asset-Store):
- „godot 4 status effect system" / „godot buff debuff addon" → Status-Effekt-Baustein (aktuell
  kein verifizierter Treffer → eigene `IntoxLib`).
- „godot 4 reputation faction system" → Ruf-Baustein (kein verifizierter Treffer → eigene
  `FactionLib`).
- „godot 4 clothing character customization" → nur relevant, wenn echte Kleidungs-Meshes
  gewünscht werden (CC0-GLBs auf GitHub); aktuell bewusst prozedurale Box-Aufsätze.
- „godot 4 save system addon" → nicht nötig (`Game.save_game` vorhanden).

**Ausgeschlossen:** kostenpflichtige Asset-Stores, Closed-Source-Tools, C#/Mono-Addons,
GDExtension-Builds, MPL-2.0 (nicht in der Lizenzliste des Repos), Server-Pflicht.

---

## 8. Persistenz, HUD, Performance, Tests, CI

**Persistenz** (`Game.save_game`/`load_game`, `SAVE_VERSION` bleibt 1): neue optionale Blöcke nach
bestehendem Muster `get_phaseNN_save_data()` / `apply_phaseNN_save_data()`; alte Spielstände laden
mit Defaults (leere Stash, Start-Ruf 0, Set „kiez", keine Verletzungen, kein Rausch).

| Block | Inhalt |
|---|---|
| `phase68` | Ausdauer, Verletzungen, Verbandszeug/Schmerzmittel (liegen in `components`) |
| `phase69` | aktive Substanzen + Restzeit, Toleranz je Klasse |
| `phase70` | `wardrobe.owned`, `wardrobe.equipped` (Slots), Migration von `outfit_id` |
| `phase71` | Ruf je Fraktion, Kiez-Kontrolle, erledigte Fraktions-Aufträge |
| `phase72` | Verkaufshistorie (Sättigung), Zuverlässigkeit je Spot, „verbrannt"-Zeiten |
| `phase73` | Täterbeschreibung, `lkp`, `unseen_s`, Verdacht |
| `phase74` | Stash je Immobilie, Ausbau-Status |
| `phase75` | Nahkampf-Haltbarkeit, `gun_alert_s` |
| `phase76` | Hinweis-Flags (`tutorial_seen`), Kartenmarker (entdeckte POIs), Kiez-Konflikt (nächster Termin, Zähler) |

**HUD:** eine Statuszeile im vorhandenen `_hud_layer` (4 Hz): „Ausdauer ▮▮▮▯▯ · Bein verletzt ·
Rausch: Speed · Kater 0:32 · GESUCHT: …". KiezFon-Tab „Kiez": Ruf, Inventar/Beute, Look, Zustand,
Kauf von Klamotten/Heilmitteln. Keine neuen Icon-Assets (Text + vorhandene `UIIcons`).

**Performance-Budget:**

| System | Tick | Arbeit |
|---|---|---|
| `BodySystem` | 4 Hz | Skalare (Ausdauer, Regen, Blutung) |
| `IntoxSystem` | 1 Hz Kurven; Kamera-FX pro Frame (Skalar, kein alloc) | — |
| `ClothingSystem` | ereignisgesteuert | ≤ 6 Mesh-Aufträge am Spieler |
| `FactionSystem` | 1 Hz | Bezirks-Lookup + ≤ 4 NPCs |
| `FenceSystem` | ereignisgesteuert; 0,2 Hz Marktkorrektur | — |
| `HeatService` | 4 Hz | ≤ 5 Raycasts |
| `PropertySystem` (erw.) | 1 Hz (vorhanden) | + Interior-Streaming, Stash |

Zusätzliche Surfaces: Kleidung ≤ 6, Stash-Kiste ≤ 1 je sichtbarem Interior, Aufpasser-Props ≤ 3 je
Spot → `perf_probe` bleibt unter 550 (aktuell 487).

**Tests & CI:** je Phase `tests/phaseNN_test.gd` + `.tscn` (Muster `phase30_test.gd`): erst reine
Lib-Asserts (Kurven, Formeln, Katalog-Integrität), dann Welt-Integration über `world.tscn`
(`_frames`-Taktung), am Ende Save-Roundtrip. Neue Tests in die Matrix von
`.github/workflows/headless-tests.yml` (neuer Slice `g` ab Phase 68, damit Slice `f` nicht wächst).
`audit_gameplay_rules` verlangt eindeutige Katalog-IDs, `price > 0`, `weekly >= 0`, `resale <= price`
→ neue Kataloge (Fraktionen, Waren, Spots, Klamotten, Substanzen) erfüllen das. `gdparse` prüft
nur Syntax; kein lokales Godot. **CI komplett grün vor Merge; kein Force-Push; Merge = Nutzer.**

**GDScript-Fallstricke (aus früheren Phasen):** kein `static const`; kein `:=` auf `Variant`
(`Dictionary.get` immer mit `float()/int()/str()`); typisierte Arrays; keine Division durch
Literal-Null (Audit); `float`/`int` haben **keine** `is_equal_approx()`-Methode (nur `Color`/`Vector`
— sonst global `is_equal_approx(a, b)` oder eigener `_near()`-Helfer).

---

## 9. Arbeitspakete

Reihenfolge = empfohlene Umsetzung. Jedes AP ist ein eigener Commit (oder eine kleine Serie) mit
Doc `docs/PHASE68_…_RESEARCH.md`, Test und grüner CI. „Bricht?" listet Verträge, die angepasst
werden müssen.

| AP | Phase | Ziel | Neue Dateien | Ändert | Tests | Risiko / „Bricht?" |
|---|---|---|---|---|---|---|
| 1 | **68 — Körper & Ausdauer** | Ausdauer (Land), Verletzungen, Blutung, Regen, Verband/Schmerzmittel, HUD-Statuszeile | `scripts/player/body_lib.gd`, `body_system.gd` | `player_controller.gd` (Tempo, Sprint-Gate, Sway, `apply_damage`-Hook), `safehouse_spot.gd` (Bett heilt Verletzungen), `poi_service.gd` (Krankenhaus/Artikel), `game.gd` (Save-Block), `world.gd` | `phase68_test` | Mittel: Player-Controller ist Herzstück; Schwimm-Ausdauer bleibt getrennt |
| 2 | **69 — Rausch & Kater** | 4 Substanzklassen, Kurven, Toleranz, Kater, Kamera-/Farb-FX, Audio | `scripts/player/intox_lib.gd`, `intox_system.gd` | `day_night.gd` (`fx_sat`/`fx_contrast`), `game.gd` (Vignette-Rect-Zugriff, `_fx_tint`), `poi_service.gd` (Alkohol/Koffein/Beruhigung), `sound_lib.gd`/`sound.gd` (Herzschlag, Tinnitus) | `phase69_test` | Mittel: iGPU-Gesetz (nur Adjustment/ColorRect/FOV); Test-Decken sat ≤ 1,1 / Kontrast ≤ 1,2 |
| 3 | **70 — Klamotten** | 5 Slots, Katalog, Werte, Sets, Look-Signatur, Visualisierung, Kleiderschrank-Menü | `scripts/world/wardrobe_lib.gd`, `scripts/player/clothing_system.gd` | `humanoid_rig.gd`/`glb_humanoid_rig.gd` (pro-Slot-Material), `safehouse_spot.gd` (Kleiderschrank-Menü), `game.gd` (Migration `outfit_id`), `kiez_phone.gd` (Kiez-Tab) | `phase70_test` | Mittel: GLB-Rig-Teilzuordnung unbekannt → Fallback einplanen; `phase27_test` prüft `Game.outfit_id` + `OutfitLib.next_outfit_id/material_for` → entweder als dünnen Adapter behalten oder Test im selben Commit anpassen |
| 4 | **71 — Fraktionen & Kiez-Ruf** | Ruf, Stufen, Spillover, Kiez-Präsenz/-Kontrolle, Fraktions-NPCs, Preise, Fraktions-Aufträge | `scripts/world/faction_lib.gd`, `faction_system.gd` | `npc_ai.gd` (`faction`, Reaktion), `npc_pool.gd` (Fraktions-Spawn, Cap 4), `mission_system.gd` (`faction`, `min_rep`), `poi_service.gd` (Preis-Faktor), `kiez_phone.gd` | `phase71_test` | Mittel: NPC-Pool-Caps; `GangSystem`-Namenskonflikt; Preisänderungen in POI-Tests prüfen |
| 5 | **72 — Beute & Hehlerei** | Waren, Traglast, 6 Abgabeorte, Kurs/Sättigung, Aufpasser, Zuverlässigkeit; Verkauf gegen **Bargeld** (kein Schwarzgeld, keine Wäsche) | `scripts/world/goods_lib.gd`, `fence_lib.gd`, `fence_system.gd`, `fence_spot.gd` | `game.gd` (Traglast-Helfer, Save-Block), `poi_service.gd` (Raub → Ware + Bargeld), `arrest_service.gd` (heiße Ware konfiszieren), Karten-Marker | `phase72_test` | Mittel: Heist bleibt unverändert (`phase24_test` unberührt); Spot-Positionen gegen `BerlinPOI.blocks()`/Wasser validieren |
| 6 | **74 — Fahndung & Abtauchen** ✅ | Sichtlinie, `lkp`, Beschreibung, Verdacht, Zeugen-Faktor, Fahrzeug-Signatur, HUD „GESUCHT" | `scripts/world/heat_lib.gd`, `heat_service.gd` | `game.gd` (`add_crime(pos, kind)`, Decay-Gate), `npc_ai.gd` (Ziel `lkp`), `npc_pool.gd` (Spawn um `lkp`) | `phase74_test` | **Hoch:** Verhaltensänderung beim Decay; `phase23_test._check_wanted_decay` muss ohne Cops weiter abbauen |
| 7 | **74 — Immobilien als Verstecke** ✅ | jede Immobilie = Versteck (entschieden), 3 Tier + 4 neue Objekte, Stash, Abtauchen | — (Erweiterung) | `property_lib.gd` (Katalog, `Kind`, Tier), `property_system.gd` (Interior-Streaming, Stash), `safehouse_lib.gd`, `safehouse_interior.gd` (Stash-Spot), `berlin_poi.gd` (4 POIs), `poi_builder.gd` | `phase74_test` | Mittel: **`phase22_test` erwartet genau 8 Objekte** (→ 12 angepasst); 4 neue POIs brauchen Interiors; Surface-Budget |
| 8 | **75 — Nahkampf & Gewalt-Balance** ✅ | Fäuste/Flasche/Rohr/Schlagstock/Schläger, Haltbarkeit, Ausdauer-Kosten, Schusswaffen-Heat-Floor | `scripts/weapons/melee_lib.gd` | `weapon_system.gd` (Melee-Hieb), `weapon_wheel.gd` (Melee-Einträge), `game.gd` (`gun_alert_s`), `module_library.gd` | `phase75_test` | Mittel: Waffenrad/Equip-Logik; Balance gegen Schusswaffen |
| 9 | **76 — Integration & Politur** ✅ | Kiez-Tab, Kartenmarker, Hinweise, Kiez-Konflikt-Ereignis, Balance-Pass, Perf-Audit | `scripts/world/kiez_conflict_lib.gd`, `kiez_conflict.gd`, `scripts/ui/map_markers.gd` | `kiez_phone.gd`, `berlin_full_map.gd`/`berlin_minimap.gd`, `npc_ai.gd` (`State.KAMPF`), `npc_pool.gd`, `game.gd` (Hinweise, Entdeckung) | `phase76_test` | Niedrig–Mittel: nur Querverdrahtung |
| 9 (Rest) | **77 — Klamottenläden** ✅ | POI-Typ `KLAMOTTEN` (3 Läden), Innenraum, Laden-Menü (Stücke, Sets, Kasse), Preise wie alle Läden, Hinweis | — (Erweiterung) | `berlin_poi.gd` (Typ, Katalog, Farbe, Schild), `poi_builder.gd` (`_klamotten`, `_rack`), `poi_service.gd` (`_clothes_buttons`), `poi_service_point.gd`, `clothing_system.gd` (`buy(piece_id, price)`), `loot_lib.gd`, `goods_lib.gd`, `mat_lib.gd` (`poi_violet`), `chunk_generator.gd` (`GEN_VERSION` 7), `game.gd` (Hinweis) | `phase77_test` | Niedrig: neuer Enum-Wert am Ende; `phase73_test` zählt Typen jetzt über `BerlinPOI.Type.size()` |

**Abhängigkeiten:** 69 → 68 · 72 → 71 (+70 optional) · 74 → 72, 73 (Loot), 70 · 75 → 68, 74 ·
76 → alle. 68, 70 und 71 sind unabhängig voneinander startbar.

**Nummerierung im Code (Stand 2026-12-07):** Code-73 ist das Loot-System (räumliche Erweiterung
von Phase 72). Die AP 6 und 7 wurden gemeinsam als **Phase 74** umgesetzt
(`docs/PHASE74_HIDEOUT_RESEARCH.md`, `phase74_test`, Save-Block `phase74`), weil das Versteck der
Ort ist, an dem die Fahndung abklingt. **75 — Nahkampf & Gewalt-Balance**
(`docs/PHASE75_MELEE_RESEARCH.md`) und **76 — Integration & Politur**
(`docs/PHASE76_INTEGRATION_RESEARCH.md`) sind umgesetzt. **77 — Klamottenläden**
(`docs/PHASE77_KLAMOTTEN_RESEARCH.md`, `phase77_test`, CI-Slice `i`) schließt den optionalen
Rest aus AP 9 ab. Damit ist die Roadmap (AP 1–9) vollständig umgesetzt.

**Entschieden (2026-12-07): MVP zuerst** — Umsetzung in der Reihenfolge AP 1 → 3 → 4 → 5
(Phasen 68, 70, 71, 72): Körper/Ausdauer, Klamotten, Fraktionen, Hehlerei. Damit steht der
Kern-Loop „Tat → Beute → Hehler → Ruf → Klamotten“. Fahndung (6) und Verstecke (7) sind als
Phase 74 umgesetzt, Nahkampf (8) und Politur (9) als Phasen 75/76, die Klamottenläden (Rest
aus AP 9) als Phase 77.

---

## 10. Entscheidungen

**Getroffen am 2026-12-07 (Nutzer):**

| # | Frage | Entscheidung |
|---|---|---|
| 1 | Umfang/Reihenfolge | **MVP zuerst:** AP 1, 3, 4, 5 (Phasen 68, 70, 71, 72), danach AP 6–9 |
| 2 | Schwarzgeld als zweiter Kontostand? | **Nein** — nur Bargeld und Ware; Hehler zahlen Bargeld mit Schnitt; keine Geldwäsche; Heist bleibt sauber |
| 3 | Kein Wanted-Decay bei Cop-Sichtlinie? | **Ja, aber erst ab 2★** (1★ klingt wie bisher rein zeitlich ab) |
| 4 | Jede Immobilie ein Versteck? | **Ja, mit vier neuen Objekten** (Bude, Garage, Apartment, Villa); `phase22_test` 8 → 12 |

**Noch offen (für spätere APs):**

- Inhaltliche Linie für die Fraktionen (fiktive Namen, keine realen Symbole/Personen, keine
  Verherrlichung) — im Entwurf so umgesetzt; Rückmeldung jederzeit.
- Detailwerte der Balance (Kurse, Schnitte, Heilzeiten) werden im Spieltest nachgezogen.

**Umgesetzt (Phase 77, 2026-12-07):** Klamottenläden als begehbare POIs — zusätzlich zu
Kleiderschrank und KiezFon.

## 11. Quellen

- Bestehende Systeme: `scripts/core/game.gd`, `scripts/player/player_controller.gd`,
  `scripts/player/weapon_system.gd`, `scripts/npc/npc_ai.gd`, `scripts/npc/npc_pool.gd`,
  `scripts/npc/npc_dummy.gd`, `scripts/world/{police,profile,probation,arrest,property,safehouse,outfit,heist,ammu,season,life}_lib.gd`,
  `scripts/world/{arrest,property,heist,confiscation,impound,poi}_service.gd`,
  `scripts/world/{day_night,berlin_map,berlin_poi,garage_system}.gd`, `scripts/ui/{kiez_phone,weapon_wheel,ui_icons}.gd`,
  `scripts/core/{mission_system,story_system,sound,sound_lib}.gd`.
- Audits/Tests: `tests/audit_gameplay_rules.gd`, `tests/audit_materials_and_shaders.gd` (iGPU-Gesetz),
  `tests/phase22_test.gd` (Kataloggröße 8), `tests/phase23_test.gd` (Wanted-Decay), `tests/phase24_test.gd`
  (Heist/Heli), `tests/phase30_test.gd` (Testmuster), `tests/perf_probe.gd`.
- Bisherige Recherche-Docs: `docs/GITHUB_RESEARCH.md`, `docs/PHASE15_RESEARCH.md` (Immobilien),
  `docs/PHASE25_RESEARCH.md`/`PHASE26_RESEARCH.md` (Safehouse), `docs/PHASE27_RESEARCH.md` (Busted/Outfit),
  `docs/PHASE29_RESEARCH.md` (Profil), `docs/PHASE31_RESEARCH.md` (Waffenladen), `docs/PHASE66_HL2_GRAPHICS_AUDIT.md`
  (iGPU-Budget), `docs/PHASE67_IGPU_DRAWCALLS.md` (Surface-Bilanz).
- Externe Repos: Tabelle in Abschnitt 7 (Lizenzen am 2026-12-07 über die GitHub-API geprüft).
