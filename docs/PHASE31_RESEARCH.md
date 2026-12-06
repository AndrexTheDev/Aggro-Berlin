# Phase 31 — Metropole: Leben & Details (Recherche)

## A. Scope & Priorisierung
**Auftrag:** „Konzentriere dich auf wichtigere GTA-Mechaniken. Außerdem erhöhe
sämtliche Grafikdetails und mache die Welt realistischer. Fülle Berlin
realistisch mit Leben." → Drei Säulen, die wichtigsten Dinge zuerst:
1. **Kern-GTA-Mechaniken:** **Börse (LCN/BAWSAQ)** + **Ammu-Nation**
   (Waffenladen) — zwei ikonische, fehlende GTA-Säulen.
2. **Grafikdetails/realistischere Welt:** **Straßen-Detail** (Zebrastreifen,
   Haltelinien, Spurkanten, Bordsteine) + mehr Street-Props (Hydrant, Bank,
   Mülleimer, Fahrradständer, Kübel) — gemergt, wenige Draw Calls.
3. **Berlin mit Leben füllen:** **LifeLib-Tagesplan** (Dichte nach Uhrzeit +
   Rush-Hour) steuert dichtere Fußgänger-/Verkehrs-Pools + **CrowdSystem**
   (MultiMesh-Fern-Passanten, 1 Draw Call für viele) + Ambient-Verhalten.
**Bewusst zurückgestellt:** Drive-by (Spieler ist beim Fahren PROCESS_MODE_DISABLED,
Kamera/Zielen müsste komplett ins Fahrzeug — riskant, eigene Phase), Radio,
Metallic/Flip-Lack, Gefängnis-Interior.
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets, gl_compatibility /
iGPU-Budget. Mehr Leben/Detail **effizient**: MultiMesh (1 Draw Call für
viele Passanten), gemergte Straßen-Details, LOD. Keine GI/SSR/GPU-Partikel,
keine neuen echten Lichter.

## B. GTA-Vorbilder (Recherche)
### Börse (LCN/BAWSAQ)
- GTA V: zwei Börsen im Phone-Browser. **LCN** offline, durch Story-Missionen
  getrieben; **BAWSAQ** online/aggregiert [1][4][5]. Lester-Assassinations
  bewegen Aktien: vor dem Hit beim Gewinner kaufen, nach dem Hit beim
  Verlierer (Rebound) — Peak nach ~24 Spielstunden (LCN) bzw. sofort (BAWSAQ),
  dann Abfall [1][3][5]. Berlin: zwei Börsen, seeded Preis-Random-Walk,
  Missions-Schocks (Gewinner steigt, Verlierer fällt + Rebound), Kauf/Verkauf
  im KiezFon, Portfolio persistiert.
### Ammu-Nation
- GTA V/VI: Waffenladen-Kette, verkauft Waffen, Munition, Schutzweste ($250),
  Fallschirm, Mods; gekaufte Waffen = „owned" (recoverbar), Munition-Pack
  füllt alle Waffen [Ammu-1][Ammu-2][Ammu-3]. Berlin: neuer POI „Waffenladen",
  verkauft Pistole/MP/Pumpgun/AK (eigene Stats), Munitions-Refill, Schutzweste
  (Rüstungs-Stat mit Schadensreduktion). Gekaufte Waffen in den Waffen-Locker.
### Straßen-Detail / Realismus
- GTA V: Straßen mit Spurmarkierungen, Zebrastreifen, Bordsteinen, Hydranten,
  Bänken, Mülleimern. Berlin: gemergte Zebrastreifen an Kreuzungen, Haltelinien,
  Spurkanten, Bordsteine + Street-Props (Hydrant/Bank/Mülleimer/Fahrradständer).
### Leben / Dichte
- GTA V: Tageszeitabhängige Passanten-/Verkehrsdichte, Rush-Hour, Nacht ruhig.
  Berlin: LifeLib-Dichtekurve (Morgen/Abend Rush, Nacht wenig), dichtere
  Pools (Zivilisten 8→16, Verkehr 6→10) + MultiMesh-Fern-Crowd (viele, billig).

## C. Bestands-API (Inventur)
| Baustein | Vorhanden | Andocken für P31 |
|---|---|---|
| `KiezFon` | Tabs Kontakte/Aufträge, `_set_tab/_rebuild` | + Börse-Tab (Tab 2) |
| `Missions.mission_completed(id)` | Signal | StockService hört zu → Aktien-Schock |
| `Game.money/add_money/spend_money` | Kontostand | Börse Kauf/Verkauf, Ammu-Nation |
| `ModuleLibrary.build_default_pistol` | Waffen-Bauer | Ammu-Nation Varianten (Stats) |
| `WeaponSystem.equip/store_weapon` | Ausrüsten + Locker | Ammu-Nation Kauf → equip |
| `BerlinPOI.Type/CATALOG/blocks` | POI-System | + Type.WAFFENLADEN + 2 Filialen |
| `POIService/POIBuilder/POIServicePoint` | Menü/Interior/Hint | + Waffenladen-Zweige |
| `world_streamer._add_road` | Straßen-Mesh + Mittelstrich | + RoadDetail (Zebrastreifen/Kanten/Bordstein/Props) |
| `NpcPool.MAX_CIV/TrafficManager.MAX_TRAFFIC` | 8/6 | LifeLib-Dichte moduliert Ziel-Caps |
| `DayNight.get_hour` (Gruppe day_night) | Uhrzeit | LifeLib-Dichtekurve |
| `player.apply_damage` | Schaden | + Rüstungs-Reduktion (Game.armor) |

