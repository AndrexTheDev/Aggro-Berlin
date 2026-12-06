# Phase 36 — HL2-Physik + Grafik-Finalisierung (Recherche, Umsetzung, Budget)

**Auftrag (2026-12-04):** Grafik UND sämtliche Physik-Systeme systematisch auf
mindestens Half-Life-2-Niveau — ausdrücklich „alles“, inkl. Assets, Modelle,
Skins, Animationen. iGPU-Rahmen bleibt (Intel UHD/AMD Vega, 8 GB, gl_compatibility,
60 FPS, 720p, GitHub-Budget < 1 GB bzw. < 2 GB hart, Assets fest im Repo, keine
Runtime-Downloads). Phase 35 blieb Grundlage; P36 baut physisch auf (Source-
Parität) und schließt die verbliebenen Grafik-Lücken (Wasser-Normal-Map,
Detail-Texturen, prozedurale Hit-Reaktionen).

**Ergebnis:** PhysicsMatLib (14 Source-$surfaceprop-artige PhysicsMaterial-
Presets, geteilt/gecacht) + Verdrahtung an Trümmer/Props/Ragdoll, zentrale
geschwindigkeitsabhängige Lenkbegrenzung (Spieler + KI), 2 weitere Crowd-Stufen
(8 Varianten statt 4), SUV + Sportwagen (Quaternius CC0, verifiziert), eigene
gekachelte Wasser-Normal-Map, HL2-Detail-Micro-Normal-Overlay auf allen PBR-
Oberflächen, prozedurale Hit-Flinch-/Lande-Dip-Animation am Humanoid-Rig.
Volle Regression **35/35 PASS** (Smoke + phase2–36), P36-Headless-Test PASS,
`perf_probe` PHASE 36 EXIT 0.

---

## A — Source/$surfaceprop → Godot (Detail-Recherche)
Quellen: Valve Developer Community — „Prop physics“, „$surfaceprop“,
„Material surface properties“; Godot-4-Engine (PhysicsMaterial), Godot-3/Bullet-
Erbe (`friction_combine_mode`).

HL2 (Havok) koppelte **Reibung, Elastizität und Dichte an eine
Oberflächen-Kategorie** (Fleisch, Metall, Holz, Beton, Gummi, Glas, Plastik,
Eis …) statt an einzelne Körper. Das erlaubte dem Designer, „Creme-Was-ist-das“
überall konsistent zu lösen: Eine Kiste aus „Wood“ verhält sich überall gleich,
Glasscheiben brechen ähnlich, Fleisch fühlt sich weich an.

**Transfer nach Godot 4:** Godot 4 bietet **keine konfigurierbare
friction_combine_mode-Enum** (Godot-3/Bullet-Erbe, siehe PHASE22_RESEARCH.md,
„Reibungs-Falle“). Der Jolt-Kontakt kombiniert die beteiligten Material-Werte
implizit. Wir modellieren die $surfaceprop-Kategorien deshalb als
**geteilte, gecachte PhysicsMaterial-Ressourcen** (`PhysicsMatLib`):

- Einmal erzeugt, engine-weit wiederverwendet (Referenz-Zählung) → **keine
  per-Body-Allokation, keine Simulationskosten**, nur Kontakt-Konstanten.
- Werte sind **gegen Bodenkontakt kalibriert und relativ** zu lesen (Reifen/
  Haut/Holz gegen Welt), nicht als absolute Havok-Konstanten — die Dichte wird
  über die bestehende Massen-Logik der jeweiligen Systeme gesteuert, nicht über
  die Lib (Havok-Dichtedaten sind geschlossen; eigene Kalibrierung).
- 14 Kategorien: asphalt 0.92/0.02, concrete .86/.03, plaster .74/.04,
  brick .78/.05, wood .62/.09, metal .38/.18, glass .22/.28, plastic .55/.22,
  rubber 1.10/.55, grass .80/.00, dirt .75/.00, flesh .95/.02, ice .06/.05,
  default .70/.05.

