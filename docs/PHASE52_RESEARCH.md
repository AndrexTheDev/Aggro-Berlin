# Phase 52 — Echte 3D-Modelle überall (CC0) (2026-12-08)

User-Direktive: **„Alle Waffen, NPCs, Spielfiguren und Fahrzeuge müssen aus
echten freien 3D-Modellen bestehen — nicht prozedural. Passende CC0-Modelle
recherchieren, fest im GitHub-Repo speichern, inkl. Texturen und echter
Animationen, systematisch."**

## Ergebnis in zwei Stufen

**Stufe 1 (Commit `418a22a`, gepusht):** 78 CC0-GLBs ins Repo — Kenney
(Car/Train/Watercraft/Blaster-Kits, CC0-1.0, Texturen eingebettet statt
externer `colormap.png`) und Scitizia „Pessoas" (22 benannte Charaktere,
Skinned-Mesh, 19-Bone-Rig, eingebettete Textur, 10 echte Skelett-Animationen:
`acenar`/`andar`/`apontar`/`comemorar`/`correr`/`empurrar`/`parado`/`pular`/
`sentar`/`torcer`, CC0-1.0). Dazu `props/hat_cap.glb` + `props/hat_hard.glb`
(Kenney Prototype Kit) als Polizei-/NOOSE-Markierungen am head-Bone.
Buildings (Kenney/Quaternius, provenienzgeprüft) bleiben unverändert.

**Stufe 2 (dieser Commit):** Code-Integration — jeder sichtbare
Waffen-/NPC-/Spieler-/Fahrzeug-Typ rendert jetzt das echte Modell.

## Warum „Textur-treue" die zentrale Korrektur war

Die Phase-33-Pipeline bakte Materialfarben als **Vertex-Colors** in das
gemergte ArrayMesh (`vertex_color_use_as_albedo`, 1 Draw Call). Alle
Phase-52-Kenney-GLBs (außer den fünf flachfarbigen Quaternius-Autos und
Pistole/SMG/Shotgun/Rifle) nutzen aber eine **eingebettete
Colormap-Textur** (`baseColorTexture`, 1 Bild pro Datei, keine COLOR_0-
Attributs). Die alte Pipeline hätte alles texturierte **einfarbig weiß**
gerendert.

Fix (`skin_lib.gd`): `_load_merged` merged jetzt **eine Oberfläche pro
GLB-Primitive** (UVs, Index, Normalen, Original-Materialien bleiben
erhalten); `_bake_transform` skaliert/versetzt (Normalen via inverser
Skalierung) ohne Oberflächen-Zusammenlegung. Materialien der GLBs werden
übernommen (bei `"vehicle"`/`"weapon"`-Finish: metallic/roughness überschrieben,
Textur bleibt). Vertex-Color-Baking ist komplett entfallen.

## Was konkret echt ist

| Klasse | Real-Modell | Normalisierung |
|---|---|---|
| Fahrzeug-Chassis (alle `vehicle_id`-Rollen, Feuerwehr, Rettung, Tow, Müll, Taxi, Race, Polizei, Zivilverkehr) | `get_vehicle_skin(role)` — Kenney Car Kit (23 Rollen) | nicht-uniform auf Zielbox (z. B. Sedan 1.7×1.15×3.5 m), Bug +Z |
| Räder | `get_wheel_skin` — Kenney wheel-default/dark/racing/truck | Ø 0.7 m, Radachse X, Zentrum-Ursprung |
| Boote | `boat_speed_a/c`, `boat_fishing_small` (Kenney Watercraft) | Länge 5.2–5.6 m, Tiefgang −0.25 m |
| Straßenbahn | 3× `tram.glb` (Kenney Train) | je 5.7 m → 17.1 m Gelenk |
| Waffen (Standardwaffe) | `build_weapon_skin` — pistol/smg/shotgun/rifle GLBs | Länge 0.34/0.46/0.62/0.72 m, −Z = Lauf |
| Waffen (Werkbank-Bastelsystem) | `build_receiver_skin` (GLB-Receiver) + `build_attachment_skin` (scope/silencer/clip GLBs) | zentriert, −Z = Lauf |
| Spieler (3rd Person) | CODY (Scitizia, Skinned + 10 Clips) | 1.8 m, `PLAYER_MODEL_ID` |
| NPCs (Zivil) | 14 Scitizia-Zivilisten, zufällig | wie oben |
| Polizei / NOOSE | `piloto_*` (8 Uniformmodelle) + Kappe/Helm-Prop (Kenney) | wie oben |
| Fern-Crowd | unverändert (MultiMesh, 8 gestrippte `crowd_*.glb`) | 1.8 m |
| Lokomotion | echte Clips: `parado`/`andar`/`correr` (Blend 0.25 s, Speed-Scale); Hit/Land = Wurzel-Impuls (`ProcAnim`-Federn) | — |
| Wunden | Blut-Discs am nächsten BoneAttachment (geteiltes SphereMesh, ≤ 12) | — |
| Abtrennen | Bone-Pose-Scale ≈ 0 (keine Scale-Tracks in Clips → persistiert) + Stumpf-Caps | — |
| Tod | gewurzelte Pose-Animation (GLB) statt Box-Ragdoll; prozeduraler Fallback unverändert | — |