## D. Architektur-Entscheidungen
1. **Börse = StockLib (Mathe) + StockService (Node) + KiezFon-Tab.**
   StockLib: 2 Börsen (LCN offline, BAWSAQ schneller), je 4 Aktien, seeded
   Random-Walk + Missions-Schock (Gewinner +, Verlierer − mit Rebound).
   StockService tickt Preise (gedrosselt), Kauf/Verkauf, Portfolio, Save-Key
   `phase31`. KiezFon-Tab zeigt Kurse + Kauf/Verkauf-Buttons. Missions-
   completed → Schock auf zugeordnete Aktien (GTA Lester-Rezept).
2. **Ammu-Nation = AmmuLib + POI Type.WAFFENLADEN.** 2 Filialen, Interior
   (Waffenregale), Menü verkauft 4 Waffen (eigene Stats via WeaponResource),
   Munitions-Refill, Schutzweste (Game.armor 0–100, Schadensreduktion in
   apply_damage). Gekaufte Waffen → Game.store_weapon + equip. Armor wird
   bei Busted/Wasted konfisziert (GTA). Save: armor im phase31-Key.
3. **Straßen-Detail = RoadDetailLib + world_streamer._add_road.** Zebrastreifen
   an Kreuzungen (coord.x%4==0 && coord.y%4==0), Haltelinien, Spurkanten,
   Bordsteine (2 schmale Boxen), Street-Props (Hydrant/Bank/Mülleimer/
   Fahrradständer) — alles in bestehende Merge-Meshes (wenige Draw Calls).
4. **Leben = LifeLib + CrowdSystem.** LifeLib.density(hour) → Kurve
   (Nacht 0.3, Rush 1.0, Tag 0.7). NpcPool/TrafficManager skalieren Ziel-Caps
   (Basis 16/10). CrowdSystem: MultiMesh (einfacher 3-Box-Humanoid, per-Instanz
   Farbe) platziert Fern-Passanten auf Gehwegen um den Spieler (40–120 m),
   Anzahl = LifeLib-Dichte, relocate bei Bewegung, 1 Draw Call. Ambient:
   NpcAI ALLTAG variiert Tempo/Radius (realistischeres Wandern).
5. **iGPU:** Börse = Logik + Phone-UI (0 Welt-Nodes). Ammu-Nation = 2 POIs
   (gemergte Interiors). Straßen-Detail = gemergt (0 extra Draw Calls pro
   Chunk). Crowd = 1 MultiMesh (1 Draw Call). Leben = gedrosselte Ticks.

## E. Verträge (Lib-Konstanten)
- `StockLib`: EXCHANGES [LCN, BAWSAQ], je 4 Ticker; `price_step(seed, t, ticker)`,
  `mission_shock(mission_id)` → {ticker: delta}. `StockService`: buy/sell,
  portfolio {ticker: shares}, cash = Game.money.
- `AmmuLib`: WEAPONS [{id,name,price,damage,fire_rate,mag,range}], AMMO_PRICE 24,
  ARMOR_PRICE 250, ARMOR_MAX 100, `armor_reduction(armor)` (0..0.5).
- `RoadDetailLib`: CROSSWALK_STRIPE 0.6, CURB_H 0.12, `is_intersection(coord)`,
  `prop_slots(rng)` (Hydrant/Bank/Mülleimer/Fahrradständer-Positionen).
- `LifeLib`: `density(hour)` (Nacht 0.3 / Rush 1.0 / Tag 0.7), `rush(hour)`,
  `civ_target(base, hour)`, `traffic_target(base, hour)`.
- `CrowdLib`: MAX 120, RADIUS_MIN 40, RADIUS_MAX 120, `count_for(density)`.
- `Game`: `armor` (float), Save-Key `phase31` (armor + börse via StockService).

## F. Umsetzung und Verifikation

