# Phase 33 — Low-Poly-Skins: CC0-Modelle für Menschen, Waffen & Fahrzeuge

## A. Scope
Nutzerwunsch: „kleine freie Low-Poly-Skins für Menschen, Waffen und Fahrzeuge
recherchieren, fest ins Repo übernehmen; alle Assets müssen passen oder passend
gemacht werden; alles systematisch."

Scope-Entscheidung: Wie Phase 32 (Texturen) wird die „keine Fremdassets"-Praxis
**für 3D-Modelle** ausdrücklich aufgehoben (Nutzerauftrag). GDScript bleibt 100 %
eigen. Aufgenommen werden nur **lizenzsaubere (CC0), winzige, self-contained**
Low-Poly-GLBs, die ans Spiel angepasst werden (Maß/Ausrichtung/Integration).
Physik, KI, Waffen-Stats und das modulare Waffen-System bleiben erhalten.

## B. Recherche & Quellenwahl
Anforderung: klein, frei, repo-sicher, über erlaubte Hosts ladbar, self-contained.

- **Gewählt: `Touhid-HZ/shooter-asset-library`** (CC0-1.0, belegt via
  `ATTRIBUTION.md`). 3.309 GLBs aus Kenney- und Quaternius-Packs, dateiweise
  über die GitHub-API beziehbar (nicht das 274-MB-Repo).
- **Fahrzeuge: Quaternius `q-cars-*`** — flache Material-Farben, **0 Texturen**,
  self-contained (normalcar1/cop/taxi). Kenney `k-car-*` verwiesen auf eine
  externe `Textures/colormap.png`, die im Repo fehlt → verworfen.
- **Waffen: Kenney `k-weapon-*`** (pistol/machinegun/shotgun, flache Farben,
  0 Texturen) + Quaternius `q-guns50-assaultrifle-1` (flach, 0 Texturen).
- **Mensch: Kenney `k-blocky-characters-character-a`** — benannte Teile
  (head/torso/arm/leg), verwies auf fehlende `texture-a.png`; Textur-Referenz
  aus dem GLB gestrippt, Färbung stattdessen per Vertex-Color nach Teilnamen.
- Verworfen: Quaternius-Characters (1–2 MB pro Modell → zu groß), Kenney
  mini-characters (Atlas-Textur nötig), Poly-Haven-Mirrors (zu groß/andere Hosts).
- Lizenzprüfung: `ATTRIBUTION.md` via API gelesen = CC0 1.0 für alle Modelle.

## C. Bestands-API (Integrationsstellen)
- `SandboxVehicle._build_chassis`: Collider-Box (1.8×0.9×3.6) + 2-Box-Visual
  (`_chassis_mi`), `_apply_paint` setzt `material_override`, Räder separat.
- `CrowdSystem._build_mesh`: 1 MultiMesh (3-Box-Humanoid, use_colors), 120 Instanzen.
- `WeaponSystem.equip`: `_fp_weapon`/`_tp_weapon = WeaponMeshAssembler.assemble(w)`,
  `_muzzle = _fp_weapon.get_node("Muzzle")`. Assembler = modular (7 Slots), von
  phase3-Test direkt geprüft; Werkbank nutzt ihn ebenfalls.
- Tests, die erhalten bleiben müssen: phase3 (Assembler + Muzzle), phase11/18
  (`paint_color`), phase26 (Rad-Material), phase27 (Körper-Rig-Material).

## D. Architektur-Entscheidungen
1. **Runtime-GLB-Load:** `GLTFDocument.append_from_file` + `generate_scene`
   (im Template-Build verfügbar, kein Editor-Import). Fehlende Datei → leer →
   prozeduraler Fallback.
2. **Vertex-Color-Baking statt Multi-Material:** Alle Oberflächen eines Modells
   werden zu **einem** ArrayMesh gemerged; die flachen Material-Farben werden als
   Vertex-Colors gebacken (1 Draw Call, mehrfarbig, keine externen Texturen).
   Mensch: Färbung nach Teilnamen (Haut/Shirt/Hose).
3. **Normalisierung aufs Spiel:** Autos nicht-uniform auf 1.7×1.15×3.5 m
   (Basis y≈0.12), Mensch uniform auf 1.8 m (Füße y=0), Waffen uniform auf
   0.34–0.72 m Länge (Lauf −Z, Muzzle-Marker vorn). Maß wird in die Mesh-Daten
   gebacken (append_from mit Normalisierungs-Transform, erhält Vertex-Colors).
