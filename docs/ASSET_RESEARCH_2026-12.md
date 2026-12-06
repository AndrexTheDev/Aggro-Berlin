# Freie Komponenten — Recherche (2026-12-07)

Status: recherchiert **nach dem Asset-Audit & Textur-Naht-Fix** für Phase 42.
Reine Dokumentations-Recherche: **es wurde NICHTS ungeprüft neu eingebunden.**
Alle Lizenzangaben stammen von den Primärseiten (Links unten); Pixel-/Mesh-
Nutzung ändert nichts an der Rechtslage der jeweiligen Lizenz.

## Kurzfazit

| Quelle | Lizenz (heute) | Geeignet für | Projekt-Eignung | Empfehlung |
|---|---|---|---|---|
| ambientCG | **CC0 1.0** (alle Assets, heute verifiziert) | PBR-Scans, HDRIs | Bereits im Projekt (Phase 34/35) | **Beitbehalten** — erste Wahl für neue PBR-Flächen (z. B. neu eingezogenes Polizeiwache-Ziegelwerk oder Betonvariationen) |
| Poly Haven | **CC0 1.0** (alle Assets, heute verifiziert) | PBR, HDRIs, Modelle | Neu — bisher ungenutzt | **Kandidat** für Himmels-HDRI-Referenz und künftige Hero-Texturen; 0 Einfluss auf iGPU-Gesetz (nur Albedos/Normals) |
| Kenney.nl | **CC0** (Bestätigung: kenn.nl/support, „all game assets… public domain (CC0)“) | Low-Poly-Kits (Stadt, Infrastruktur) | Stilabweichung zum PS2-Look möglich | **Nachgelagerte Prüfung** — nur Bausteine mit diffusem Textur-Stil, die zu Berlin passen; nicht blind übernehmen |
| Quaternius | **QAL v1.0** (nicht mehr CC0!) seit ~Aug 2026 | Stylized Charaktere, Kits | Bereits partiell genutzt (q-downtown) | **Bestands-Downloads bleiben CC0** (Bezugszeitpunkt); neue QAL-Assets nur mit eigener Prüfung: kommerziell ok, aber **keine Weiterverbreitung der Rohdateien** — ins Spiel einbauen ist erlaubt |
| OpenGameArt | **Gemischt** (CC0/CC-BY/…) | Streuwerk | Nur einzelne CC0-Einzeleinträge prüfbar | **Nicht eingeführt** — Qualität/Lizenz-Mix zu heterogen für den Automation-Push |
| FreePBR | Eigene Lizenz (kommerziell = Einmalzahlung) | PBR | — | **Nicht erlaubt für uns** (kein CC0) |
| ShareTextures | „CC0“ + Zusatzklauseln zu Re-Distribution | PBR | — | **Meiden** (Klauseln widersprechen unserem Repo-Weitergabe-Modell) |

## Verifizierte Primärquellen (Stand 2026-12-07)

- ambientCG: „All ambientCG assets are provided under the Creative Commons CC0 1.0
  Universal License… You can include the raw files in your project, for example a
  video game.“ — https://docs.ambientcg.com/license/
- Poly Haven: „Our assets are all licensed as CC0… You can use our assets for any
  purpose, including commercial work. You do not need to give credit.“ —
  https://polyhaven.com/license (+ FAQ https://docs.polyhaven.com/en/faq)
- Kenney: „Yes, all game assets on the asset pages are public domain licensed
  (CC0)… Attribution is not required.“ — https://kenney.nl/support
- Quaternius (**Achtung, geänderte Lizenz**): „Quaternius Asset License (QAL)
  v1.0… You can use these assets, free of charge, in personal, educational and
  commercial games and other projects, with no credit required. You just can't
  resell or redistribute the assets themselves as assets.“ —
  https://quaternius.com/license.html (Bestands-Downloads unter der damals
  gültigen CC0 bleiben untouched; QAL gilt für Neuzugänge ab Aug 2026)