**Gebaut (7 neue Libs/Services + 7 Hooks):**
- `StockLib`/`StockService` — 8 Ticker an 2 Börsen (LCN offline/missionsgetrieben, BAWSAQ volatiler), Mean-Reversion (0.03) + Noise, Missions-Schock (Gewinner +18 % / Verlierer −14 %), Kauf/Verkauf mit Geldfluss, Depot + Kurse im Save-Key `phase31`. KiezFon-Tab 2 „Börse" (+1/−1 je Ticker, Depot-Wert-Kopf).
- `AmmuLib` + POI `WAFFENLADEN` (2 Filialen: Mitte 400/400, Neukölln −400/380) — 4 Waffen (Pistole €550 / MP €1200 / Pump €1500 / AK €2500), Munition €24 (füllt Magazin), Schutzweste €250. Gekaufte Waffen = „owned" → Weapon-Locker. `Game.armor` absorbiert 50 % des Schadens (100 → 0.5), bei Busted/Wasted konfisziert.
- `RoadDetailLib` in `world_streamer._add_road` — Bordsteine (Concrete, 1 Mesh/Chunk), weiße Spurkanten + Zebrastreifen an Kreuzungen (ins bestehende Dash-Mesh gemergt), Street-Props (Hydrant/Bank/Mülleimer/Fahrradständer/Kübel, ins Laternen-Mast-Mesh gemergt).
- `LifeLib` Tagesplan (Nacht 0.30 / Tag 0.80 / Rush 1.00, Rush 7–10 + 16–19 Uhr) skaliert `NpcPool` (Cap 8→16) und `TrafficManager` (Cap 6→10); nachts werden Überschüsse despawnt. Default-Stunde 8 (Rush) ohne DayNight hält Tests deterministisch.
- `CrowdLib`/`CrowdSystem` — 120 Fern-Passanten (3-Box-Humanoid) in **einem** MultiMeshInstance3D, Schatten aus, 1 Material, 4 Hz Transform-Update, Ring 40–120 m um den Spieler, Rebuild bei >25 m Bewegung, Dichte-skaliert.

**Verifikation (alle EXIT 0, kein SCRIPT ERROR):**
- `phase31_test`: **PASS, 20 Checks im 1. Lauf** (Börse-Mathe/Schritt/Schock/Handel/Blocks/Roundtrip, Ammu-Mathe/POI/Waffenkauf/Munition+Weste/Rüstungs-Effekt, Straßen-Mathe/Props, Leben-Mathe/Pool-Dichte/Verkehrs-Dichte/Nacht-Reduktion/Crowd, KiezFon-Tab, Welt-Integration + Save `phase31`).
- **Voll-Regression 31/31** (Smoke + Phase 2–31, Save vor jedem Test gelöscht). Hinweis: Save-Kontamination zwischen Tests erzeugt sonst falsche Geld-Asserts (phase28) — Per-Test-Reset ist Pflicht.
- Welt-Smoke EXIT 0; `perf_probe` PHASE 31.

**Neues Geometrie-Budget (perf_probe, 280 Chunks, sauberer Save):**
705 Surfaces · 43.564 Dreiecke · 366 CollisionShapes · 120 MultiMesh-Instanzen · 83,3 MB RAM · 2.271 Nodes.
Δ P30→P31: **+118 Surfaces / +8.640 Tris / +12 Shapes / +1,5 MB / +253 Nodes**. Bewusste Detail-Stufe (Nutzerwunsch). iGPU-Gesetz unangetastet: keine neuen echten Lichter, kein GI/SSR/SDFGI, keine GPU-Partikel, kein Render-Target. Straßen-Details = statische Merge-Geometrie (0 Per-Frame-Kosten); Crowd = 1 Draw Call.

**Zurückgestellt (dokumentiert, eigener Phasen-Plan nötig):** Drive-by (Spieler beim Fahren `PROCESS_MODE_DISABLED` + `visible=false`, Fahrzeug nutzt eigene Kamera), Radio, Metallic/Flip-Lack, Gefängnis-Interior, Fuel/Tankstelle, Respray.

## Quellen
- [1] Eurogamer — GTA 5 Stock market investment guide & Lester assassinations (LCN/BAWSAQ, Peak 24 h, buy before/after): https://www.eurogamer.net/gta-5-money-stock-market-bawsaq-lcn-lester-5115
- [2] Vandal — GTA 5 Stock Market Guide: Lester Stocks & When to Sell (buy/sell timing, separate portfolios): https://vandal.elespanol.com/en/grand-theft-auto-v/gta-5-how-to-invest-in-stocks.html
- [3] IGN — Assassination Investor (LCN hourly business day, returns table): https://www.ign.com/wikis/gta-5/Assassination_Investor
- [4] 6cheats — GTA 5 Stock Market Guide (LCN offline story-driven, BAWSAQ online): https://www.6cheats.com/en/guides/gta-5-stock-market-assassination-missions-guide
- [5] GTA Intel — Mastering Lester's Stock Market Assassinations (winner/loser, rebound): https://gtaintel.com/news/gta-5-lester-stock-market-guide
- [Ammu-1] gta6.house — Ammu-Nation in GTA 6 (gun stores, weapons/ammo/armor/locker): https://gta6.house/library/businesses/ammu-nation
- [Ammu-2] GTA Playbook — GTA 6 Weapons prices (pistol $550, ammo $24, body armor $250): https://gtaplaybook.com/gta6/guides/buying-weapons-and-ammo/
- [Ammu-3] GTABase — GTA 6 Weapons & Loadout Guide (owned weapons, ammo pack, armor): https://www.gtabase.com/gta-6/articles/gta-6-weapons-loadout-guide
- GitHub-Lizenzcheck: keine Fremdassets übernommen; 100 % eigenes GDScript.
