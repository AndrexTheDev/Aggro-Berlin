# Berliner Simlinerisch-Stimmen, Funk & Sprechblasen (VoiceManager)

**Status: implementiert (Phase 42/Audio), CI-verifizierend.**
Ein GTA-artiges Berlin-Sprachsystem ohne eine einzige Aufnahme: alle Stimmen,
Funkansagen und Staumeldungen werden **mathematisch synthetisiert**
(22050 Hz mono, 16-bit) — keine Audio-Assets oder Lizenzabhängigkeiten, deterministisch.
Sprechblasen zeigen Simlinerisch plus eine klar als sinngemäß markierte deutsche
Einordnung; authored Anlass-Texte erscheinen separat und verändern nicht das Audio.

## Ordner- & Szenenstruktur

```
scripts/voice/
├── berlin_dialogue_bank.gd     # 7 Archetypen × 7 Kontexte × 6 Stimmungen,
│                               # Simlish + deutsche Bedeutungs-Einordnung, Anker-Silben,
│                               # Dauer-Schätzung (estimate_duration), Determinismus via hash()
├── sim_voice_engine.gd         # Synthese-Engine (RefCounted): Stimme aus voice_seed/Archetyp,
│                               # Obertöne 1–6 + Formant-Tilt, Vibrato/Flutter, Atem-Grain,
│                               # fallende Berliner Endung, PCM → AudioStreamWAV
├── speech_bubble_controller.gd # Gepoolte Sprechblasen (max 6): 3D→Screen-Projektion, Rand-Clamp,
│                               # Überlappungs-Separation, Distanz-/Kamera-Ausblendung
├── radio_comms_system.gd       # Eigene Busse + Prioritäts-Queue (Police 3 > BVG 2 > Radio 1),
│                               # Roger-Beep/Gong/Statik, Texteditionen (Leitstelle/SEV/KiezFunk)
└── voice_manager.gd            # Autoload-Schnittstelle (say_npc / broadcast_radio / announce_transit)

scenes/ui/
└── speech_bubble_3d.tscn       # Blasen-Widget (PanelContainer, %Tag + %Text)

tests/
├── test_berlin_voice_and_bubbles.gd   # Headless-Test (A–H)
└── test_berlin_voice_and_bubbles.tscn
```

## Audio-Bus-Layout (automatisch erstellt, idempotent)

Erstellt beim Start via `AudioServer.add_bus()` — kein `default_bus_layout.tres` nötig.

| Bus             | Pegel  | Effektkette (in Kette, in dieser Reihenfolge)                                          | Zweck |
|-----------------|--------|----------------------------------------------------------------------------------------|-------|
| `PoliceDispatch`| −7 dB  | BandPass 1,5 kHz (18 dB/Okt) → LOFI-Distortion (drive 0,32, HF-Behalt 3,4 kHz) → Kompressor (−26 dB, 6:1) | Knackiger Leitstellen-Funk mit Quittungston |
| `TransitPA`     | −9 dB  | BandPass 950 Hz (12 dB/Okt) → Reverb (room 0,82, wet 0,34, predelay 40 ms) → Kompressor (−22 dB, 3:1) | Halliger Bahnsteig-/Bahnhofscharakter |
| `CarRadio`      | −5 dB  | EQ6 (32 Hz −9 dB, 100 Hz −4 dB, 320 Hz +1 dB, 1 kHz +5 dB, 3,2 kHz +2 dB, 10 kHz −7 dB) → Kompressor (−18 dB, 4,5:1) | Warmer, mitten-betonter Lokalradio-Klang |

Alle drei Busse senden auf `Master`. 3D-NPC-Stimmen laufen positional auf `Master`
(mit natürlicher Dämpfung), Funk/Radio sind "Sendeanlagen" (2D).

## Archetypen → Stimmregister (Seed-basiert)

| Archetyp          | Charakter                | Grundton | Tempo | Besonderheit |
|-------------------|--------------------------|----------|-------|--------------|
| `kiez_passant`    | trocken, leicht gestresst | ~118 Hz  | 5,6 Silben/s | Allerwelts-Berliner |
| `spaeti_besitzer` | freundlich-hektisch      | ~132 Hz  | 6,4   | warmes Register |
| `clubgaenger`     | übernächtigt, langgezogen| ~96 Hz   | 4,4   | lange Pausen (0,32) |
| `rentner_fenster` | empört, Fenster-Philosoph| ~170 Hz  | 5,2   | hohe Betonung (0,9) |
| `polizei_berlin`  | autoritär, funkerprobt   | ~104 Hz  | 6,9   | funkerprobt knapp |
| `ordnungsamt`     | pedantisch, nasal        | ~152 Hz  | 6,1   | Pausendichte 0,35 |
| `kurier_radler`   | atemlos, schnell         | ~140 Hz  | 7,4   | minimale Pausen (0,07) |

Stimmungen (`neutral`, `genervt`, `panisch`, `empört`, `entspannt`, `ansage`)
modulieren Tonhöhe (×0,88–1,22), Tempo (×0,74–1,30) und Dynamik;
`panisch` stellt `"EY! "` voran, `genervt` ein `"Ey, "`.