## Konkrete Empfehlungen für nächste Schritte (NICHT eingebunden — nur Planung)

1. **Texturen (Poly Haven, CC0):** Saisontreue Berlin-Variationen (Nasspflaster,
   nasse Fußgängerzone, Beton-Tafel) als optionale Super-Tile-Kandidaten;
   Import nur über das bestehende `MatLib._load_pbr`-Muster + `tools/make_seamless.py`
   (Super-Tile) → Nahtgarantie + CACHE-freundliche Runtime-PNGs ≤ 512².
2. **HDRI (Poly Haven, CC0):** Nur als **Look-Dev-Referenz** (nicht im Spiel);
   die Engine rendert mit prozeduralem Himmel (gl_compatibility, kein IBL).
3. **Außenmodelle:** Keine ungeprüften Fremdmeshes in die Kernszene; bestehende
   Quaternius-/Scitizia-Bestände bleiben unverändert. UAL-2 (Universal Animation
   Library, CC0 laut Katalog 2026-07-19) wäre für **Rig-behaftete** Charaktere
   nutzbar — unser Rig ist prozedural und **hat kein Skelett mit Bone-Namen**,
   daher kein Retargeting möglich (ehrliche Feststellung: nichts einzupassen).
4. **Was NICHT übernommen wird:** sämtliche bereits abgelehnten Motive
   (q-street-*, k-*, ambientCG-Facade-Motiv, Ambulanz/Feuerwehr-GLBs) bleiben
   unverdrahtet. Diese Liste ändert sich durch diese Recherche nicht.

## Textur-Audit & Naht-Fix (Messung, nicht Meinung)

Bestand (vor dem Fix, mittlere abs. Wrap-Naht in 0..255):

| Datei | Vorher | Nachher | Maßnahme |
|---|---|---|---|
| `textures/grass_c.png` (P, 256²) | 35.5 / 35.8 | 35.5 / 35.8 (unverändert) | Super-Tile ergab 145 KB > **Phase-32-Testlimit 130 KB/Datei** → verworfen; Gras-Tint kaschiert die Naht (Vegetationsbasis) |
| `textures/pbr/metal_r.png` | 14.7 / 12.7 | **0.0 / 0.0** | Super-Tile → 512² |
| `textures/pbr/metal_m.png` | 28.4 / 23.4 | **0.0 / 0.0** | Super-Tile → 512² |
| `textures/pbr/plaster_r.png` | 8.3 / 8.4 | **0.0 / 0.0** | Super-Tile → 512² |
| `textures/pbr/concrete_r.png` | 6.0 / 6.9 | **0.0 / 0.0** | Super-Tile → 512² |
| `textures/pbr/wood_ao.png` | 0.5 / 37.6 | **0.0 / 0.0** | Super-Tile → 512² |
| `textures/pbr/wood_n.png` | 5.8 / 35.7 | **2.5 / 8.0** | Super-Tile → 1024² (+R/G-Kanal normalmap-korrekt invertiert) |

Bewusst **nicht** überarbeitet: `asphalt_c`/`concrete_c`/`brick_c` (Phase-32-
Fallbacks, nur bei fehlendem PBR-Satz sichtbar — die PBR-Sets laden korrekt),
sowie alle PBR-Albedo/Normal ≤ ~8 (visuell subliminal). 
`wood_n.png` nach Supertile + exaktem 2×-Rückverkleinern auf 512² = **409 KB**
(Naht 1.3/7.4 — der Rest ist normalmap-üblich durch die entfernten Planken-
Kanten, subliminal). Phase-34-Cap 600 KB/Map unangetastet; PBR-Summe 5.76 MB < 6 MB.

## Prozedurale Detail-Verbesserungen (dieser Stand)

- **FastNoiseLite Domain-Warping** (`MatLib._noise`): Simplex-warp, Amplitude
  12, Frequenz 0.06, 2 Octaves progressive — Putz/Asphalt/Beton/Backstein-Korn
  wirken organisch statt glatt-zufällig. Einmalige Bilderzeugung, 0 Laufzeitkosten.
