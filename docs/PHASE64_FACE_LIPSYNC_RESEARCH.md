# Phase 64 — Gesichter: echte Lip-Sync-Visme-Engine + Persönlichkeits-Traits

Stand: 2026-12-07 · Branch `arena/d40fa17d-aggro-berlin` · Vorgänger: PR #4 (Phase 53–63, merged in `6caab8e`)

Ziel (User 2026-12-07): systematisch durch die offenen Gesichtspunkte —
„Recherchiere Wege, Gesichter zu animieren“ + HL2-Reife. Vorgaben: frei
recherchiert, frei nutzbare/lizenzsaubere Komponenten, Blut nicht Teil dieser
Phase (separater Gore-Phasenblock), iGPU-Gesetz unverändert.

## 1) Befund (was wirklich los war)

| # | Befund | Schwere |
|---|---|---|
| 1 | **GLBHumanoidRig hatte gar keinen `_process`** — `update_face()` lief NIE für die GLB-Rigs (alle NPCs/Spieler-Body). Gesichts-Animationen aus Phase 53 waren tot Code zur Laufzeit. | Bug (kritisch) |
| 2 | NpcAI ALLTAG-Plapper nutzte sinusoidale `boca`-Oszillation ohne Silbenbezug — keine Mundformen, nur „Bewegung". | schwache Umsetzung |
| 3 | VoiceManager renderte Audio + Blase, aber kein Rig-Handshake — Timing Stimme↔Mund getrennt nicht existent. | fehlende Verdrahtung |
| 4 | Tod stoppte nicht garantiert laufende Lip-Sync (nur `set_face_talking(false)`). | Fehlerfall |
| 5 | Persoenlichkeits-Traits: keine (NpcDummy kannte nur `archetype` der KI, keine Auspraegungen). | fehlendes Design |
| 6 | Negative Coartikulations-Hüllkurve im ersten Entwurf (`sin` past π) — Mund schließt zu früh. | Fehler im Ansatz |

Crowd-GLBs (`crowd_*.glb`) und `human.glb` tragen keine Morph-Targets → Face
bleibt dort bewusst inert (face_ready=false, alle Face-Aufrufe noop).

## 2) Rechercheergebnis (Industrie + Godot, frei nutzbar)

**Verbreitete Verfahren (übertragbar):**

