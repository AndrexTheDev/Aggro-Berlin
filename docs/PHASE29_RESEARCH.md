# Phase 29 — Recherche: Gewahrsam & Profil

**Scope (priorisiert — die wichtigsten Dinge zuerst):**
1. **Criminal-Profile** (GTA-6-Rezept): 5 Stufen, persistent, steuert
   Polizei-Tödlichkeit + ob Verhaftung/Ergeben überhaupt möglich ist.
2. **Waffen-Beschlagnahmung + Asservatenkammer**: Busted → equippte Waffe
   weg (nicht nur Munition), aus der Asservatenkammer der Wache holbar.
3. **Ergeben (Surrender)**: GTA-6-Interaktion — Waffe holstern + stillstehen
   bei 1–2★ → sofortige Verhaftung ohne Eskalation; ab Psycho unmöglich.
**Zurückgestellt (Kosmetik, spätere Phase):** Metallic/Flip-Lack,
Reifendruck, Garage-Umbau, mehr Deko-Stufen.
**Gesetz:** 100 % eigenes GDScript, keine Fremdassets, gl_compatibility /
iGPU-Budget (60 FPS, keine GI/SSR/Compute, keine GPU-Partikel/Lichter).

## A. GTA-Vorbilder (Rezept, kein Code)

### Criminal Profile (GTA VI)
- **5 Stufen:** Professional → Hardened → Violent → Psycho → **Irredeemable**
  (permanent) [1][2][3][4][5]. Misst **WIE** man Verbrechen begeht, nicht ob.
- **Separat vom Wanted-Level**, überlebt Flucht/Busted/Tod [2][3].
- **Professional/Hardened:** Ergeben möglich, Polizei versucht erst
  nicht-tödlich (Taser) [1][3]. **Violent:** Polizei wird schneller tödlich,
  Ergeben noch möglich [3][4]. **Psycho:** kein Ergeben, Polizei schießt
  viel früher [1][3]. **Irredeemable:** permanent, kein Ergeben, Polizei
  schießt sofort bei Verbrechen [1][2][3].
- **Aufstieg:** Cop-/Zivilisten-Töten → Violent/Psycho; wiederholte extreme
  Gewalt auf Psycho → Irredeemable (2 Warnungen, dann permanent) [3][4].
- **Abstieg:** aufhören zu töten, nicht-tödlich ausschalten, saubere Jobs →
  driftet zurück Richtung Professional [1][4].
- Berlin: ProfileLib — Punkte aus Cop-/Zivilisten-Kills + Cop-Treffern,
  langsamer Drift zurück bei sauberer Zeit (wanted 0). Stufe steuert
  Polizei-Schuss-Schwelle + Verhaftungs-/Ergeben-Option. Irredeemable ab
  220 Punkten permanent. Persistiert (NICHT durch Busted resettet).

### Waffen-Beschlagnahmung / Asservatenkammer
- GTA V Story: **Ammo, Armor + die Waffe in der Hand** konfisziert, Bail,
  Respawn vor der Wache [6][7]. GTA VI: equippte Waffen → Police Evidence,
  registrierte Waffen aus Trunk/Ammu-Nation-Locker holbar [8][9][10].
