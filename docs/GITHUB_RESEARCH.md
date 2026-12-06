# GitHub-Recherche — freie Bausteine für SPREE-SANDBOX (Phase 9)

Stand: 2026-12-04. Ziel: Arbeit sparen, ohne die harte Regel zu brechen
(**100 % prozeduraler Code, keine Asset-Imports, keine TODOs**). Wir übernehmen
daher vor allem **Architektur-/Algorithmus-Muster** und **Datenquellen** und
bauen sie in unserem eigenen, getesteten GDScript nach. Nur Lizenzen aus
**MIT / Apache-2.0 / BSD-3-Clause / CC0 / ODbL** kommen in Frage.

## Direkt nutzbar / adaptiert (kompatible Lizenz)

| Repo | Lizenz | Was wir übernehmen |
|---|---|---|
| [Code430Game/Code430Game](https://github.com/Code430Game/Code430Game) | MIT (Code), ODbL (Karte), CC0 (Quaternius-Modelle) | Architektur-Referenz: Stadt-Packs, Traffic, Pedestrians, Tag/Nacht auf echten OSM-Straßen (Godot 4.7.2). Muster für POI-Streaming + Leben. |
| [dgm55/open-theft-auto](https://github.com/dgm55/open-theft-auto) | MIT | Pure-GDScript-GTA-Sandbox (OSM, Wanted/Polizei, Ökonomie, Flughafen). Referenz für Wanted-Abbau am Safehouse + Flughafen als Ort. |
| [Jolybyte/Godot-GTA-Clone](https://github.com/Jolybyte/Godot-GTA-Clone) | (Lizenz im Repo prüfen) | Referenz: Traffic-Licht-Phasen, ~300 Pedestrians, 5★-Wanted, „Spielerhaus heilt + setzt Wanted zurück". Muster für POI-Services. |
| [Oli4k/building-generator](https://github.com/Oli4k/building-generator) | MIT | Prozedurale Häuser/**Shops**/Büros mit LOD0/1/2, **1 Draw Call pro Variante**. Wir adaptieren den Mesh-Aufbau für POI-Außenhüllen (runtime statt Editor-Bake). |
| [a6xdev/PedAI-System-Godot](https://github.com/a6xdev/PedAI-System-Godot) | MIT | **Distanz-basiertes, gepooltes Pedestrian-Spawning**, Area-/Pathnode-Verwaltung, Aktionen (walk/sit/lean). Muster für unser POI-„Leben" (Shopkeeper + Kunden). |
| [webgl-games/opencity](https://github.com/webgl-games/opencity) | MIT (Code), CC0 (Assets) | Traffic + Pedestrians, fixer RNG-Seed. Bestätigt unsere Vehicle-Konvention: **positiver Antrieb schiebt entlang +Z**. |
| [gamespice-platform/economy](https://github.com/gamespice-platform/economy) | MIT | Money/Shop/Buy-Window/Awards-Muster. Wir adaptieren ein schlankes `Game.money` + POI-Kauf-Service. |
| [BennyTheHeal/godot-shop-vendor-kit](https://github.com/BennyTheHeal/godot-shop-vendor-kit) | MIT | Buy/Sell/Stock/Shop-Window-Muster für Späti/Döner/Supermarkt. |
| [CodingQuests/godot-inventory-system](https://github.com/CodingQuests/godot-inventory-system) | MIT | Slot-Inventar-Referenz (wir nutzen bereits ein Komponenten-Inventar). |
| [Geofabrik Berlin/Brandenburg OSM](https://download.geofabrik.de/europe/germany/berlin.html) | ODbL 1.0 | **Echte Berlin-Daten** (`berlin-latest.osm.pbf`, ~95 MB) als Referenz für reale Straßennamen/POI-Positionen. Unsere Karte bleibt stilisiert/überspitzt, aber POI-Namen/Orte angelehnt an real. © OpenStreetMap contributors. |

## Ausgeschlossen (Lizenz/Technik passt nicht)

| Repo | Grund |
|---|---|
| [hoork/roommate](https://github.com/hoork/roommate) | **MPL-2.0** — nicht in der erlaubten Lizenzliste. Nur konzeptionelle Referenz, kein Code-Import. |
| [MarcelSunyer/PGodot](https://github.com/MarcelSunyer/PGodot) | MIT, aber **C#/.NET** — wir sind reines GDScript (kein Mono-Build). |
| [Yungsaas/Godot-Economy-System](https://github.com/Yungsaas/Godot-Economy-System) | MIT, aber **C++-GDExtension** (Build nötig) — wir bleiben bei GDScript. |

## Was wir in Phase 9 konkret nachbauen (eigenes, getestetes GDScript)

- **POI-Katalog** (`berlin_poi.gd`): feste, überspitzte Berliner Orte (Späti am Kotti,
  Döner am Moritzplatz, Supermarkt, Polizeistation, Bahnhof Zoo, U-Bhf, BER, Krankenhaus).
- **POI-Builder** (`poi_builder.gd`): prozedurale Außenhülle + begehbarer Innenraum
  pro Typ (Regale, Theke, Kühlschrank, Zellen, Bahnsteige, Gates, Betten, Zapfsäulen).
- **POI-Manager** (`poi_manager.gd`): distanz-basiertes, gepooltes Streaming von
  Hülle + Innenraum + **Leben** (Shopkeeper/Kunden/Polizei), nach PedAI-Muster.
- **Services** (`poi_service.gd`): Einkaufen/Heilen, Polizei bestechen (Wanted weg),
  Krankenhaus heilen, Bahnhof/Metro/Flughafen = Schnellreise (GTA5-orientiert).
- **Ökonomie** (`Game.money`): Geld verdienen (Aufträge) + ausgeben (POI-Shops).

Alle Muster sind in eigenem Code nachgebaut und headless getestet; es werden
keine fremden Assets/Modelle/Texturen importiert (100 % prozedural bleibt intact).

---

# Phase 10 — GTA5-Vollausbau (Recherche)

Stand: 2026-12-04. Gezielte Suche nach freien Bausteinen für Waffenrad,
Gang-/Squad-KI, nutzbare Bahnen und Grafik. Wie gehabt: **Architektur-Muster
adaptiert, kein Code-/Asset-Import** (100 % prozeduraler GDScript bleibt).

## Adaptierte Muster (kompatible Lizenz)

| Repo | Lizenz | Übernommenes Muster |
|---|---|---|
| [jesuisse/godot-radial-menu-control](https://github.com/jesuisse/godot-radial-menu-control) | MIT | Radiale Sektoren via `Control.draw`, Mauswinkel-Wahl, Loslassen bestätigt → **Waffenrad** (`weapon_wheel.gd`). |
| [KarlJosvah/godot_radial_menu](https://github.com/KarlJosvah/godot_radial_menu) | (Repo-Lizenz prüfen) | Referenz: Wheel-Öffnen/Schließen-Animation, Slot-Layout. |
| [toledosq/godot_weapon_manager](https://github.com/toledosq/godot_weapon_manager) | MIT | Waffen-Inventar + persistente Item-Daten + Ammo-Typen → **Waffen-Locker** (serialisiert in `Game`). |
| [gamespice-platform/npc-ai](https://github.com/gamespice-platform/npc-ai) | MIT | **Squad-Taktik**: gemeinsames Ziel, Angriffs-Ring, Hearing/Memory → **GangSystem** (Formations-Follow + fokussiertes Ziel). |
| [TheDuckCow/godot-road-generator](https://github.com/theduckcow/godot-road-generator) | MIT | `RoadLaneAgent` Lane-Following + Heading → **TransitSystem** (Zug folgt Linie, Heading aus Fahrtrichtung). |
| [KartikGupta06/Ind_Railway](https://github.com/KartikGupta06/Ind_Railway) | (Repo-Lizenz prüfen) | Referenz: bidirektionale Zug-Bewegung auf Route mit Heading, Station-Halte. |
| [Godot ProceduralSkyMaterial](https://github.com/godotengine/godot) | MIT | Eingebauter prozeduraler Himmel (kein Asset) → **DayNight** (BG_SKY + Sonnenstand). |

## Ausgeschlossen / nicht importiert
- **godot-road-generator** wird nicht als Addon installiert (würde Straßen-Geometrie
  ersetzen + Asset-Abhängigkeit); nur das Lane-Following-Muster ist übernommen.
- **gamespice npc-ai** braucht dot-core/dot-npc-Addons + Behavior-Trees; wir nutzen
  nur das Squad-Ziel-Muster in unserer bestehenden `NpcAI`-FSM (kein Addon-Import).
- Radial-Menu-Addons bringen Font-/Theme-Assets mit (NotoSans) → nicht importiert;
  unser Rad zeichnet mit `ThemeDB.fallback_font` (Engine-intern, kein Asset).

## Grafik-Upgrade (alles prozedural, iGPU-Budget)
- **Fassaden-Texturen** (Fensterraster + Normal-Map + Nacht-Emissions-Map), 256²,
  Weltmaß-UVs (1 Kachel = 4 m) im `WorldStreamer._append_box`.
- **Normal-Maps** für Beton/Asphalt/Backstein/Putz (Sobel aus Höhen-Noise).
- **Tag/Nacht** (48 min = 24 h wie GTA5) + `ProceduralSkyMaterial` + Farb-Keyframes.
- **2× MSAA + 4× Aniso + lineare Mipmaps**, FILMIC-Tonemap + Sättigung/Kontrast.
- **Straßenmarkierungen + Laternen** (gemergt, emissive Köpfe, kein Extra-Licht).
- Bewusst NICHT: SSR/SSAO/SDFGI/Glow/Volumetric (auf iGPU verboten, Performance-Gesetz).

---

## Phase 11 — Recherche: Vollkarte/Telefon, Story/Cutscenes, Fahrzeug-Upgrades

Geprüft am 2026-12-04. Wie in P9/P10 gilt: **kein Code-/Asset-Import** —
nur Architektur-Muster werden als eigener, getesteter GDScript nachgebaut
(100 % prozedural, keine Fonts/Themes/Texturen von außen).

### Adaptierte Muster (frei lizenziert)

| Quelle | Lizenz | Was wir übernommen haben (Muster, nicht Code) |
|---|---|---|
| `nathanhoad/godot_dialogue_manager` | MIT | **Stateless Dialogzeilen** als Datenarray, Sprecher + Text pro Schritt, Bedingungen/Mutationen am Zeilenende → `StorySystem._lines` + `advance()`; Cutscene-Ablauf aus dem Dialogue-Guide |
| `khoulihan/digression` (godot4-cutscene-graph-editor) | MIT | **Sequentielle Cutscene-Schritte** statt Graph-Editor: ein Schritt = Zeile + Kamera-Shot, linear abgearbeitet (für 6 Aufträge reicht keine Graph-UI) |
| `moraguma/GDrama` (Asset-Library 2378) | MIT | Cutscene-Framework-Idee: Charakter/Dialog/Kamera getrennt halten → bei uns `_apply_shot()` (Kamera) vs. `_show_line()` (Untertitel) |
| `dgm55/open-theft-auto` | MIT | **`phone.gd` als Kontaktliste** (Anruf → Aktion), `pause_menu.gd`-Struktur, Toast/Hinweis-Pattern → KiezFon-Tabs + `Game.show_hint` |
| `markhj/godot-pause-menu` | MIT | **`process_mode = When Paused`** für Pause-UI (nicht Always) und `ui_cancel`-Toggle → unsere Pause-Tabs liegen im bereits pausierten Game-Layer |
| `CodingQuests/godot-menu-system` | MIT | Options-Panel mit **Persistenz der Einstellungen** (Volume/Fullscreen bei ihm, Maus-Sensitivität/Invert-Y bei uns) → `Game.get_settings`/`apply_settings` im Save |
| `Jsam54364/Heist-Simulator` | Lizenz im Text **nicht genannt** | Nur als **Idee** gelesen (Map auf eigener Taste, FPS-Anzeige, Quality-Presets). **Nicht adaptiert**, da Lizenz ungeprüft — unsere Karten-Taste (`N`) und das Perf-HUD (`F3`) sind eigener Code |

### Ausgeschlossen

| Quelle | Grund |
|---|---|
| `Candy-Arts/Candy-Dialogue-Engine` | **nicht frei**: Free-Indie nur non-commercial, sonst Royalties bzw. €100–500 → inkompatibel mit MIT-Ziel |
| `selodev.itch.io/godot-settings-and-menu-system` | MIT, aber **ZIP-Asset-Pack** (MenuTheme-Resource, Fonts) → verletzt die No-Asset-Vorgabe; nur das Options-Konzept übernommen |
| Dialogue-Manager / digression / GDrama **als Addon** | Godot-Addon-Import würde Fremdcode + Szenen/Themes ins Repo ziehen → nur Muster nachgebaut |
| `KarlJosvah/godot_radial_menu`, `KartikGupta06/Ind_Railway`, `Jolybyte/Godot-GTA-Clone` | Lizenz weiterhin ungeprüft → nicht verwendet |

### Was daraus entstanden ist (eigener Code)

- `scripts/ui/berlin_full_map.gd` (129 Z.) — Vollkarte als reines `Control.draw`
  (keine Kartentextur/VRAM), Hover-Ortsname via `gui_input` + `InputEventMouseMotion`
  (**Godot-Control hat kein `mouse_moved`-Signal** — Stolperstein, dokumentiert).
- `scripts/ui/map_overlay.gd` (73 Z.) — `N`-Schnellkarte, wiederverwendet dieselbe Karte.
- `scripts/ui/kiez_phone.gd` (169 Z.) — KiezFon mit Kontakte/Aufträge-Tabs + Spielzeit-Uhr
  (findet `DayNight` über die Gruppe `day_night`, **nicht** über einen Autoload-Pfad).
- `scripts/core/story_system.gd` (405 Z.) — 3 Bosse × 2 Kapitel, Letterbox-Cutscene,
  Kamerafahrt wide/close/low, Kamera-Rückgabe an die vorherige Kamera.
- `scripts/ui/vehicle_tuning.gd` (260 Z.) — Kiez-Customs: Motor/Panzerung/Lack,
  Wagenlieferung, Persistenz pro `vehicle_id`.

**Lokaler Befund (bindend für Folgephasen):** Der zentrale Block-Check
`Game.input_blocked()` muss dem aufrufenden Menü eine **eigene Ausnahme**
erlauben (`input_blocked(true)`), sonst verschluckt die eigene Sperre den
Toggle, der das Menü wieder schließen soll (M im Missionsmenü).