## Kontext-Kategorien (7)

`traffic` (Verkehr/Beinahe-Unfall) · `theft` (Fahrzeug-Diebstahl/Aussteigen) ·
`spaeti` (Späti/Einkauf) · `weather` (Wetter/Nachtleben) ·
`police` (Polizei-Sichtung) · `bump` (Rempler) · `idle` (Kiez-Kommentare)

## Ein-Zeilen-Nutzung (Gameplay)

```gdscript
# NPC spricht (Berliner Klartext + Simlinerisch-Tag in der Blase):
VoiceManager.say_npc(npc_node, "spaeti_besitzer", "spaeti", "entspannt", npc.voice_seed)

# Fahrzeug/Spurt: Ausweichen → "Ey, kiek uff de Straße, wa!"
VoiceManager.say_npc(npc_node, "kiez_passant", "bump", "genervt")

# Polizeifunk (Roger-Beep, Leitstellen-Deutsch):
VoiceManager.broadcast_radio("police", "traffic", "Koppel: Alex gesperrt")

# Radio selbst:
VoiceManager.broadcast_radio("car_radio", "traffic")                 # Stau-News auto
VoiceManager.broadcast_radio("car_radio", "weather", "")              # Wetter
VoiceManager.broadcast_radio("car_radio", "kiez", "")                 # Kiez-News

# BVG/S-Bahn-Durchsage mit Gong-Vorlauf:
VoiceManager.announce_transit("Kotti", "M10")
VoiceManager.announce_transit(station_node, "S7", "Wegen einer Störung …")
```

## Sprechblase (Standard-Layout)

Oben: kleines Tag mit Stimmungs-Farbe (`panisch` → rot, `genervt` → orange,
`entspannt` → grün, `ansage` → hellblau; der Rahmen erbt die Akzentfarbe).
Darunter stehen die prozedurale Simlish-Zeile und eine zweite Zeile
**„SINNGEMÄSS“**. Für generische Barks nennt sie transparent Anlass und Tonfall
(z. B. „Die Person reagiert auf einen Zusammenstoß. Klingt genervt.“); wenn ein
Aufrufer einen authored Anlass-Text übergibt, wird dieser als deutsche Bedeutung
angezeigt. Das ist keine wörtliche Transkription der synthetischen Fantasiesilben.
Die Legacy-Label3D-Rückfallblase zeigt dieselbe Doppelzeile.

## Status der Verständlichkeits-Überarbeitung

Umgebungssprechblasen zeigen Simlinerisch plus eine als sinngemäß markierte
deutsche Einordnung; Story-Cutscenes haben authored deutsche Haupt-Untertitel und
eine kleinere Simlinerisch-Stilzeile. Das Radio-/Funk-HUD zeigt Simlinerisch und
eine zweite deutsche Zeile: übergebener Klartext wird übernommen, andernfalls
erscheint eine ausdrücklich sinngemäße Kontextbeschreibung.

## Budget & Pooling (Anti-Audio-Brei)

| Limit | Wert |
|---|---|
| Gleichzeitige NPC-Stimmen | **6** (bei Überschreitung verliert die älteste Stimme) |
| Hör-Weite (Kamera) | **40 m** (außerhalb: keine Stimme) |
| Sprechblasen | **6** (Pool, kein `instantiate` im Verkehr) |
| Radio-Queue | **6** (niedrigstpriorisiertes Item fällt weg; Polizei nie) |
| Radio-Gammelsicherheit | Preemptions laufen als LIFO-Resume (Polizei → BVG → Auto) |

## Determinismus

`voice_seed` + Archetyp + Kontext + Stimmung → immer derselbe Text, dieselbe
Silbenfolge, dieselbe Stimme. `voice_seed = 0` → Auto-Seed aus Aufrufzähler
(deterministisch pro Run). Kein `Time.get_ticks_msec()` im Synthesepfad.

## Headless-Test

```
godot --headless --path . res://tests/test_berlin_voice_and_bubbles.tscn
```

Prüft (A–H): Autoloads, Bank-Matrix (7×7×6 = 294 gültige Äußerungen),
Engine-Determinismus (identische PCM-Bytes bei gleichem Seed), Blasen-Text,
stop_speaking/Freigabe, Funk-Priorität inkl. Unterbrechen/Resume, BVG mit
Stations-Knoten, 6-Stimmen-Budget, Radio-HUD-Zeile. CI: Slice **f**.

## Verdrahtung im Spiel

* `NpcAI._on_danger` (Panik) → `say_npc(..., "panisch")` — 40 m-Budget filtert
  das Y=400-Arena-Setup automatisch heraus (keine Seiteneffekte in Tests).
* Funkanzeige im HUD: VoiceManager-eigene CanvasLayer (Layer 11) mit Kanal-Tag,
  Simlish-Zeile und deutscher Bedeutungszeile; während der Durchsage plus 1,4 s,
  danach automatisch ausgeblendet.