- **Fassade**: Altbau-Putzflecken (fehlende Stellen), Regen-/Ruß-Streifen,
  Moos-/Schmutz-Saum unten + Soot-Kante oben, Fensterlicht-Nuancen
  (75 % warmweiß / 25 % TV-blau) statt Einheits-Gelb.
- **Backstein**: pro Stein eigener Farbton (deterministischer Hash).
- **Holz**: pro Planke eigener Farbton.
- **MatLib**: Gras-Kachelung 3–4× → 2× (Naht der CC0-Karte wiederholt
  sich seltener, Halme wirken größer, kein Moiré).
- **SoundLib**: 4-ms-Attack-Rampe im BandPass-Pfad (weiße Rauschen-Klicks
  eliminiert) + 2-ms-Fade-Out in `_tone` (klickfreies Ausklingen) — reine
  Synthese-Hüllkurven, 0 Fremdassets, Test-Verträge unverändert.
## Phase 44 — Vollständiger CC0-Austausch + Detail-Schub (2026-12-07, User-OK „all“)

**Ausgangslage:** Nur noch wenige Oberflächen liefen über getönte Maps /
Prozedural-Fallbacks: Rost (Fässer/Rohre), Fels (Ufer/Dach), Humanoid-
Gewebe-Normal, Gras ohne AO.

- **Importiert (ambientCG, Mirror `zuujis-cc0/ambientcg-materials-*`,
  LICENSE = CC0 Legal Code in allen 3 Repos verifiziert 2026-12-07):**
  `Rust002` c 321 KB / n 354 KB / r 37 KB; `Rock001` c 519 KB / n 528 KB
  / r 46 KB; `Fabric001` nur NormalGL (Humanoid-Relief) 267 KB;
  `Grass001` AmbientOcclusion 33 KB.
- **Bezug:** Git-Blob-API (base64), 1K-JPG → 512² (Albedo/Normal) /
  256² (Roughness/AO). Keine Klon des ~300–800-MB-Repos.
- **Naht-Beseitigung:** Super-Tile 2×2 (Albedo/Roughness/AO → Naht **0.00**,
  `tools/make_seamless.py`); Normals gespiegeltes Tile mit R/G-Spiegelung
  (`rust_n` 3.6/2.0 · `rock_n` 13.0/18.4 · `fabric_n` 1.1/1.1 — Roh-Rest
  durch R/G-Invertierung, wie `wood_n` 7.4 / `grass_n` 5.5, subliminal).
- **MatLib:** `rust`/`riverbed`/`roof` jetzt `_apply_pbr` (Tint warm);
  Humanoid: `fabric_n` ersetzt prozedurales Köperbindungs-Normal (Albedo
  bleibt Vertex-Color — Phase-32-Vertrag); `grass_ao.png` aktiviert AO
  automatisch via `_apply_pbr`.
- **Cap-Review (User-OK „all“):** phase34 PBR-Summe **7 MB → 9 MB**,
  Datei-Anzahl 23 → **31**, Ist **8,88 MB**; 600-KB-/Map-Cap unverändert,
  Phase-32-Caps unverändert, Phase-32-Dateien/Zahl **unangetastet**.
- **Poly Haven** (Rusty Metal 02/03, CC0): In dieser Sandbox **nicht
  abrufbar** (Host-Allowlist GitHub/npm/PyPI) — ambientCG Rust002 statt-
  dessen. **ambientCG Tiles** als Dachpfannen-Quelle geprüft: alle
  sichtbaren Sets Keramik-Fliesen → **kein Dachziegel-Set** → verworfen.
- **Fassaden bleiben prozedural** (Berlin-Fensterlogik/DayNight-Emission),
  jetzt mit **FACADE_TEX 512²**: 2-Oktaven-Wandnoise, Nischen-Schatten,
  Fensterbank, Glas-Nuancen pro Fenster — Detail-Schub ohne Fremdassets.
