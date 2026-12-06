# Phase 35 — Half-Life-2-Grafikziel + Hauptcharakter + System-Check (Recherche & Umsetzung)

**Auftrag (2026-12-05):** GitHub-Datenlimit (≈1–2 GB) statt Arena-Cap einhalten,
das gesamte Spiel darunter halten; systematisch weiter nach freien Komponenten
recherchieren und benötigte Dinge fest ins Repo; passenden **Hauptcharakter-Skin**
finden; **Gore-System** prüfen/verbessern; **modulare Waffen per Werkbank mit den
Skins** funktionsfähig halten; **Red-Faction-artige zerstörbare Umgebung** prüfen;
**Half-Life-2-Grafik** als Ziel — alles systematisch und im Detail recherchieren.

**Ergebnis:** HL2-PBR-Upgrade (512² + AO + Atmosphäre), skulpturaler **Hero-Skin**
(nicht blockig, Gore/Outfit/IK bleiben), Waffen-**Koexistenz** (Skin ↔ Assembler),
**Gore+** (varied Splats + Blutpfützen), GitHub-Budget verankert. Voll-Regression
**34/34**, Gore/Werkbank/Destruction explizit verifiziert.

---

## A — GitHub-Größenlimit (Recherche)
Quellen: GitHub Docs „About large files" + „Repository limits" + GitProtect.
- **Einzeldatei:** Warnung ab **50 MiB**, **hart blockiert ab 100 MiB** (Browser-Upload 25 MiB). Größer nur via Git LFS / Releases.
- **Repo:** empfohlen **< 1 GB**, „stark empfohlen" **< 5 GB** (soft). GitProtect: Free/Pro ~**2 GB** Richtwert pro Repo. Push-Size hart bei 2 GB. On-disk (.git) empfohlen < 10 GB.
- **Einzelobjekt:** empfohlen < 1 MB, hart 100 MB.
- **Konsequenz für uns:** Budget-Ziel **Repo < 1 GB** (hart < 2 GB), **jede Datei < 100 MB**. Aktuell **~8,85 MiB** Spielinhalt → riesiger Spielraum für HL2-Detail. In `phase35_test` verankert (Repo < 1 GB, Datei < 100 MB); Asset-Budget auf < 256 MiB gehoben (vorher Arena-basiert 4 MiB).

## B — Half-Life-2 / Source-Engine-Rendering (Detail-Recherche)
Quellen: Valve GDC 2004 „Half-Life 2 Shading" (McTaggart), „Shading in Valve's Source Engine" (Mitchell 2006), Valve Developer Community ($envmap), Ambient-Cube-Analyse.
HL2 (Nov 2004, DirectX 9, ps_2_0/2_b) Look entsteht aus:
1. **Radiosity Normal Mapping** — baked Lightmaps (vrad-Radiosity, ~4″×4″ Luxel) + per-pixel **Normal-Maps**. Drei Basis-Vektoren pro Lightmap-Texel → GI-Detail mit Normal-Maps kombinierbar. **Das Kern-Look-Element.**
2. **Ambient Cube** — gerichtete Ambient-Irradianz (6-Würfel-Farben) für Modelle/Charaktere (indirektes Licht), plus ≤2 lokale Lichter.
3. **Specular via Cubemaps** (`$envmap`, `env_cubemap`) — vorgerenderte Environment-Cubemaps für Metall/Glas/Wasser. **Kein Screen-Space-Reflection.** Weltflächen wählen die nächste Cubemap.
4. **Phong + Fresnel** (Ep1+) — Specular-Mask/Exponent-Texturen, **breite, niedrige Highlights** (kein Plastik), Fresnel betont Rim-Lighting.
5. **Half-Lambert** — weicherer Diffus-Terminator (N·L nicht hart bei 0 geclampt).
6. **HDR** (Lost Coast/Ep1) — HDR-Skybox/Lightmaps/Cubemaps (RGBE/16-bit), Tonemapping/Exposure.
7. **Self-Illumination** (`$selfillum`), **Detail-Texturen**, **Decals** (Einschusslöcher/Blut), **Wasser** (Reflexion+Refraktion), dynamische Stencil-Schatten.
8. **Palette:** kühl, leicht entsättigt, industriell/osteuropäisch (City 17), Grau/Blau/Braun, grungy.

