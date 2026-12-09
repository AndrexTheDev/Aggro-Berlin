# Headless-Blender-Animationsskripte

Hier liegen deterministische Geometrie-/Rig-/Clip-Builder für Animationen. Ausführung ausschließlich mit Blender im Hintergrund, zum Beispiel:

```sh
blender --background --python tools/blender/scripts/animations/<builder>.py -- <argumente>
```

Keine GUI-Renderings, Cycles, High-Poly-/Subsurf-Schleifen, Cloth-/Softbody-Bakes oder komplexen Blender-Shader. Clips bleiben sparsam gekeyt und teilen das vorhandene Humanoid-Rig, wo kompatibel. Vor jedem Export: GLB-Actions/NLA, Track-/Boneziele, Clipnamen, Loop/Events, Metermaßstab, angewandte Skalierung und benannte Pivots protokollieren. Zwischenstände nicht hier ablegen; temporäre Dateien kommen unter `.cache/` oder in CI-Artefakte.

Derzeit gibt es hier noch **keinen Animations-Builder**. Die bestehende `tools/npc_anim_build.py` generiert prozedurale Posen-/Clipdaten als GDScript und bleibt davon getrennt. Roadmap und Prioritäten: `docs/ANIMATION_ASSET_PIPELINE_ROADMAP.md`.
