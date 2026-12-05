# Low-Poly-Modell-Assets — Provenienz & Lizenz

Alle Modelle in diesem Ordner sind **CC0 1.0 Universal (Public Domain)**.
Freie Nutzung (auch kommerziell), Veränderung und Weitergabe erlaubt; keine
Namensnennung erforderlich. Diese Datei dokumentiert die Herkunft.

## Quelle
- **Sammlung:** `Touhid-HZ/shooter-asset-library` — 3.300+ CC0-GLBs, repackt
  aus den CC0-Packs von **Kenney** (kenney.nl) und **Quaternius** (quaternius.com).
- **Repo:** https://github.com/Touhid-HZ/shooter-asset-library
- **Lizenz:** CC0-1.0, belegt durch `ATTRIBUTION.md` des Repos („All 3D models
  … released under the Creative Commons CC0 1.0 Universal license").
- **Bezug:** ausschließlich die 8 benötigten GLB-Dateien über die GitHub-API
  (`api.github.com/.../contents/assets/<kategorie>/<datei>.glb`, base64),
  **nicht** das 274-MB-Gesamt-Repo.

## Importierte Modelle (11 GLBs, ~1.410 KB)
| Datei | Original | Autor | Kategorie |
|---|---|---|---|
| `vehicles/sedan.glb` | q-cars-normalcar1 | Quaternius | Zivilfahrzeug |
| `vehicles/police.glb` | q-cars-cop | Quaternius | Polizeifahrzeug |
| `vehicles/taxi.glb` | q-cars-taxi | Quaternius | Taxi |
| `characters/human.glb` | scitizia multidao_01 | kayquer (kkyqr) | Fußgänger (realistisch) |
| `characters/crowd_1.glb` | scitizia multidao_02 | kayquer (kkyqr) | Fußgängerin (realistisch) |
| `characters/crowd_2.glb` | scitizia multidao_03 | kayquer (kkyqr) | Älterer Fußgänger (realistisch) |
| `characters/crowd_3.glb` | scitizia multidao_04 | kayquer (kkyqr) | Ältere Fußgängerin (realistisch) |
| `weapons/pistol.glb` | k-weapon-pistol | Kenney | Pistole |
| `weapons/smg.glb` | k-weapon-machinegun | Kenney | MP/SMG |
| `weapons/shotgun.glb` | k-weapon-shotgun | Kenney | Pumpgun |
| `weapons/rifle.glb` | q-guns50-assaultrifle-1 | Quaternius | Sturmgewehr |

## Phase 34 — realistische Menschen (Scitizia, CC0)
Die blockige Kenney-Figur (`human.glb`, Phase 33) wurde durch **realistische,
durchgehende Scitizia-Menschen** ersetzt (ausdrücklich „keine Blocky-Menschen").
- **Quelle:** `kayquer/scitizia-pessoas-64` — https://github.com/kayquer/scitizia-pessoas-64
  (Itch: https://kkyqr.itch.io/scitizia-people). **Lizenz: CC0-1.0**, belegt durch
  die `LICENSE`-Datei des Repos („Creative Commons Legal Code — CC0 1.0 Universal").
- **Auswahl:** 4 Crowd-Varianten (`multidao_01..04`, „Multidão"-Figuranten):
  Mann/Frau/älterer Mann/ältere Frau, verschiedene Kleidung. Je **ein durchgehendes
  Skinned-Mesh** (~1.166–1.226 Tris, 19-Bone-Rig) mit **eingebetteter 256×512-PNG-Textur**
  (Y up, Blick nach +Z, Füße auf y = 0, Höhe 1,57–1,93 m).
- **Bezug:** nur die 4 benötigten GLBs über die GitHub-API (base64), nicht das
  37-MB-Gesamt-Repo.
- **Footprint-Optimierung:** die 10 Skelett-Animations-Clips wurden aus den GLBs
  **gestrippt** (die Fern-Crowd driftet prozedural, MultiMesh kann keine
  Per-Instanz-Skelett-Animation) → je Datei ~165–179 KB statt ~250–271 KB
  (`.cache/strip_glb_anim.py`, kompakter BIN-Chunk, Khronos-konform).
- **Lizenzhinweis Quaternius:** Die bereits in Phase 33 importierten Quaternius-
  Kopien (Autos/Gewehr) bleiben CC0 (Provenienz oben). Für **neue** Assets wird
  Quaternius gemieden, da die aktuelle QAL v1.0 (28.08.2026) Roh-Redistribution
  verbietet; Scitizia ist explizit CC0 und unkritisch.

## Anpassungen („passend gemacht")
- **Self-contained:** Quaternius-Autos und alle Waffen nutzen flache
  Material-Farben (keine externen Texturen). Die Scitizia-Menschen bringen ihre
  **PNG-Textur eingebettet** im GLB mit (kein externer Download, keine fehlende
  Referenz) — die benötigte `.png` steckt fest in der Datei.
- **Fahrzeuge/Waffen — Vertex-Color-Baking:** `SkinLib` merged zur Laufzeit alle
  Oberflächen zu **einem** ArrayMesh und backt die Material-Farben als Vertex-Colors
  → **1 Draw Call pro Modell**, mehrfarbig, keine Textur-Abhängigkeit.
- **Menschen — Textur-Pfad (Phase 34):** `SkinLib._get_textured_human` behält UVs
  und die echte PNG-Textur (realistischer Look statt Blocky), backt zusätzlich
  Vertex-Colors aus der Textur (Kompatibilität/Fallback) und normalisiert auf 1.8 m.
  Gerendert wird die Textur (`vertex_color_use_as_albedo = false`), 1 Mesh/Draw Call.
- **Normalisierung:** Autos auf die Spiel-Karosserie (1.7 × 1.15 × 3.5 m,
  Basis y ≈ 0.12), Mensch auf 1.8 m (Füße y = 0), Waffen auf typische Länge
  (0.34–0.72 m, Lauf nach −Z, Muzzle-Marker am vorderen Ende).

## Einbindung
`SkinLib` (Autoload) lädt die GLBs zur Laufzeit via `GLTFDocument.append_from_file`
→ `generate_scene` (kein Editor-Import, Template-Build-tauglich), merged + backt
+ normalisiert einmalig und cached die Meshes (geteilt). Integration:
- **Fahrzeuge:** `SandboxVehicle._chassis_mi` nutzt den Karosserie-Skin; Collider,
  Räder, Physik und `paint_color` bleiben unverändert (Wunsch-Lack tönt das
  Vertex-Material ein, Standard-Lack zeigt die Modell-Lackierung).
- **Menschen:** `CrowdSystem` nutzt **4 realistische Varianten** (`get_human_variants`),
  je eine MultiMeshInstance (1 Draw Call pro Variante), Round-Robin verteilt →
  120 Fern-Passanten, lebendige Vielfalt statt einheitlicher Blocky-Menschen.
  Nahe NPCs/Spieler behalten ihr prozedurales Rig (Animation/Gore/Outfit-Kompatibilität).
- **Waffen:** FP/TP-Visual nutzt den Waffen-Skin (mit Muzzle-Marker); der modulare
  `WeaponMeshAssembler` bleibt für Werkbank/Vorschau und nicht gemappte Waffen.

Fehlende Modelle fallen automatisch auf die prozeduralen Meshes zurück. Das
iGPU-Gesetz bleibt unangetastet (keine neuen Lichter, kein GI/SSR, keine
GPU-Partikel). GDScript bleibt 100 % eigen.

> Für einen späteren PCK-Export die GLBs in den Export-Include-Filter aufnehmen
> (`*.glb`). Aktuell läuft das Projekt direkt aus dem Quellordner (`--path .`).