## B — Verdrahtung (wer nutzt was)
| Ort | Material-Quelle | Warum |
|---|---|---|
| **Destruction-Trümmer** (`destruction_system.gd`) | `PhysicsMatLib.get_material(material)` je Shard (Fallback “wood”) | Red-Faction-Trümmer bekommen gefühlsechte Oberfläche (Holz prallt/gleitet anders als Ziegel) |
| **Welt-Props** (`prop_factory.gd`) | `_phys_kind_for(mat)`: rust/metal/hull/gunmetal→metal; wood/deck/plywood→wood; brick→brick; concrete/roof/riverbed/plaster/rubble_plaster/park_path→concrete; boots/tire→rubber; glass/window→glass; grass/park_lawn/leaf/bush/pine→grass; Fallback wood | Alle RigidBody-Props des Kiez (Mülltonnen, Bänke, Schilder …) |
| **Ragdoll** (`ragdoll.gd`) | flesh + linear_damp 0.15, angular_damp 0.45 | Leichen/Humanoide dämpfen realistisch, vorher generisch |
| **HumanoidRig** (`humanoid_rig.gd`) | — (prozedural) | Flinch/Lande-Dip statt Physik — Body-Mesh ist Animations-Treiber, keine neue Physik-Last |
| **Fahrzeuge** (`sandbox_vehicle.gd`) | — | Längsdämpfung/Grip unverändert (Physik getestet, P20/P26/P31) |

**Nicht verdrahtet (bewusst):** Räder/Reifen (Standard-Physik stabil, P22
„Reibungs-Falle“ — keine Experimente am Panzer/Rad-Verhalten), WaterLib
(Auftrieb), Schnee/Eis als dynamisches System (außerhalb P36-Scope, kein
bestehender Eis-Körper im Spiel).

## C — Grafik-Seite (Wasser + Detail + prozedurale Animation)
1. **Wasser-Normal-Map (`assets/textures/water_n.png`, 109 854 B, RGB):**
   eigene, nahtlos kachelbare 256²-Kräuselung (mathematisch erzeugt, keine
   Fremdlizenz). Der Wasser-Shader (`world/water.gdshader`) nutzt sie bei
   `has_normal_map > 0.5` statt des alten Sinus-Paars; zwei rotierte UV-
   Oktaven (0.055/0.118 Frequenzen, zeitlich versetzt) erzeugen bewegte
   Reflexionsstörung. **WaterLib-Wellenphysik (0.012 m Amplitude) bleibt
   unverändert** — Shader-Normale ≠ Simulationsamplitude.
2. **HL2-Detail-Textur (`assets/textures/detail_n.png`, 72 331 B, RGB):**
   Micro-Normal-Overlay (HL2-Signatur: Basis-Albedo + Detail-Normale, das
   bricht den „matten“ Look bei Nahsicht auf). In `MatLib._apply_pbr/
   _apply_surface/_apply_detail` verdrahtet auf **DETAIL_UV_1** (unsere
   prozeduralen Meshes tragen kein UV2 — Detail teilt sich die Weltmetrik des
   Basis-Tiles; DETAIL_UV_2 wäre mit prozedurale Chunks/Streaming
   inkonsistent). **Mischstärke ist in den RGB-Normalen eingebacken**
   (Slerp Richtung flacher Normale, Faktor 110/255) — der Shader-Mix
   bleibt `Mix`, keine Material-Parameter-Änderung. Nahtlos kachelbar, 8-fach
   gedreht/sanft gemittelte Oktave → keine Wiederholungsartefakte.
3. **Prozedurale Hit-Reaktionen (HumanoidRig):** `flinch(world_dir, strength)`
   (Feder-Dämpfer auf Rig-lokalen XZ, oszilliert um 0, klingt ab; Body/Head/
   Arme gekoppelt) und `land_dip(strength)` (Beine einknicken, Arme seitlich,
   kosinus-gedämpfte Feder). Angebunden an `npc_dummy.apply_damage` und
   `player_controller.apply_damage` (nur Third-Person-Mesh; reine Vertikal-
   Treffer ohne horizontalen Richtungsvektor lösen keinen Rückstoß aus) sowie
   `player_controller.resolve_landing` (harte Landung ab sink > 4 m/s).
   **Kein Skelett/GLB-Retargeting** — Gore/Outfit/IK/Ragdoll bleiben
   funktionsfähig.