- Berlin: Busted → equippte Waffe serialisiert in die **Asservatenkammer**
  der nächsten Wache, Spieler entwaffnet (Fäuste). Am Kammer-Schalter (E)
  **€150** Lösegebühr → Waffe zurück. Persistiert. (Kein Trunk/Locker-API
  vorhanden → nur die aktive Waffe, wie GTA-V-„gun in hand".)

### Ergeben (Surrender)
- GTA VI: bei **1–2★**, Waffe **holstern** (Fäuste), **stillstehen**, Officer
  nah → „Surrender"-Prompt → sofortige Verhaftung, Wanted steigt nicht [4][11].
  **Nicht ab 3★+**, nicht wenn ein Officer verletzt wurde, nicht ab Psycho [11].
- Berlin: Taste **Y** (frei) halten on foot + Fäuste + Stillstand + Officer
  ≤4 m + 1–2★ + Profil ≤ Violent + kein Cop-Treffer → sofort Busted (ohne
  Countdown, ohne Eskalation). Die normalen Busted-Folgen gelten.

## B. Bestands-API (Inventur)

| System | Fund | Nutzung P29 |
|---|---|---|
| `Game` | wanted_level/heat, add_crime, clear_wanted, police_hurt, serialize_weapon/deserialize_weapon, weapon_locker, _physics_process (Decay) | + profile_points/irredeemable, profile_tier, add_profile, report_kill, Save-Key phase29 |
| `NpcDummy.die` | `Game.add_crime(25)` bei Tod; NpcAI erbt, hat is_police | + report_kill(is_police) für Profil |
| `NpcAI.apply_damage` | police_hurt-Signal bei Cop-Treffer | + add_profile(COP_HURT); hold_only via Profil-Stufe |
| `NpcAI._tick_angriff` | hold_only = wanted ≤1 (1★ hält an) | + ProfileLib.lethal_star(tier) statt fixer 1★ |
| `ArrestService` | _evaluate (Fuß/Auto), _busted (Kaution/Impound/Respawn), police_hurt-Reset | + can_arrest-Gate (Profil), Ergeben (Y), Waffen-Konfiskation |
| `WeaponSystem` | weapon, equip(w), unequip() (Fäuste), get_weapon | Konfiskation: serialize + unequip; Retrieval: deserialize + equip |
| `BerlinPOI` Polizei | 3 Wachen (90,480 / −180,200 / 840,−60), door_pos | Asservatenkammer-Spot an der nächste Wache |
| `ImpoundSpot`/`SafehouseSpot` | Layer 32, on_interact, get_interact_hint | EvidenceSpot-Muster |
| `Game.store_weapon` | serialisiert ins weapon_locker (max 8) | Konfiskierte Waffe separat speichern |
| Input | Y frei (66=B Hydraulik, 71=G Gang, 76=L Fahrwerk) | neue Action `surrender` (Y, physical 89) |
| HUD-Slots | … arrest 600, impound 630 | **profile 660** |

## C. Architektur-Entscheidungen

1. **Profil = ProfileLib + Game-Felder (global, wie Wanted).** profile_points
   (float) + profile_irredeemable (bool). tier_for_points → 0–4. Kills
   (report_kill) + Cop-Treffer erhöhen; sauberer Decay (wanted 0, 10 s
   karenz) senkt langsam. Irredeemable ab 220 permanent. **Nicht** durch
   clear_wanted/Busted resettet. Effekte: lethal_star (Polizei schießt ab
   dieser Stern-Stufe), can_arrest/can_surrender (≤ Violent). Signal
   profile_changed. HUD 660 zeigt Stufe. Persistiert im phase29-Key.
2. **Konfiskation = ConfiscationLib + ConfiscationService + EvidenceSpot.**
   ArrestService._busted → ConfiscationService.confiscate(player): aktive
   Waffe serialisiert speichern, unequip. EvidenceSpot (Layer 32) an der
   nächsten Wache: E → €150 → deserialize + equip. 1 Waffe gleichzeitig.
   Persistiert (Snapshot). Kein Waffen-Locker-Umbau nötig.
3. **Ergeben = ArrestService + Input `surrender` (Y).** On foot + Fäuste +
   Stillstand + Officer ≤4 m + 1–2★ + Profil ≤ Violent + kein Cop-Treffer
   → sofort _busted (ohne Countdown). Cop-Treffer blockiert (wie GTA).
   Ab Psycho kein Ergeben (Profil-Gate). Y ist frei (keine Kollision).
4. **Polizei-Aggressivität via Profil:** NpcAI hold_only nutzt
   ProfileLib.lethal_star(tier): Professional/Hardened → schießt ab 2★
   (hält bei 1★), Violent/Psycho/Irredeemable → schießt ab 1★. Psycho+
   verhaftet nicht (can_arrest false) → schießt tödlich.
5. **iGPU:** Profil = reine Mathematik + 1 HUD-Label (0 neue Bodies).
   Konfiskation = 1 Node + 1 Spot (nur bei konfiszierter Waffe). Ergeben =
   Logik im bestehenden ArrestService-Tick. Keine neuen Lichter/Partikel.

## D. Verträge (Lib-Konstanten)

- `ProfileLib`: TIERS [Professional, Hardened, Violent, Psycho, Irredeemable],
  THRESHOLDS [0,40,90,150,220], COP_KILL 15, CIV_KILL 10, COP_HURT 2,
  CLEAN_DECAY 1.0/s, CLEAN_GRACE 10 s, IRREDEEMABLE_AT 220.
  `tier_for_points(points, irredeemable)`, `tier_name(tier)`,
  `can_surrender(tier)` (≤2), `can_arrest(tier)` (≤2), `lethal_star(tier)`
  (2 für ≤1, sonst 1).
- `ConfiscationLib`: FEE 150, `release_cost()`.
- `Game`: profile_points, profile_irredeemable, profile_tier(), add_profile,
  report_kill(is_police), signal profile_changed, Key `phase29`.
- `ArrestService`: Ergeben (surrender-Action), can_arrest-Gate, Konfiskation
  in _busted, surrender-Getter.
- `ConfiscationService`: confiscate(player)/pay_retrieve, has_weapon,
  get_save_data/load_save_data, Gruppe confiscation_service, HUD 660? (nein,
  Profil-HUD 660; Konfiskation nutzt Hint + Spot).
- `NpcAI`: hold_only via ProfileLib.lethal_star; apply_damage → add_profile.
- `NpcDummy.die`: report_kill(is_police).

## E. Test-Plan

`tests/phase29_test.gd` (~20 Checks, frame-getakt): Profil-Mathe (Stufen,
Schwellen, can_surrender/can_arrest/lethal_star, Irredeemable permanent),
Cop-/Zivilisten-Kill erhöht Profil, sauberer Decay senkt, Irredeemable-Lock;
Polizei-Aggressivität (lethal_star ändert hold-Schwelle); Konfiskation
(Busted → Waffe weg + gespeichert, Retrieval €150 → Waffe zurück, Roundtrip);
Ergeben (Fäuste + still + Officer nah + 1★ → sofort Busted; blockiert bei
3★ / Waffe gezogen / Psycho); Welt-Integration (Gruppen, HUD 660,
surrender-Action, phase29-Key). Dazu Voll-Regression P1–P29 + Welt-Smoke +
Perf-Delta (sauberer Save).

## F. Umsetzung und Verifikation

**Umgesetzt (100 % eigenes GDScript, keine Fremdassets):**
- `scripts/world/profile_lib.gd` — 5 Stufen, THRESHOLDS [0,40,90,150,220],
  COP_KILL 15 / CIV_KILL 10 / COP_HURT 2, CLEAN_DECAY 1/s nach 10 s Karenz,
  can_surrender/can_arrest (≤ Violent), lethal_star (Prof/Hard 2★, sonst 1★),
  Irredeemable ab 220 permanent.
- `Game`: `profile_points`/`profile_irredeemable`, `add_profile`,
  `report_kill(is_police)`, `profile_tier()`, Signal `profile_changed`,
  Clean-Decay im `_physics_process` (nur bei Wanted 0 + Karenz vorbei),
  Save-Key `phase29` (Profil + Konfiskation). **Kein Reset durch Busted.**
- `NpcDummy.die` → `report_kill` (is_police lebt in NpcAI — null-sicher via
  `get()`); `NpcAI.apply_damage` (Cop-Treffer) → +2 Profil; `NpcAI`
  hold_only nutzt `lethal_star(profile_tier())` statt fixer 1★-Grenze.
- `scripts/world/confiscation_lib.gd` + `confiscation_service.gd` +
  `evidence_spot.gd` — Busted konfisziert die Waffe in der Hand (serialize,
  Ammo 0, unequip); EvidenceSpot (Layer 32) an der nächsten Wache:
  E → €150 → deserialize + equip. 1 Waffe gleichzeitig, persistiert.
- `ArrestService`: `can_arrest`-Gate (ab Psycho keine Verhaftung),
  `_busted` → ConfiscationService, **Ergeben** via `try_surrender()`
  (Input `surrender` = Y): Fäuste + Stillstand + Officer ≤4 m + 1–2★ +
  Profil ≤ Violent + kein Cop-Treffer → sofort Busted ohne Countdown.
  `ArrestLib.can_surrender` + SURRENDER_RANGE 4.0.
- `scripts/world/profile_system.gd` — HUD Slot 660, ab Hardened sichtbar,
  Update nur per Signal. `world.gd` spawnt beide Services; `project.godot`
  Action `surrender` (Y, physical 89).

**Verifikation:** `tests/phase29_test.tscn` **PASS, 24 Checks, EXIT 0**
(nach 2 Fixes: Test-Decay-Drift deterministisch unterdrückt via
`_last_crime_time`; `bool(get("is_police"))` crashte bei nackten
NpcDummys → null-sicher). **Voll-Regression 29/29 PASS** (smoke + P2–P29,
je EXIT 0, 0 SCRIPT ERROR, 0 FAIL). Welt-Smoke EXIT 0.
Perf (sauberer Save): **587 Surfaces · 34.924 Tris · 354 Shapes ·
81,7 MB · 2.017 Nodes · 280 Chunks** — Delta P28→P29: ±0 Geometrie,
±0 Shapes, +4 Nodes (2 Services + CanvasLayer + Label), +0,2 MB.
EvidenceSpot existiert nur bei konfiszierter Waffe (idle 0 Bodies).

## Quellen

- [1] GTA Boss — GTA 6 Criminal Profile Levels: All 5 Explained: https://www.gtaboss.gg/gta-6/guides/gta-6-criminal-profile
- [2] ConquestCapped — GTA 6 Irredeemable to 6 Stars: Criminal Profile & Wanted Level: https://conquestcapped.com/guides/gta-6/criminal-profile/
- [3] GTA Wiki — Criminal Profile (5 states, persistent, police response, surrender): https://gta.fandom.com/wiki/Criminal_Profile
- [4] Tech4Gamers — GTA 6 Criminal Profiles Explained: All 5 Tiers: https://gta.tech4gamers.com/gta-6/guides/criminal-profiles-explained/
- [5] GTA Field Guide — GTA 6 Criminal Profile: All 5 Ratings and How to Fix It: https://gtafieldguide.com/guides/criminal-profile/
- [6] GTA Zone — Can You Go to Jail in GTA 6? What Getting Busted Costs (GTA V: ammo/armor/gun in hand + bail): https://gta-zone.com/news/can-you-go-to-jail-in-gta-6/
- [7] WikiGTA — Busted (weapons confiscated, respawn police station, bribe): https://en.wikigta.org/wiki/Busted
- [8] GameRant — What Happens When You're Arrested in GTA 6 (equipped weapons confiscated, owned recoverable): https://gamerant.com/gta-6-arrested-busted-what-happens/
- [9] GTA6Dusk — GTA 6 jail time (weapons picked up lost, owned to trunk/locker, impound): https://gta6dusk.com/gta-6-jail-time/
- [10] RosenberryRooms — GTA 6 Wasted and Busted (5 penalties, ownership rule): https://www.rosenberryrooms.com/gta-6-wasted-and-busted/
- [11] Leonida Wire — GTA VI Arrest & Surrender Guide (holster, still, 1–2★, not 3★+/officer hurt): https://leonidawire.app/articles/gta-6-arrest-surrender-busted-hospital-mechanics-guide
- GitHub-Lizenzcheck: keine passenden Referenz-Repos für Criminal-Profile/
  Konfiskation gefunden (Suche leer); 100 % eigenes GDScript, keine Fremdassets.
