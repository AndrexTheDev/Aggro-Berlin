# Phase 75 — Nahkampf & Gewalt-Balance

Stand: 2026-12-07 · Entwurf: `docs/RPG_CRIME_ARCHITECTURE.md` §3.6 · Test: `tests/phase75_test.gd` (Slice `g`)

| Phase | Inhalt | CI |
|---|---|---|
| 68–73 | Körper, Rausch, Klamotten, Fraktionen, Hehlerei, Loot | grün |
| 74 | Verstecke + Fahndung | `docs/PHASE74_HIDEOUT_RESEARCH.md` |
| 75 | Nahkampf & Gewalt-Balance | diese Phase |
| 76 | Integration & Politur | offen |

## 1. Ziel

Nahkampf ist wuchtig, leise und alltagstauglich — die Eskalationsstufe **vor** der Schusswaffe:
Fäuste, Flasche, Rohr, Schlagstock, Baseballschläger. Schusswaffen bleiben lauter, gefährlicher
und ziehen schneller Polizei an: ein Schuss mit Zeugen wird gemeldet (2★-Floor für 90 s).

Leitplanken: keine externe Abhängigkeit, `SAVE_VERSION` bleibt 1, bestehende Tests bleiben grün,
iGPU-Budget unverändert (Hieb = eine Sphere-Query im Hieb-Frame, Nahkampf-Visual = 1 Box).

## 2. Dateien

| Datei | Rolle |
|---|---|
| `scripts/weapons/melee_lib.gd` (neu) | Reine Daten/Mathe: 5 Mittel, Bogen, Schaden, Haltbarkeit, Texte, Verkaufsorte |
| `scripts/player/weapon_system.gd`, `scripts/player/melee_system.gd`, `scripts/player/player_controller.gd` | Punch und Tritt starten ihre Clips/Kosten; Third-Person löst Sphere-Queries am `hit`-Event aus, FP nutzt direkten Fallback; Bogen, Schaden/Impuls, Rückstoß, Lärm, Heat, Haltbarkeit |
| `scripts/core/game.gd` | `melee_owned`/`melee_equipped`, `melee_add`/`melee_use`/`melee_uses`, `report_gunshot`, `gun_alert_s` + 2★-Floor, Save-Block `phase75` |
| `scripts/ui/weapon_wheel.gd` | Nahkampfmittel als Sektoren hinter den Schusswaffen (Indizes bleiben stabil) |
| `scripts/world/poi_service.gd` | Flasche im Späti, Schlagstock/Schläger bei Ammu-Nation, Rohr am Schrottplatz |
| `scripts/world/heat_service.gd`, `scripts/core/game.gd` | `add_crime(..., skip)` — das Opfer ist kein Zeuge seiner eigenen Prügelei |
| `tests/phase75_test.gd/.tscn` (neu) | 9 Checks, Slice `g` |

## 3. Daten (`MeleeLib`)

| id | Name | Schaden | Reichweite | Bogen (½) | Cooldown | Ausdauer | Rückstoß | Haltbarkeit | Lärm | Heat | Preis |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `fists` | Fäuste | 14 | 1,6 m | 0,60 rad | 0,45 s | 6 | 3 m/s | ∞ | 8 m | 4 | — |
| `flasche` | Flasche | 22 | 1,7 m | 0,55 rad | 0,60 s | 7 | 2 m/s | 3 Treffer | 14 m | 6 | € 2 |
| `rohr` | Rohr | 30 | 2,0 m | 0,70 rad | 0,75 s | 9 | 5 m/s | 40 | 16 m | 8 | kostenlos |
| `stock` | Schlagstock | 26 | 2,0 m | 0,65 rad | 0,55 s | 8 | 4 m/s | 80 | 12 m | 6 | € 180 |
| `schlaeger` | Baseballschläger | 34 | 2,2 m | 0,75 rad | 0,85 s | 10 | 7 m/s | 60 | 18 m | 8 | € 220 |

- **Schaden** = Basis × `BodySystem.melee_factor()` (Armverletzung, Erschöpfung ×0,7, Rausch).
- **Haltbarkeit:** Flasche zerbricht nach 3 Treffern, Rohr/Stock/Schläger verschleißen; danach
  fällt die Auswahl automatisch auf die Fäuste zurück.