**Bewusst prozedural geblieben:** Gebäude, Straßen, Props-Kram, Stromabnehmer
(Symbol), Unterlauf-Kettensäge & Lauf-Module ohne Real-Modell (reine Stat-
Module ohne Mesh), Wund-Shader (GLB-Pfad nutzt Discs), Lichtmasten/Neon.

## Tests (CI, `headless-tests.yml`)

- **`phase53_test` (NEU, Slice f):** GLBHumanoidRig (10 Bones, Clips, Wunde,
  Sever, Reset), SkinLib (Fahrzeuge/Räder/Receiver/Attachment/Prop/Charakter-
  Instanziierung inkl. Skelett+Clips), NpcDummy-GLB-Pfad (Schaden→Tod, keine
  Ragdoll-Umleitung), SandboxVehicle (`_skinned`, Lack via
  Surface-Override-Materialien), Assembler (GLB-Receiver + `set_explode`).
- **`phase33_test`:** Budget 17→72 GLBs (≤ 32 MB gesamt, ≤ 1 MB/file),
  Fahrzeug-Check auf Oberflächen-/Material-Treue (keine Vertex-Colors mehr),
  Budget-`loaded_model_count ≥ 8`, Lack via `get_surface_override_material`.
- **`phase35_test`:** Player = GLB (`is_glb()`, 10 Bones, ≥ 400 Tris) statt
  Hero-Prozedural. **`phase27_test`:** Outfit über GLB-Mesh-Material-Overrides.
- **`phase2_test`:** IK-/Ragdoll-Checks erzwingen jetzt prozedurales Rig
  (`NpcDummy.force_procedural`); GLB-Tod = Pose-Animation (dokumentiert).
- **iGPU-Gesetz unverändert** (kein GI/SSAO/SSR, MSAA 2x, 720p).

## Offene Punkte

- **Hubschrauber, Flugzeug, Panzer, Motorrad:** kein CC0-GLB in den
  geprüften Quellen (Kenney/Scitizia/KayKit CC0); Quaternius wegen QAL
  v1.0 gemieden. Vorerst prozedural (vgl. CREDITS.md „Nicht gefunden").
- **Rifle-GLB war ~3.1 m lang** — normalisiert auf 0.72 m (unauffällig).
- **Crowd-MultiMesh ≠ Skelett-Animation** (Limit von MultiMesh) — dafür
  bleiben 8 gestrippte `crowd_*.glb`; NPCs in Nahauflösung animieren echt.
- Aim-IK (`aim_head`/`aim_arm`) ist beim GLB-Rig ein No-op — der
  Animationsclip bestimmt die Pose (Trefferreaktion via Feder-Impuls).
- Charakter-Gesichter: Scitizia-Texturen sind Low-Poly-Stil; weicht vom
  fotorealistischen Anspruch ab, ist aber CC0-sauber.