### HL2 → Godot auf iGPU (ohne verbotene Effekte)
iGPU-Gesetz: kein Echtzeit-GI/SSR/SDFGI/SSAO/GPU-Partikel/neue echte Lichter. HL2 selbst nutzte **baked** Lightmaps + Cubemaps (kein Echtzeit-GI/SSR) — der Look ist also iGPU-kompatibel reproduzierbar:
| HL2-Technik | Unsere iGPU-sichere Annäherung |
|---|---|
| Radiosity Normal Mapping | **512²-Normal-Maps** + vertieftes normal_scale + Ambient-Licht (baked Lightmaps passen nicht zur prozeduralen Chunk-Streaming-Welt) |
| Baked GI / Crevice-Schatten | **AO-Map** (Holz) + `ao_light_affect` ≈ weiche Kontaktschatten |
| `$envmap` Cubemap-Specular | **Sky-Reflections** (Godot: Metallic/low-roughness spiegelt die ProceduralSky-Radiance) — bereits aktiv |
| Phong/Fresnel, breite Highlights | **Roughness-Maps** (nasser Asphalt, matter Beton, glänzendes Metall) + Metallic-Map |
| Half-Lambert / weiches Ambient | Ambient-Light-Source COLOR + Tagesplan-Keyframes (weich) |
| HDR-Tonemapping | **TONE_MAPPER_FILMIC** + Color-Adjustment (entsättigt 1.06, Kontrast 1.08) |
| Distanz-Haze | **Fog** (density 0.0042, aerial_perspective 0.6) |
| Decals (Blut) | Gore-MultiMesh-Decals (varied) + **Blutpfützen** |
| Charakter-Modelle (~3–5k Tris) | **Hero-Skin** (skulptural, ~2k Tris) + Scitizia-Crowd (P34) |

## C — Hauptcharakter-Skin (Recherche + Entscheidung)
**Kandidaten (CC0):**
- **Polygonal Mind „100 Avatars" R1+R2** (167 rigged, Mixamo-kompatibel, glTF, realist. Proportionen, Gradient-Atlas 1024→128, <1 MB) — ideal für Voll-Modell, aber Retargeting auf das prozedurale Rig nötig.
- **Scitizia People** (CC0, 55 rigged, 19-Bone, 10 Clips, 256×512-Textur) — bereits für Crowd (P34); retro, rigged.
- **Grab3D „Man"** (CC0, rigged, 160k Tris, 10 MB) — realistisch, aber zu schwer für iGPU-Spieler.
- **Gobkit Vol.1** (CC0, 8 rigged, 7 Clips, Atlas) — low-poly Alternative.
- **Mixamo** — kommerziell nutzbar, aber **Roh-Redistribution verboten** → nicht ins Repo.

**Architektur-Constraint:** Der Spieler teilt das prozedurale **HumanoidRig** (10 Bones) mit NPCs/Ragdolls. Gore (Wunden-Shader/`sever`/Caps), Outfit (Material-Swap) und Aim-IK hängen an `bones`/`parts`/`material_override`. Ein GLB-Skeleton-Retarget würde diese geteilten Systeme brechen (hohes Risiko).

**Entscheidung (robust):** **Skulpturaler Hero-Skin** nur für den Spieler — gerundete Capsule-Limbs, Ei-Kopf mit Gesicht (Augen/Nase/Haar), Hände/Stiefel statt Boxen. Struktur (10 Bones/Parts/geteiltes Humanoid-Material) bleibt **identisch** → Gore/Outfit/IK/Ragdoll funktionieren unverändert. Das Humanoid-Material bekommt ein feines **Stoff-/Haut-Normal-Relief** (HL2-Tiefe). GLB-Vollmodelle (100 Avatars) sind als zukünftige Option dokumentiert.