4. **Lenkbegrenzung (GTA/HL2-Parität):** `sandbox_vehicle.gd` multipliziert
   `steering` (Spielersteuerung UND KI `_drive_traffic`/`_drive_police`) mit
   `clampf(1 − speed/55, 0.28, 1.0)` — volle Sperre nur bei niedriger
   Geschwindigkeit, bei Tempo linear fallend. Verhindert Übersteuern/
   Ausbrechen (HL2-Fahrgefühl > Arcade).

## D — Assets & Lizenzverifikation (Stand 2026-12-04)
| Asset | Quelle | Lizenz | Verifikation |
|---|---|---|---|
| `vehicles/suv.glb` (194 716 B) | Touhid-HZ/shooter-asset-library (`assets/vehicles/q-cars-suv.glb`) ← Quaternius „Cars Pack“ | **CC0-1.0** | Pack-Seite quaternius.com/packs/cars.html nennt License „CC0“ mit Link auf creativecommons.org/publicdomain/zero/1.0/ (abgerufen 2026-12-04); Repack-ATTRIBUTION.md „All 3D models … CC0 1.0 Universal“; GLB selbst referenziert **keine externen Images** (trimesh-konvertiert, 6 Materialien) |
| `vehicles/sport.glb` (181 932 B) | Touhid-HZ-Repack (`q-cars-sportscar.glb`) ← Quaternius Cars | **CC0-1.0** | dito (7 Materialien) |
| `characters/crowd_4..7.glb` | kayquer/scitizia-pessoas-64 (Multidão) | **CC0-1.0** | Repo-LICENSE-Datei („Creative Commons Legal Code — CC0 1.0 Universal“), bereits P34-Provenienz; Animationen gestrippt (`.cache/strip_glb_anim.py`) |
| `detail_n.png`, `water_n.png` | **eigen** (mathematisch erzeugt, PIL/math, RGB) | n/a (eigen) | keine Fremdrechte, kachelbar |
| ~~Kenney k-car-van/truck~~ | Touhid-HZ-Repack | — | **VERWORFEN:** verweist auf externes `Textures/colormap.png`, das im Repack fehlt (contents API 404, Tree ohne die Datei) → unbrauchbare Texturreferenz. Nicht re-probieren. |

**Lizenz-Schwierigkeit gelöst:** Phase-35-CREDITS nannte „Quaternius CC0“
unverifiziert. Verifikation bestätigt CC0 für das Cars-Pack (Originalautor
Quaternius, 2018). Für **neue** Quaternius-Downloads bleibt die QAL-v1.0-
Vorsicht bestehen (Roh-Redistribution verboten); diese beiden Dateien sind
CC0 belegt. `perf_probe` nennt „Quaternius CC0“ — korrekt.

## E — Budgets & Regression
- **17 GLBs gesamt 2 466,3 KB** (max. Datei 202 328 B / crowd_6, Limit 200 KB → 197,6 KB).
- **16 Root-Texturen 568,5 KB** (PBR-AO 512²-Set + detail/water/sky separat).
- **Repo-Budget:** Phasen-Tests prüfen < 1 GB / Datei < 100 MB; Assets ≈ 8,7 MB.
- **Voll-Regression:** Smoke + Phase 2–36 = **35/35 PASS** (P32/P33/P34 Limits
  aktualisiert: 16 PNGs / 700 KB Gesamt / 130 KB je Datei; 17 GLBs / 2 600 KB /
  loaded_model_count 17; 8 Menschen-Varianten / 8 Crowd-Varianten). P36 PASS:
  alle 15 Checks (MatLib, Props/Ragdoll/Trümmer-Physik, Lenkbegrenzung,
  SUV/Sportwagen, 8 Crowd-Varianten, Wasser, Detail-Texturen, Hit-Reaktion,
  Atmosphäre, GitHub-Budget, Systeme, iGPU-Gesetz).
