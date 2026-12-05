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

## Importierte Modelle (8 GLBs, ~825 KB)
| Datei | Original | Autor | Kategorie |
|---|---|---|---|
| `vehicles/sedan.glb` | q-cars-normalcar1 | Quaternius | Zivilfahrzeug |
| `vehicles/police.glb` | q-cars-cop | Quaternius | Polizeifahrzeug |
| `vehicles/taxi.glb` | q-cars-taxi | Quaternius | Taxi |
| `characters/human.glb` | k-blocky-characters-character-a | Kenney | Fußgänger |
| `weapons/pistol.glb` | k-weapon-pistol | Kenney | Pistole |
| `weapons/smg.glb` | k-weapon-machinegun | Kenney | MP/SMG |
| `weapons/shotgun.glb` | k-weapon-shotgun | Kenney | Pumpgun |
| `weapons/rifle.glb` | q-guns50-assaultrifle-1 | Quaternius | Sturmgewehr |

## Anpassungen („passend gemacht")
- **Self-contained:** Quaternius-Autos und alle Waffen nutzen flache
  Material-Farben (keine externen Texturen). Die Kenney-Blocky-Figur verwies
  auf eine fehlende Atlas-Textur (`Textures/texture-a.png`); die Textur-Referenz
  wurde aus dem GLB entfernt (JSON-Chunk: images/textures/samplers gestrippt).
- **Vertex-Color-Baking:** `SkinLib` merged zur Laufzeit alle Oberflächen eines
  Modells zu **einem** ArrayMesh und backt die Material-Farben als Vertex-Colors
  → **1 Draw Call pro Modell**, mehrfarbig, keine Textur-Abhängigkeit. Die Figur
  wird nach Teilnamen eingefärbt (Kopf/Arme = Haut, Torso = Shirt, Beine = Hose).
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
- **Menschen:** `CrowdSystem`-MultiMesh nutzt den Menschen-Skin (120 Fern-Passanten,
  weiterhin 1 Draw Call). Nahe NPCs/Spieler behalten ihr prozedurales Rig
  (Animation/Gore/Outfit-Kompatibilität).
- **Waffen:** FP/TP-Visual nutzt den Waffen-Skin (mit Muzzle-Marker); der modulare
  `WeaponMeshAssembler` bleibt für Werkbank/Vorschau und nicht gemappte Waffen.

Fehlende Modelle fallen automatisch auf die prozeduralen Meshes zurück. Das
iGPU-Gesetz bleibt unangetastet (keine neuen Lichter, kein GI/SSR, keine
GPU-Partikel). GDScript bleibt 100 % eigen.

> Für einen späteren PCK-Export die GLBs in den Export-Include-Filter aufnehmen
> (`*.glb`). Aktuell läuft das Projekt direkt aus dem Quellordner (`--path .`).