1. **Viseme-Systeme (Disney-/Rhubarb-Phonemsets, ARKit-52)** — Audio→Phoneme→
   Viseme-Mapping, gebacken oder live. Rhubarb Lip Sync (MIT-artig, frei
   nutzbar, CLI) liefert A–H/X-Cues; mapping auf eigene Blendshapes ist
   Standard ([godot-baked-lipsync, MIT, Rhubarb-basiert](https://github.com/fbcosentino/godot-baked-lipsync),
   [Godot Character Creation Suite (LipSync-Devlog)](https://thowsenmedia.itch.io/godot-character-creation-suite/devlog/1450877/progress-update-lipsync-system),
   [godot-oxidegen-lipsync (ARKit-Curves replay)](https://github.com/joeleaver/godot-oxidegen-lipsync)).
   **Nicht verwendet:** Rhubarb ist ein externer CLI-Zwang (headless-CI würde
   den Binary-Run brauchen); unsere Simlinerisch-Stimme IST die Phoneme-Quelle
   (Silben bekannt!) → Analyse-Schritt entfällt ersatzlos.
2. **NVIDIA Audio2Face / OVRLipSync** — echte Audio→Blendshape-Modelle;
   Audio2Face-3D-Curves sind lizenzfrei nutzbar, aber Gewichte/Runtime nicht
   auf iGPU/GL-Compat-Budget und ohne GPU-Lastpfad für Berlin nötig.
   **Verworfen (Budget/Plattform).**
3. **ARKit-52-Blendshapes** (Augenaufschlag, Nase, Smile etc.) — der Industriestandard
   für Facial Performance. Unsere CC0-GLBs (Scitizia) tragen **genau 4 Morphs**:
   `boca, sorriso, sobrancelha, franze` (verifiziert per GLB-Chunk-Parse;
   `extras.targetNames` liegt am **Mesh**, nicht am Primitiv). Volles ARKit
   bräuchte Neumodelle/Retopologie → eigene Phase, dokumentiert als Restschuld.
4. **Knochen-Mimik** — kein Jaw-/Brow-Bone im Rig (19 Knoten, 10 Body-Bones);
   nur `Cabeca` nutzbar — für Head-Snap im Tod bereits im Einsatz (P53).
5. **Coartikulation** (Vokale antizipieren) — Physixtrieb jeder Lip-Sync;
   unser Engine-Ansatz: aktuelle Silbe `sin(πt)` × Viseme + Folgesilbe mit
   smoothstep-Antizipation (0.55→1.0 Segment) × 0.30 Gewicht.
6. **Blendshape-Steuerung in Godot** — `MeshInstance3D.find_blend_shape_by_name` +
   `set_blend_shape_value()`, glTF-Standard `extras.targetNames`. Bereits in P53
   verwendet; hier erweitert um Viseme-Gewichtung.

**Entscheidung:** vollständig **prozedurale Visme-Engine** auf den
Scitizia-4-Morphs, getrieben von der Simlish-Silbenfolge (BerlinDialogueBank),
Timing = AudioStream-Dauer. Kein externes Tool, kein neues Asset, keine
Lizenzfragen, headless deterministisch testbar (Seeds). Freie Komponenten,
alles Lizenzsauberes: keine neuen.

## 3) Umsetzung (Dateien)

- `scripts/npc/glb_humanoid_rig.gd`
  - `VISEME_TABLE` — 9 Visme-Klassen (a/e/i/o/u/ei/au/eu + Konsonant `c`)
    → Gewichte über die 4 Morphs (bocca/sorriso/franze/sobrancelha).
  - `_viseme_class()` — Silbe→Visme (Diphthonge zuerst, sonst erster Vokal,
    sonst `c`).
  - `_lipsync_sample()` — Hüllkurve `sin(π·local)` + smoothstep-Coartikulation
    (0.30-Vorwirkung der Folgesilbe); Akzent-Braue bei jeder 3. Silbe.
  - `face_start_lipsync(syllables, duration, seed)` / `face_stop_lipsync()` /
    `lipsync_active()`; `update_face()` mengt Lipsync in die Blendshapes
    (Priorität: Preset < Pulse < Talk-Sinus < **Lipsync**).
  - **Bugfix:** neue `_process(delta)` — `update_face()` wird jetzt pro Frame
    getickt (vorher tot). Death-Pose bleibt an `update_locomotion` gebunden.
- `scripts/npc/humanoid_rig.gd` — API-Parität (No-op) für prozedurale Rigs.
- `scripts/npc/npc_dummy.gd`
  - `start_lipsync()`/`stop_lipsync()` Passthrough (VoiceManager-Handshake).
  - `archetype`-Export + `PERSONALITIES` (toughness/pride/nerve/death_bias),
    deterministisch; `death()` nutzt Trait als Fallback-Death-Bias.
  - `get_personality()` / `personality_death_bias()` für Tests.
  - Tod stoppt jetzt sicher Lipsync + setzt `dead`-Face (immer).
- `scripts/npc/npc_ai.gd`
  - ALLTAG-Stadtgespräch: Silben aus `BerlinDialogueBank.simlish_syllables()`
    + `face_start_lipsync()` (2,4 s), kein Sinus-Fallback mehr.
  - `AMBIENT_TALK` — 8 kurze Berliner Plapper-Sätze (nur Vokalform relevant).
  - Polizei/Gang-NpcAI-Setzt `archetype` (→ Lipsync-Persona/Tod-Bias).
- `scripts/voice/voice_manager.gd`
  - `say_npc()` → `speaker.start_lipsync(syllables, dur, seed)`
    (duck-typed `has_method`, NPCs ohne Rig bleiben stumm).
  - `_end_utterance()` → `stop_lipsync()`.
- `tests/phase64_test.gd` (+`.tscn`) — A–F Checks, Slice f der CI.
- `.github/workflows/headless-tests.yml` — `phase64_test` in Slice f.

## 4) Expressions mit 4 Morphs (kombinatorisch, deterministisch)

| Situation | boca | sorriso | sobrancelha | franze |
|---|---|---|---|---|
| e (i) Visme | 0.38 | 0.85 | 0.15 | 0 |
| a Visme | 0.95 | 0.05 | 0.10 | 0 |
| Konsonant (c) | 0.15 | 0 | 0.05 | 0.35 |
| Akzent (jede 3.) | — | — | +0.10·env | — |
| Tod | 0.75 | 0 | 0.35 | 0.40 |
| Panik | 0.70 | 0 | 1.00 | 0.35 |

Tallage: Visme dominiert während Äußerung; Presets (Panik/Schmerz) wirken via
`set_face_expression` parallel (Add mit Clamp 0..1). Keine Konflikte.

## 5) Tests / Abnahme

- `phase64_test`: (A) Visme-Klassifikation 15 Fälle + Tabellenbereich;
  (B) Lipsync läuft (boca öffnet, ≥ 0.10 Peak), endet selbsttätig nach Dauer;
  (C) Stop-Handshake; (D) Simlish deterministisch + Ambient-Texte verwertbar;
  (E) Personality-Traits + Tod-Bias (penner → nerve 8 / slump);
  (F) Dummy→Rig Lip-Sync-Handshake (GLB).
- Regressionsfläche: `phase54_test` (Face-Presets/Talk), `phase56_test`
  (Tod), `phase55_test` (Ragdoll) — Slice f, mit `phase64_test` zusammen.
- CI-Nachweis folgt im README nach grünem Lauf.

## 6) Grenzen (ehrlich)

1. **Kein Augenlid-/Blinzel-Morph** in den CC0-GLBs → keine Blinks (Industrielösung:
   ARKit-Export; Restschuld, eigene Phase/Asset-Suche).
2. **Crowd-GLBs ohne Morphs** — Gesicht still.
3. **Lipsync-Timing = Silben ÷ Dauer** (gleichmäßig), keine echte
   Phoneme-Dauer-Tabelle; für Simlinerisch (prozedurale Sprache) ausreichend,
   für echte Audio-Waves nicht.
4. **Volle ARKit-Mimik** (52 Shapes) nicht möglich ohne Retargeting/Neumodelle.
5. **Feel = Spieltest** (Mund-Blende vs. Sim-Stimme) — Nutzerabnahme, headless
   nur Invarianten.
6. **Coartikulation** bewusst einfach (45 % smoothstep-Antizipation), keine
   Rück-Koartikulation (auslautendes V in Vokalen) — nicht wahrnehmbar bei
   Simlish-Tempo 5,6 Silben/s.

## 7) Nächste Schritte

- PR-Merge dieser Phase nach `main` nach explizitem OK; danach Gore-Overhaul
  (separater Block): prozedurale Streak-Partikel (CPU-Ballistik, echter
  Längs-Streckung), stärkere Gibs/Sterbeanimationen, HL2-Grafik-Audit.
