# Phase 70 — Klamotten: Slots, Look-Signatur, Kälteschutz (Research)

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · AP 3 des RPG-/Kriminalitäts-Entwurfs
(`docs/RPG_CRIME_ARCHITECTURE.md` §3.3, Nutzer-Entscheidung „MVP zuerst").

## 1. Ziel

Klamotten sind eine lesbare Entscheidung vor und nach der Tat: warm/ungewöhnlich/teuer schützt vor
Kälte und macht den Träger auffällig oder unbeweglich; der Look ist die Täterbeschreibung, der
Wechsel im Kleiderschrank ändert sie. Keine neuen Assets, kein Post-FX, iGPU-Budget gewahrt.

## 2. Vorhanden vs. neu

| Vorhanden (Phase 27) | Neu (Phase 70) |
|---|---|
| `OutfitLib`: 4 Farb-Looks, 1 Material für den ganzen Rig, `Game.set_outfit`, Kleiderschrank-Spot (zyklisch) | `WardrobeLib` (Katalog + Aggregate), `ClothingSystem` (Besitz, Look, Visualisierung, 1-Hz-Umgebung), `WardrobeMenu` (Kleiderschrank-Menü) |
| `phase27`-Save-Key `outfit` | bleibt als dünner Adapter: `outfit_id` = aktive Set-ID, Alt-Looks werden migriert; neuer Block `phase70` |
| — | `BodySystem.cold_factor`/`mobility` (Phase 68 vorbereitet) werden jetzt befüllt; `cold_stress` → Zittern/Unterkühlung |
| KiezFon mit 3 Tabs | 4. Tab „Kiez" (Look, Stücke, Werte, Kältestress) |

## 3. Datenmodell

```gdscript
# WardrobeLib (scripts/world/wardrobe_lib.gd)
const SLOTS: Array[String] = ["top", "bottom", "head", "outer", "acc"]
const STYLES: Array[String] = ["zivil", "business", "neo", "links", "klan", "kriminal"]
# Stück: {id, slot, name, price, warmth, mobility, armor, conspicuous, conceal, style, color,
#         sleeve?, coat?, mesh?, carry?}
const PIECES: Array[Dictionary] = [...]   # 24 Stücke
const SETS: Array[Dictionary] = [...]     # kiez, business, tarnung, neo_kiez, links_kiez, klan_kiez
```

| Wert | Regel |
|---|---|
| Wärme | Summe der Stücke; Bedarf Winter 9 / Herbst 6 / Frühling 5 / Sommer 2, nachts (20–7 Uhr) +2 |
| Kältestress | `clamp((Bedarf − Wärme) / 4, 0, 1)` |
| Beweglichkeit | Produkt, geklemmt 0,90–1,05 → `BodySystem.mobility` (Lauf-/Sprint-Tempo, Mantle-Zeit) |
| Nahkampfschutz | `1 − Π(1 − aᵢ)`, gedeckelt 15 %; nur Tritt/Nahkampf, nie Kugeln |
| Auffälligkeit | Summe, geklemmt 0–1; Set Kiez/Business −0,10 |
| Tarnung | `1 − Π(1 − cᵢ)`, gedeckelt 0,80; Set Tarnung +0,10 |
| Traglast | Summe `carry` (Rucksack +4, Cargohose +2, Bauchtasche +1) — für die Beute (Phase 72) |
| Stil | Anteil je Stil-Tag über getragene Stücke; Gleichstand → „zivil" |
| Preis | Business-Look −5 % (`price_factor`, ab Phase 71/76 in Läden) |
| Look-Signatur | Stück-IDs in Slot-Reihenfolge; `look_changed`-Signal bei jedem Wechsel |

**Sets** (Bonus nur, wenn alle Stücke getragen werden): `kiez` (Kapuzenpulli/Jeans/Mütze/Rucksack,
−0,10 auffällig), `business` (Hemd/Anzughose/Mantel, −0,10 auffällig, −5 % Preise), `tarnung`
(T-Shirt/Jeans/Kapuze/Regenjacke, +0,10 Tarnung), `neo_kiez`, `links_kiez`, `klan_kiez` (stil-affin).

**Kältestress im Körper (BodySystem):** Ausdauer-Regen ×(1 − 0,5·Stress), Ziel-Sway +0,12·Stress,
ab 0,75 zusätzlich −0,3 HP/s bis 60 HP (nie tödlich, blockiert die natürliche HP-Regen).

**Migration:** `kiez_blau` → Set `kiez`, `kreuzberg_rot` → `links_kiez`, `mitte_grau` → `business`,
`neon_gruen` → `kiez` — jeweils mit dem alten Farbton auf dem Oberteil; `""`/unbekannt → `kiez`.
Alt-Spielstände ohne `phase70`-Block werden nicht überschrieben (`load_data({})` = No-op).

## 4. Visualisierung (ohne Asset-Import)

Das Spieler-Modell (`cody`, CC0) ist **ein** Skinned-Mesh mit **einer** Surface — fünf Materialien
sind dort nicht möglich. Stattdessen:

- **GLB-Rig:** `scripts/player/clothing.gdshader` färbt nach der Bind-Pose (in `vertex()` ist
  `VERTEX` ungeskinnt): Kopf/Hals = Haut, Rumpf = Oberteil bzw. Jacke, unterhalb der Hüfte = Hose
  (Mantel reicht weiter), Arme entlang der Armachse = Ärmel bis `sleeve`, danach Haut.
  1 Surface wie vorher, keine Textur, kein Screen-/Depth-Read.
- **Prozedurales Rig (Fallback):** Teil-Materialien je `parts`-Eintrag (Rumpf/Arme, Unterarme,
  Kopf, Beine).
- **Aufsätze:** höchstens 3 kleine Box-Meshes (Kapuze, Mütze, Brille, Sturmhaube, Kapuze hoch,
  Rucksack, Kette, Bauchtasche) an den Knochen-Pivots; geteilte Meshes/Materialien (Cache),
  Schatten aus. Also **≤ 3 zusätzliche Surfaces**, nur am Spieler.

## 5. Integration

- Neu: `scripts/world/wardrobe_lib.gd`, `scripts/player/clothing_system.gd`,
  `scripts/player/clothing.gdshader`, `scripts/ui/wardrobe_menu.gd`.
- `player_controller.gd`: `ClothingSystem` als Kind, `get_clothing_system()`, Mantle-Zeit nach
  Beweglichkeit, Nahkampf-Dämpfung in `apply_damage` (`kick`/`melee`).
- `humanoid_rig.gd` / `glb_humanoid_rig.gd`: `apply_clothing`, `add_attachment`,
  `clear_attachments`, `get_attachment_count`; `clear_wounds` stellt Klamotten-Materialien wieder her.
- `body_system.gd` / `body_lib.gd`: `cold_stress`, `cold_sway`, Unterkühlung, HUD „Frieren"/„Unterkühlt".
- `safehouse_spot.gd`: Kleiderschrank öffnet das Menü. `kiez_phone.gd`: Tab „Kiez".
- `game.gd`: Save-Block `phase70` (`SAVE_VERSION` bleibt 1), `set_outfit` als Adapter.

## 6. Tests

`phase70_test` (24 Checks): Katalog-Vollständigkeit, Wärme/Bedarf/Kältestress, alle Modifikatoren
inkl. Deckel, Stil-Vektor/Gleichstand, Sets/Boni, Alt-Look-Migration, Startzustand, Kauf/Wechsel
(kein Doppelkauf, kein Kauf ohne Geld), unvollständige Sets, Visualisierung (Shader-Parameter bzw.
Teil-Materialien), Aufsätze (3/0/max. 3), BodySystem-Verdrahtung, Kältestress (Winternacht −0,3 HP/s,
mittags 0,5, Sommer 0, Daunenjacke schützt), Untergrenze 60 HP, Nahkampfschutz vs. Kugel,
Kleiderschrank-Menü (öffnen, Set-Button, Häkchen, Kauf, schließen), KiezFon-Tab, Save-Roundtrip,
Alt-Spielstand, Gesamt-Save.

**Angepasste Verträge (im selben Commit):**
- `phase27_test`: Kleiderschrank öffnet jetzt ein Menü; `Game.outfit_id` ist die Set-ID
  (`kiez_blau` → `kiez`, `kreuzberg_rot` → `links_kiez`, `mitte_grau` → `business`, `""` → `kiez`);
  geprüft wird der Farbton auf dem Oberteil statt „ein Material für alle Meshes".
- `phase68_test`: Klamotten-Tick wird angehalten (Kälte/Tempo kämen sonst aus der Welt).

## 7. Grenzen / Offen

- Auffälligkeit/Tarnung/Traglast/Preis-Faktor werden von den Folge-Phasen konsumiert
  (71 Fraktionen, 72 Beute, 73 Fahndung); hier sind sie berechnet und getestet.
- Physische Klamottenläden waren optional (AP 9) — umgesetzt in Phase 77 (`docs/PHASE77_KLAMOTTEN_RESEARCH.md`).
- Balance-Werte sind Startwerte; Feel = Spieltest (Nutzer).

## 8. Quellen

- `docs/RPG_CRIME_ARCHITECTURE.md` §3.3, §4.3, §6 (Entwurf und Leitplanken).
- Bestehende Systeme: `scripts/world/outfit_lib.gd` (Phase 27), `scripts/player/body_system.gd`
  (Phase 68), `scripts/npc/{humanoid_rig,glb_humanoid_rig}.gd`, `scripts/world/{safehouse_spot,poi_service}.gd`,
  `scripts/ui/kiez_phone.gd`, `assets/models/characters/cody.glb` (CC0, Bind-Pose-Maße aus der Datei).