4. **Integration ohne Systembruch:**
   - Fahrzeug: nur `_chassis_mi.mesh`/Material getauscht; Collider/Räder/Physik
     und `paint_color` unverändert. Wunsch-Lack tönt das Vertex-Material, Standard
     zeigt die Modell-Lackierung. Polizei-Lichtdach nur beim prozeduralen Fallback.
   - Mensch: nur das Crowd-MultiMesh-Mesh getauscht (rein visuell, keine KI/Gore).
     Nahe NPCs/Spieler behalten ihr Rig (Animation/Gore/Outfit).
   - Waffe: FP/TP-Visual = Skin (mit Muzzle) für gemappte Typen, sonst Assembler.
     Werkbank/Vorschau bleiben modular. Typ-Mapping über Namen (Reihenfolge
     Shotgun→SMG→Rifle→Pistole, da „Maschinenpistole" „pistole" enthält).
5. **iGPU-Gesetz unverändert:** keine neuen Lichter/GI/SSR/GPU-Partikel. Skins
   sind Mesh + Vertex-Color-Material; Schatten aus bei Waffen/Crowd.

## E. Lib-Vertrag (SkinLib, Autoload)
- `const MODEL_DIR := "res://assets/models/"`, Cache pro Modell-id.
- `get_vehicle_skin(role) -> {mesh, material}` (sedan/police/taxi, normalisiert).
- `get_human_skin() -> {mesh, material}` (1.8 m, Vertex-Colors nach Teilen).
- `build_weapon_skin(type) -> Node3D` (Body-Mesh + Muzzle-Marker; pistol/smg/shotgun/rifle).
- `weapon_type_for(w) -> String` (Namens-Mapping, "" = Fallback) — seit 2026-12-07
  in `SkinUtil` (zustandslos, aus `SkinLib` ausgelagert).
- `loaded_model_count() -> int`.
- Intern: `_load_merged(id, human)` (GLB → 1 Mesh + Vertex-Colors),
  `_get_normalized(...)` (Maß-Baking). Helfer ohne Zustand (`seq`, `sample_tex`,
  `bake_transform`) liegen in `skin_util.gd`; `_human_part_color` war toter Code
  und wurde entfernt.

## F. Umsetzung und Verifikation
**Gebaut:** 8 CC0-GLBs unter `assets/models/` (+ CREDITS.md), `SkinLib`-Autoload,
Integration in `SandboxVehicle` (Chassis), `CrowdSystem` (Mensch), `WeaponSystem`
(FP/TP). Mensch-GLB texturfrei gestrippt.

**Verifikation (alle EXIT 0, kein SCRIPT ERROR, keine fehlenden Texturen):**
- `phase33_test`: **PASS, 11 Checks** (Dateien/Budget, Fahrzeug-Skins, Menschen-
  Skin, Waffen-Skins, Typ-Mapping, Fahrzeug-Integration [Collider/Räder erhalten],
  Paint, Crowd-Integration, Waffen-Integration [Muzzle], Fallback, iGPU-Gesetz).
- **Voll-Regression 33/33** (Smoke + Phase 2–33, Save vor jedem Test gelöscht).
- Welt-Smoke EXIT 0; `perf_probe` PHASE 33.

**Geometrie-Budget (perf_probe, 280 Chunks, sauberer Save):**
697 Surfaces · 83.408 Dreiecke · 366 Shapes · 120 MultiMesh · 83,9 MB RAM · 2.256 Nodes.
Δ P32→P33: **−8 Surfaces / +39.844 Tris / ±0 Shapes / +0,8 MB / −15 Nodes**.
Die echten Low-Poly-Modelle kosten **mehr Dreiecke, aber weniger Draw Calls und
Nodes** (1 Mesh/Modell statt vieler Box-Teile); CollisionShapes unverändert
(Physik erhalten). 83K Tris bleiben weit im iGPU-Budget. Repo: 825 KB für 8 Modelle.

**Zurückgestellt (dokumentiert):** Nahe NPC-/Spieler-Körper auf GLB umstellen
(Rig/Animation/Gore/Outfit-Kompatibilität), animierte Charaktere, Waffen-
Modul-Visualisierung auf GLB-Basis, weitere Fahrzeugtypen (Bus/LKW/Motorrad).

## Quellen
- [1] Touhid-HZ/shooter-asset-library (CC0-1.0, Kenney+Quaternius, ATTRIBUTION.md):
  https://github.com/Touhid-HZ/shooter-asset-library
- [2] Kenney (CC0, Quelle der Blocky-Characters/Waffen/Car-Kit): https://kenney.nl
- [3] Quaternius (CC0, Quelle der Cars/Guns): https://quaternius.com
- [4] Cinevva — Best Free 3D Model Sites (CC0-Übersicht, GLB-Empfehlung):
  https://app.cinevva.com/guides/free-3d-model-sites
- Lizenz: CC0 1.0 Universal (via ATTRIBUTION.md geprüft). Provenienz in
  `assets/models/CREDITS.md`. GDScript 100 % eigen.