- **Lärm:** ab 12 m Radius reagieren NPCs in der Nähe (`Game.emit_danger`, nicht „loud").
- **Heat:** je Treffer auf eine Person 4–8, mit Zeugen-Faktor aus Phase 74 (ohne Zeugen ×0,25);
  das Opfer selbst zählt nicht als Zeuge.
- **Verkaufsorte:** Späti (Flasche), Ammu-Nation (Schlagstock, Schläger), Schrotthandel und
  Lagerhalle (Rohr, kostenlos).

## 4. Ablauf eines Hiebs

`WeaponSystem._physics_process`: ohne Schusswaffe und mit LMB → `_melee_swing()`. Ausdauer,
Whoosh und Start-Rückstoß passieren sofort. Third-Person startet den Punch-Clip; dessen
autorisiertes `hit`-Event löst die Sphere-Query (Radius 0,6 × Reichweite) vor dem Spieler aus.
FP und fehlende Clips lösen direkt auf; bei ausbleibendem Event gibt es nach 0,65 s einen
Fallback. Die Query nutzt Props/NPCs/Fahrzeuge und höchstens 8 Treffer. Jeder Treffer wird
gegen den Bogen geprüft (`MeleeLib.in_arc`): NPCs nehmen Schaden (`apply_damage(..., "melee")`),
werden zurückgestoßen und melden Kiez-Ruf/Heat; Props bekommen einen Impuls. Danach folgen
Lärm, Haltbarkeit und ggf. Rückfall auf Fäuste. Der Tritt (`F`) bleibt unverändert.

Das Waffenrad zeigt Fäuste (Slot 0), dann die Schusswaffen aus `Game.weapon_locker`, dahinter die
besessenen Nahkampfmittel. Fahren (Fahrzeug) deaktiviert das Waffensystem ohnehin.

## 5. Schusswaffen-Meldung

| Regel | Wert |
|---|---|
| Erster Schuss einer Episode mit Zeugen | +12 Heat |
| Jeder weitere Schuss | +2 Heat (zusammen höchstens +20 je Episode) |
| Dauer der Meldung | 90 s (`gun_alert_s`, jeder Schuss erneuert sie) |
| Heat-Floor | 40 (2★), solange die Meldung läuft und Heat > 0 ist |
| Ende | `clear_wanted()` (Bestechung, Verhaftung) beendet die Meldung sofort |

„Episode" = die laufende Meldung. Zeugen sind Cops oder Zivilisten in 60 m (HeatService).

## 6. Tests & Verträge

`tests/phase75_test.gd` (12 Checks, lädt `world.tscn`): MeleeLib-Regeln, Game-Besitz
(Haltbarkeit, Auswahl, Roundtrip), Punch- und Kick-Trefferfenster am Clip-Event, Bogen,
Ausdauer, Cooldown, Opfer kein Zeuge, Flasche zerbricht nach dem 3. Treffer,
Schusswaffen-Meldung (ohne Zeugen still, +12/+2 bis +20, 2★-Floor, Ende, `clear_wanted`),
Waffenrad, Läden und Save-Block. `phase88_test` sichert Punch-/Kick-Eventzeiten bei 0,20/0,28 s.

**Bestehende Verträge:** `phase10_test` (Slot 0 = Fäuste, `unequip()` legt die Waffe ab) und
`phase29_test` (Ergeben mit Fäusten) bleiben gültig — `unequip()` wählt jetzt die Fäuste.
`phase23_test`/`phase24_test` bleiben unverändert, weil `gun_alert_s` ohne Schuss 0 ist.
`add_crime(amount)` ohne Ort ist unverändert; nur der Hieb und Explosionen liefern Ort und Art.

## 7. Grenzen / offen

- **Godot-4.7.2-Headless-CI grün:** vollständiger Run [48145865748](https://github.com/AndrexTheDev/Aggro-Berlin/actions/runs/48145865748); Slice `a` (Smoke-Test), Slice `g` (inkl. Phase 69/74/75), Slice `s` (Phase 88), Script-Load-Check und übrige Matrix bestanden.
- **Nahkampf-Visual** ist eine Box je Mittel (kein eigenes Modell). Third-Person-Faust- und
  stumpfe Waffenhiebe spielen abwechselnd `punch_r`/`punch_l`; Tritte wechseln `kick_r/l`.
  Die Sphere-Queries werden am jeweiligen `hit`-Clip-Event aufgelöst. First-Person und
  nicht verfügbare Clips nutzen den direkten Fallback; ausbleibende Punch-/Kick-Events
  werden nach 0,65/0,75 s abgefangen. First-Person behält Viewmodel und Rückstoß.
- **NPC-Gegenwehr** im Nahkampf (Blocken, Zurückschlagen) gibt es nicht — NPCs reagieren wie
  bisher (Panik/Flucht/Angriff je nach Typ).
- **Waffenschein/Bürokratie** für Schlagstock/Schläger: bewusst keine (Architektur §3.6).
- **Balance** (Schaden, Heat, Preise) ist ein erster Wurf.
