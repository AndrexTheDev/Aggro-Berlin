# Loot-Icons — Provenienz & Lizenz

Alle Icons in diesem Ordner stammen von **game-icons.net** und stehen unter
**Creative Commons Attribution 3.0 (CC BY 3.0)** — Ausnahme: `schnaps.webp`
ist eine eigene Zeichnung (CC0, siehe Tabelle). Die Herkunft ist:
https://creativecommons.org/licenses/by/3.0/ .
Namensnennung ist Pflicht; die Zuordnung pro Icon steht in der Tabelle unten.
Veränderungen (Freistellen, Einfärben, Rasterung) sind laut Lizenz erlaubt.

## Quelle
- **Sammlung:** game-icons.net — über 4 000 Icons von ~150 Autor:innen, einheitlicher Stil.
- **Repo (Rohdaten):** https://github.com/game-icons/icons (Branch `master`)
- **Lizenz:** CC BY 3.0 — belegt durch den Abschnitt „License“ der `README.md` des Repos
  (`CC-BY`) und die Lizenzangabe auf game-icons.net.
- **Bezug:** ausschließlich die 39 benötigten SVG-Dateien über die GitHub-API
  (`api.github.com/repos/game-icons/icons/contents/<autor>/<name>.svg`, base64) —
  nicht das Gesamt-Repo.

## Verarbeitung (in allen Dateien identisch)
1. Schwarzen Hintergrund-Pfad `<path d="M0 0h512v512H0z"/>` entfernt.
2. Glyphe bleibt weiß (`#fff`) auf transparentem Grund → im Spiel frei einfärbbar
   (Kategorie-Farbe im Inventar-Raster).
3. Rasterung auf 96 × 96 px mit `@resvg/resvg-js` (Node, im Build-Skript `/tmp`).
4. Verlustfreies WebP (ImageMagick `-define webp:lossless=true`).

## Icons (39 Dateien, je 96 × 96 px)

| Datei | Icon | Autor:in | URL |
|---|---|---|---|
| `ammo_pack.webp` | ammo-box | sbed | https://game-icons.net/1x1/sbed/ammo-box.html |
| `armor_vest.webp` | kevlar-vest | skoll | https://game-icons.net/1x1/skoll/kevlar-vest.html |
| `bandage.webp` | bandage-roll | lorc | https://game-icons.net/1x1/lorc/bandage-roll.html |
| `barrel_scrap.webp` | straight-pipe | delapouite | https://game-icons.net/1x1/delapouite/straight-pipe.html |
| `bp_kiez.webp` | backpack | delapouite | https://game-icons.net/1x1/delapouite/backpack.html |
| `bp_sport.webp` | light-backpack | delapouite | https://game-icons.net/1x1/delapouite/light-backpack.html |
| `bp_trek.webp` | knapsack | lorc | https://game-icons.net/1x1/lorc/knapsack.html |
| `canned_food.webp` | canned-fish | delapouite | https://game-icons.net/1x1/delapouite/canned-fish.html |
| `car_parts.webp` | car-wheel | delapouite | https://game-icons.net/1x1/delapouite/car-wheel.html |
| `cash.webp` | two-coins | delapouite | https://game-icons.net/1x1/delapouite/two-coins.html |
| `cell.webp` | battery-100 | priorblue | https://game-icons.net/1x1/priorblue/battery-100.html |
| `chain.webp` | crossed-chains | lorc | https://game-icons.net/1x1/lorc/crossed-chains.html |
| `chocolate.webp` | chocolate-bar | rihlsul | https://game-icons.net/1x1/rihlsul/chocolate-bar.html |
| `cigarettes.webp` | cigarette | delapouite | https://game-icons.net/1x1/delapouite/cigarette.html |
| `copper.webp` | wire-coil | delapouite | https://game-icons.net/1x1/delapouite/wire-coil.html |
| `electronics.webp` | microchip | lorc | https://game-icons.net/1x1/lorc/microchip.html |
| `fuel_tank.webp` | fuel-tank | delapouite | https://game-icons.net/1x1/delapouite/fuel-tank.html |
| `gear.webp` | cog | lorc | https://game-icons.net/1x1/lorc/cog.html |
| `jewelry.webp` | gems | lorc | https://game-icons.net/1x1/lorc/gems.html |
| `lens.webp` | microscope-lens | lorc | https://game-icons.net/1x1/lorc/microscope-lens.html |
| `meds.webp` | medicine-pills | delapouite | https://game-icons.net/1x1/delapouite/medicine-pills.html |
| `painkiller.webp` | pill | lorc | https://game-icons.net/1x1/lorc/pill.html |
| `scrap_metal.webp` | metal-bar | lorc | https://game-icons.net/1x1/lorc/metal-bar.html |
| `spring.webp` | spring | delapouite | https://game-icons.net/1x1/delapouite/spring.html |
| `ui_bag.webp` | duffel-bag | delapouite | https://game-icons.net/1x1/delapouite/duffel-bag.html |
| `ui_cash.webp` | cash | lorc | https://game-icons.net/1x1/lorc/cash.html |
| `ui_corpse.webp` | skull-crossed-bones | lorc | https://game-icons.net/1x1/lorc/skull-crossed-bones.html |
| `ui_drop.webp` | box-unpacking | delapouite | https://game-icons.net/1x1/delapouite/box-unpacking.html |
| `ui_parts.webp` | gears | lorc | https://game-icons.net/1x1/lorc/gears.html |
| `ui_rotate.webp` | clockwise-rotation | delapouite | https://game-icons.net/1x1/delapouite/clockwise-rotation.html |
| `ui_search.webp` | magnifying-glass | lorc | https://game-icons.net/1x1/lorc/magnifying-glass.html |
| `ui_take.webp` | hand-grip | delapouite | https://game-icons.net/1x1/delapouite/hand-grip.html |
| `ui_trash.webp` | trash-can | delapouite | https://game-icons.net/1x1/delapouite/trash-can.html |
| `ui_unknown.webp` | help | sbed | https://game-icons.net/1x1/sbed/help.html |
| `ui_use.webp` | hand-ok | delapouite | https://game-icons.net/1x1/delapouite/hand-ok.html |
| `weapon_ak.webp` | rifle | sbed | https://game-icons.net/1x1/sbed/rifle.html |
| `weapon_mp.webp` | machine-gun | skoll | https://game-icons.net/1x1/skoll/machine-gun.html |
| `weapon_pistol.webp` | pistol-gun | john-colburn | https://game-icons.net/1x1/john-colburn/pistol-gun.html |
| `weapon_pump.webp` | shotgun | sbed | https://game-icons.net/1x1/sbed/shotgun.html |

| `schnaps.webp` | eigene Zeichnung (Pillow, Phase 80) | — | CC0 |

## Hinweis zur Lizenzwahl
Das Projekt bevorzugt CC0/MIT/OFL (siehe `assets/ASSETS.md`). Für Item-Icons gibt es
kein vergleichbar vollständiges CC0-Set (Kenney „Game Icons“ enthält keine
Beute-spezifischen Motive; das vorhandene CC0-Set `zuujis-cc0/…` ist ein
Farm-Spiel-Set). game-icons.net ist die einzige Quelle mit einheitlichem Stil UND
Abdeckung aller 28 Item-Typen; CC BY 3.0 ist laut Projekt-Regel mit
Namensnennung zulässig. Eintrag in `THIRD_PARTY_NOTICES.md` ergänzt.