- **perf_probe PHASE 36 (EXIT 0, 280 Chunks):** Surfaces **714** · Tris
  **231 004** · Shapes **368** · MultiMesh **120** · RAM **103,4 MB** ·
  Nodes **2 287** · 21 Destruction-Strukturen · Tracing OK.
  Δ P35→P36: +14 Surfaces (SUV+Sportwagen), +8.004 Tris (Detail/Auto-Meshes),
  +2 Shapes, +3,4 MB RAM, +28 Nodes — im iGPU-Rahmen.

## F — HL2-Zielbild (Status)
| HL2-Element | Stand |
|---|---|
| $surfaceprop / Havok-Kategorien | **PhysicsMatLib** (14 Presets, geteilt) + Verdrahtung Trümmer/Props/Ragdoll |
| Detail-Texturen | **detail_n.png** (Micro-Normale, DETAIL_UV_1, eingebackene Stärke) |
| Wasser (Reflexion+Kräuselung) | **water_n.png** (eigene Normale, 2 UV-Oktaven) — WaterLib unverändert |
| Hit-/Death-Feedback | **flinch/land_dip** prozedural (Feder-Dämpfung), Gore unverändert |
| Radiosity Normal Mapping / Lightmaps | unmöglich (prozedurales Chunk-Streaming, keine baked Lightmaps) — Annäherung: 512² PBR + AO + Hemisphere/Fog (P35) |
| Ambient Cube / Cubemap-Specular | ProceduralSky-Radiance spiegelt auf Metall/Low-Roughness (P35) — kein `$envmap`-Äquivalent geplant (iGPU) |
| Charaktere | Hero-Skin (P35) + 8 Scitizia-Crowd-Varianten (P36) |

## G — Zurückgestellt / Offene Punkte
- **Echte baked Lightmaps/Radiosity** — technisch inkompatibel mit dem
  prozeduralen Streaming (keine UV2-Pipeline, keine statische Welt zum
  Backen). Weiterhin nur HL2-Näherung.
- **Nahkampf-Humanoid auf GLB-Rigg umstellen** — hohes Risiko (Gore/IK/Outfit/
  Ragdoll hängen am prozeduralen Rig), bleibt prozedural.
- **Dynamisches Eis/Schnee** (ice-Preset ist da, aber kein dynamisches Eis-
  System) — außerhalb Budget/Scope.
- **Motorrad-/Bus-/LKW-GLB-Skins** — keine lizenzverifizierten kleinen
  SUV/Van/LKW-Quellen gefunden, die BEIDE Bedingungen (self-contained + CC0
  belegt) erfüllen; Van/Truck konkret verworfen (s. D).
- **Animations-Chunks (Idle/Walk aus GLB)** — bewusst nicht: MultiMesh-Crowd
  kann keine Per-Instanz-Skelett-Animation; nahe NPCs nutzen das prozedurale
  Rig.

## Quellen
- Valve Developer Community: „Prop physics“ (developer.valvesoftware.com/wiki/Prop_physics) — Kategorie-Struktur, keine Konstanten.
- Valve Developer Community: „$surfaceprop“ / „Material surface properties“.
- quaternius.com/packs/cars.html (abgerufen 2026-12-04) — Cars Pack, License CC0.
- github.com/Touhid-HZ/shooter-asset-library (ATTRIBUTION.md) — Repack, CC0-1.0.
- github.com/kayquer/scitizia-pessoas-64 (LICENSE) — Scitizia People, CC0-1.0.
- docs.godotengine.org — Compatibility-Renderer (kein SDFGI/SSR/SSAO/GI), PhysicsMaterial.
- PHASE22_RESEARCH.md — „Reibungs-Falle“, keine friction_combine_mode in Godot 4.
- PHASE32–35_RESEARCH.md — PBR/512²/AO-Budget, Crowd-Provenienz, HL2-Grundrecherche.
- `.cache/strip_glb_anim.py` — Animations-Strip (lokal, nicht committet).