## D — Umsetzung
- **Hero-Skin:** `humanoid_rig.gd` (`hero`-Flag, `_get_hero_mesh`, `_append_prim_color`), `body_mesh.gd` (`_rig.hero = true`). Material-Relief in `mat_lib.gd` (Humanoid-Normal-Map, lineare Filter).
- **Waffen-Koexistenz:** `weapon_resource.gd` (`is_customized`), `workbench.gd` (setzt Flag bei Craft/Tune), `weapon_system.gd` (`_weapon_visual`: Standard→Skin, Custom→Assembler mit sichtbaren Modulen).
- **Gore+:** `gore.gd` (`spawn_decal` mit Rotation/Jitter, neue `spawn_blood_pool`), `npc_dummy.gd` (Blutpfütze bei `die()`). GPU-Partikel-Design bleibt (phase2 erwartet `GPUParticles3D`).
- **HL2-Grafik:** `mat_lib.gd` (512²-PBR, `_apply_pbr` mit **AO**, Holz-Upgrade, vertiefte Normals), `day_night.gd` (entsättigter Industrie-Ton), `world.gd` (mehr Distanz-Fog).
- **Assets:** `assets/textures/pbr/` 512² + Holz-Set mit AO (20 PNGs, ~5,1 MB), CREDITS aktualisiert.

## E — Verifikation
- **System-Check explizit:** Gore (`phase2` PASS: Wunden/Decals/Ragdoll/Partikel/Explosion), Werkbank+Waffen (`phase3` PASS: Assembler/Module/Werkbank/Manipulator), **Destruction** (`phase12` PASS: Geo-Mod-`carve`, 48 Trümmer-Physik, 7+ Strukturen, Waffen-Ray→Zellen). Red-Faction-Geo-Mod funktioniert.
- **`phase35_test` — 11 Checks PASS:** Hero-Skin (aktiv/10 Bones/geteiltes Material), nicht blockig (>12 Tris/Teil), Waffen-Koexistenz (Standard=Skin/Custom=Assembler), Gore-Pfütze (+1 Decal), Decal-Ring konsistent, HL2-Texturen (512² + Holz-AO), Atmosphäre (Fog/entsättigt), **GitHub-Budget** (Repo 8,85 MiB < 1 GB, Datei 0,48 MB < 100 MB), Systeme intakt (21 Strukturen), iGPU-Gesetz.
- **Voll-Regression 34/34 PASS** (Smoke + phase2–35), Welt-Smoke EXIT 0, keine SCRIPT ERRORs.
- **perf_probe (PHASE 35) EXIT 0:** Surfaces **700** · Tris **223.000** · Shapes **366** · MultiMesh **120** · RAM **100,0 MB** · Nodes **2.259** · 280 Chunks · 21 Destruction-Strukturen.

## F — Ergebnis / Budget
- **Δ P34→P35:** Surfaces **±0** (700), Tris **+4.712** (218.288→223.000, Hero-Skin + Gore-Decals), Shapes **±0**, RAM **+13,1 MB** (86,9→100,0, 512²-Texturen + AO + Hero-Meshes), Nodes **±0**, Chunks **±0**.
- **Repo:** ~8,85 MiB Spielinhalt / ~315 Dateien — **weit unter GitHub < 1 GB** (hart < 2 GB), jede Datei < 100 MB (größte 0,48 MB). Budget in Tests verankert.
- **Akzeptanz:** GitHub-Limit ✅, freie Komponenten (ambientCG 512² + Holz-AO) ✅, Hauptcharakter-Skin ✅, Gore geprüft+verbessert ✅, modulare Waffen+Werkbank+Skins ✅, Destruction geprüft ✅, HL2-Grafikziel systematisch recherchiert+umgesetzt ✅.

## Quellen
- GitHub: https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github · https://docs.github.com/en/repositories/creating-and-managing-repositories/repository-limits · https://gitprotect.io/blog/github-storage-limits/
- HL2/Source: https://cdn.akamai.steamstatic.com/apps/valve/2004/GDC2004_Half-Life2_Shading.pdf · https://advances.realtimerendering.com/s2006/Mitchell-ShadingInValvesSourceEngine.pdf · https://developer.valvesoftware.com/wiki/Specular · http://www.4rknova.com/blog/2020/01/29/ambient-cubes
- Assets: ambientCG (CC0) https://ambientcg.com · Mirror https://github.com/itz019/tls-textures · Holz+AO https://github.com/zuujis-cc0/ambientcg-materials-wood-siding
- Charakter-Kandidaten: Polygonal Mind 100 Avatars (CC0, Sketchfab/Poly Pizza) · https://kkyqr.itch.io/scitizia-people · https://grab3d.com/free-rigged-3d-models/ · https://gobkit.itch.io/gobkit-free-character-pack-vol-1