- **Prozedural-Qualität erhöht (Detail, 0 Bytes Fremdassets):** Blut-Splat
  (11 Satelliten + 16-Punkte-Sprühnebel + Randfransen), Warnstreifen
  verwittert (Noise-Erosion + Vergrauung), Humanoid-Stoffgewebe
  (Köperbindung), Noise-Fallback-Feinoktave, Höhen-Normal leitet Größe
  aus dem Bild ab.
- **Verteilung:** `_tex_cache` geteilt → **0 neue Draw Calls**; iGPU-Gesetz
  (kein SSR/SDFGI/SSAO, keine neuen Lichter) unverletzt.

## Phase 43 — CC0-Gras-PBR-Import (2026-12-07, User-Wahl Option (a))

Import nach der Naht-/Qualitäts-Runde 3: die naht­behaftete Phase-32-
Gras-Karte (`textures/grass_c.png`, Naht 35.5/35.8, Super-Tile an der
130-KB-Phase-32-Cap gescheitert) wird für die **Vegetations-PBR-Materialien**
durch **ambientCG Grass001 (CC0 1.0)** ersetzt.

- **Quelle:** Mirror `zuujis-cc0/ambientcg-materials-grass`
  (https://github.com/zuujis-cc0/ambientcg-materials-grass), 1K-JPG,
  Bezug via Git-Blob-API (base64), ~364-MB-Repo nicht geklont.
  LICENSE = CC0 Legal Code (verifiziert); ambientCG-Original:
  https://ambientcg.com (CC0, docs.ambientcg.com/license).
- **Import:** `grass_c` 512² (Albedo, Super-Tile 2×2 → Naht **0.00**),
  `grass_r` 256² (Roughness, Super-Tile → Naht **0.00**), `grass_n` 512²
  (Normal GL, gespiegeltes 2×2 + 2×-Rückverkleinerung, R-Kanal
  spiegelungskorrekt invertiert → Naht **4.8/5.5**, 485 KB).
  Albedo 435 KB, Roughness 34 KB → jede Map unter der 600-KB-Cap.
- **MatLib:** `grass`/`park_lawn` via `_apply_pbr("grass", …)` (Tint
  0.92/1.0/0.86, UV 3×, normal_scale 0.7 — ersetzt `_apply_surface`);
  `leaf`/`bush`/`pine` bleiben grün-getönt, jetzt mit Roughness-Map.
- **Cap-Review (User-OK):** phase34 PBR-Gesamtbudget **6 MB → 7 MB**
  (nur Summe; 600 KB/Map-Cap und Phase-32-Caps unverändert);
  Datei-Anzahl 20 → **23**; aktuelle Summe **6 722 759 B (~6.4 MB)**.
  phase32 (Top-Level, 16 PNGs, 700 KB, 130 KB/Datei) unangetastet.
- **Bewusst nicht importiert:** Displacement + AO (Footprint; jederzeit
  nachrüstbar, Grass001-AO liegt im Set bereit). Phase-32-Vegetations-
  Materialien nutzen jetzt den PBR-Pfad; die alte `grass_c.png` bleibt
  als Fallback im Repo.
- Geteilt über `_tex_cache` → **0 neue Draw Calls**; iGPU-Gesetz
  unverletzt (keine Lichter/GI/SSR/SSAO).

- **Locomotion (HumanoidRig)**: sin^0.8-Fußsatz (aufsetzen schnell/abheben
  langsam), Arm-Pendelung phasenverzögert (−0.45 rad), Ellenbogen-Pump je nach
  Schwung, Torso-Yaw-Ausgleich, Hüft-Bob unverändert. Rein rotatorisch/Positions-
  Delta — keine Node-Struktur, keine Tests berührt.

## Was diese Recherche nicht tut

- Kein neues Fremdasset wurde eingebunden (Policy: jede Datei braucht ASSETS.md-
  Eintrag + Lizenz-Primärquelle; das hier ist der Recherche-Stand davor).
- Keine Änderung an abgelehnten Motiven oder an der iGPU-Budget-Policy.
