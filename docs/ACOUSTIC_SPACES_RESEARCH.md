# Audio-Raumakustik — Recherche und Umsetzungsvorschlag

**Ziel:** Hall/Reflexionen in Hallen und Räumen, eine plausible Außenschall-Dämpfung beim
Betreten geschlossener Innenräume, stabile Übergänge an Türen sowie keine unerwünschten
Effekte auf UI, Funk oder Musik. Die Codebasis-/Godot-4.7-API-Recherche ist abgeschlossen;
ein erster, bewusst begrenzter Werkstatt-Slice ist implementiert. Die gemischte Hörqualität
muss noch in echten Spielszenen bewertet werden.

## Kurzbefund

Godot 4.7 hat bereits die Kernbausteine, die wir brauchen:

1. `Area3D` kann räumliche Audiosignale auf einen Bus umleiten und einen separaten
   Reverb-Bus mit regelbarem Anteil/Uniformity verwenden. Relevant sind
   `audio_bus_override`, `audio_bus_name`, `reverb_bus_enabled`, `reverb_bus_name`,
   `reverb_bus_amount` und `reverb_bus_uniformity`.
2. `AudioStreamPlayer3D.area_mask` entscheidet, welche Audio-Areas den Sound beeinflussen.
   **Der Default ist 0**: ohne explizites Area-Mask-Setup greift keine Room-Area. Der
   Player hat außerdem eigenen Distanz-Low-Pass (`attenuation_filter_cutoff_hz` und
   `attenuation_filter_db`), der aber Entfernung, nicht Wanddurchdringung, repräsentiert.
3. `AudioEffectReverb` ist ein Bus-Effekt für diffuse, abklingende Reflexionen; seine
   `room_size`, `damping`, `predelay_msec`, `dry` und `wet`-Werte eignen sich, kleine Räume
   von großen Hallen zu unterscheiden. `AudioEffectDelay` erzeugt dagegen klar hörbare,
   diskrete Wiederholungen — das ist ein Spezialeffekt und nicht der Standard-Hall einer
   Werkstatt.
4. `AudioEffectLowPassFilter` kann einen Bus dumpfer machen. Das ist ein geeigneter
   Baustein für gedämpfte Außengeräusche, sofern diese Quellen auf einem eigenen Bus liegen.

Offizielle Godot-4.7-Referenzen: [`Area3D`](https://github.com/godotengine/godot/blob/4.7/doc/classes/Area3D.xml),
[`AudioStreamPlayer3D`](https://github.com/godotengine/godot/blob/4.7/doc/classes/AudioStreamPlayer3D.xml),
[`AudioEffectReverb`](https://github.com/godotengine/godot/blob/4.7/doc/classes/AudioEffectReverb.xml),
[`AudioEffectLowPassFilter`](https://github.com/godotengine/godot/blob/4.7/doc/classes/AudioEffectLowPassFilter.xml),
[`AudioEffectDelay`](https://github.com/godotengine/godot/blob/4.7/doc/classes/AudioEffectDelay.xml).

## Audit des bestehenden Projekts

- `scripts/core/sound.gd`: Ereignis-3D-Sounds (Schüsse, Schritte, Kollisionen usw.) gehen
  derzeit über `Master`; der Event-Pool ist auf zehn Stimmen begrenzt. `attach_loop()` hängt
  Motor-/Sirenen-Player an Fahrzeuge, ebenfalls auf `Master`, mit einem separaten
  Acht-Loop-Budget. Es gibt keine Raumklassifikation und keinen aktiven-Listener-Mix.
- `scripts/voice/voice_manager.gd`: NPC-3D-Stimmen gehen ebenfalls direkt auf `Master`.
  Sprecher sind räumlich und bereits distanzbegrenzt, aber nicht nach Innen/Außen geroutet.
- `scripts/voice/radio_comms_system.gd`: `PoliceDispatch`, `TransitPA` und `CarRadio` sind
  schon getrennte Busse. `TransitPA` hat bereits Bandpass, Reverb und Kompressor. Das ist
  ein brauchbares Muster für Effektreihenfolge und idempotentes Bus-Anlegen.
- `scripts/audio/radio_music.gd`: Autoradio ist ein eigener Bus. UI-Sounds über
  `Sound.play_2d()` sind nicht räumlich und sollen bei Raumwechseln trocken/unverändert
  bleiben.
- Vor diesem Slice existierte kein akustischer Room-Manager. `world_streamer._spawn_interior()`
  baut bei Türnähe ein `Node3D` mit Boden, Props und Lampe, aber keine Raumwände/-decke.
  `SafehouseInterior` ergänzt nur Möbel in vorhandener Gebäudegeometrie. `POIBuilder` baut
  Innenraum-Dressing und Boden, keine allgemeingültige geschlossene Raumhülle. Das ist wichtig:
  ein Audio-Trigger allein macht ein offenes Dekor-Set nicht zu einem geschlossenen Raum.
- Das Sound-System hat keine dedizierte Stadt-Ambience-Schleife. Straßenverkehr klingt
  aktuell hauptsächlich über räumliche Fahrzeug-/Ereignisquellen. „Straße muffled“ muss
  diese Außenschallquellen beziehungsweise eine spätere Ambience gezielt routen, nicht den
  kompletten Master-Bus filtern.
- Die bisherigen Gebäudepfade haben kein gemeinsames Player-Enter/Exit-Protokoll:
  `WorldStreamer` verwaltet Türnähe und Despawn über Distanz-Polling (0,25 s),
  `POIManager` ebenfalls über Nähe-/Exit-Distanzen, und `PropertySystem` streamt
  Möbelinteriors per Distanz. Der Player ist auf Physik-Layer 2. Ein akustisches `Area3D`
  kann daher als kleiner lokaler Einstiegspunkt dienen, ohne diese Systeme umzubauen.

## Werkstatt-Slice: Umsetzung und Grenzen

- `Sound` legt idempotent `ExteriorSFX`, `InteriorSFX` und `InteriorReverb` an. Spatial
  Sound-/Vehicle-Loop-/NPC-Voice-Player bekommen den Akustik-Area-Mask-Bit. Räume routen
  Quellpositionen in `InteriorSFX` und senden ihren Reverb-Anteil separat auf
  `InteriorReverb` (wet-only); dessen Reverbwerte sind bewusst ein einzelnes Hallprofil.
- Der Außenbus erhält nur einen vorbereiteten Low-pass-Filter und einen −5-dB-Snapshot.
  Beim Betreten einer registrierten Raum-Area wird beides über 0,4 s weich eingeblendet,
  beim Verlassen bzw. letzten Raum-Exit weich zurückgesetzt. Überlappende Räume halten den
  Snapshot aktiv. `Master`, 2D-UI, Funk und Musik werden dabei nicht gefiltert.
- `AcousticSpace` ist eine Box-Area mit Player-Layer-Maske, Bus-Override, Reverb-Send und
  Area-Priorität. `SafehouseBuilder` registriert sie ausschließlich für die überdachte
  Werkstatthalle; der offene Hof erhält keinen Innenraum-Snapshot. Der Eingang bleibt das
  bestehende offene Garagentor, sodass der Crossfade über die Schwelle statt über einen
  neu erfundenen Trigger läuft.
- Die generischen 3D-Events gelten außerhalb markierter Räume als Exterior; Kategorien sind
  noch nicht auf jedem einzelnen Aufrufer explizit semantisch typisiert. Räume werden nur
  dort hinzugefügt, wo eine bauliche Innenraumhülle vorhanden ist. Streamed dressing-only
  POIs, Property-Möbelinteriors und Safehouse-Dekor erhalten in diesem Slice bewusst keine
  falsche „geschlossen“-Akustik.
- `tests/phase95_test.gd` prüft Busanlage/Idempotenz, Master-Effektfreiheit, wet-only Reverb,
  Area-Mask/Geometrie, Listener-Enter/Exit, 3D-Routing und unverändertes 2D-UI-Routing.
  Diese Headless-Checks belegen kein subjektives Raumgefühl und keine echte Tür-Occulsion.

## Technische Semantik: zwei verschiedene Richtungen

### Raumhall für Quellen im Raum

Eine `Area3D` mit Reverb-Send beeinflusst 3D-Quellen, deren **Quellposition** in der Area
liegt; `AudioStreamPlayer3D.area_mask` muss die Area-Layer-Bits enthalten. Damit erhalten
Schüsse, Schritte oder Stimmen, die in einer Halle entstehen, deren Hallraum. Das ist der
native, kostengünstige erste Schritt.

### Außenschall dämpfen, wenn der Hörer drinnen ist

Eine Raum-Area am Lautsprecherstandort reicht dafür nicht: der Straßenwagen steht außerhalb
und ist damit kein „Quell-im-Raum“-Fall. Der Listener-Zustand muss zusätzlich den Mix
steuern. Empfehlung für diesen Ein-Spieler-Prototyp: Nur Außenquellen auf `ExteriorSFX`
routen und bei aktivem Interior-Listenerzustand den Low-Pass/Bus-Pegel dieses Busses
sanft absenken. Innenquellen gehen auf `InteriorSFX`; der Reverb-Send geht separat auf
`InteriorReverb`. Keine Effekte auf `Master`, UI, Funk oder KiezFon.

Godots 3D-Spieler bietet außerdem einen Distanz-Low-Pass; dieser ist keine
Wand-/Tür-Occlusion-Simulation. Ein Raycast pro Sample/Stimme wäre unnötig teuer und
flattert an Türen. Für den ersten Ausbau sind Room-Areas, Quellkategorien und ein
Listener-Mix-Snapshot sinnvoller. Raycasts/Portale höchstens später für wenige wichtige
Einzelquellen (z. B. Sirene oder Dialog).

## Ziel-Busplan

```text
Master
├── ExteriorSFX       (Außenquellen; LPF + kleiner Pegelabsenkung als Interior-Snapshot)
├── InteriorSFX       (trockener Direktschall im Raum)
├── InteriorReverb    (Reverb-Effekt, Wet-only; Raum-Areas senden hierhin)
├── PoliceDispatch   (bestehend, Funkfilter)
├── TransitPA        (bestehend; Reverb nicht doppelt aufschalten)
├── CarRadio         (bestehend)
└── Radio            (bestehend)
```

Die exakte Busstruktur muss die Audio-Server-Routingregeln respektieren (ein Bus hat einen
Send-Pfad; Reverb-Area-Send ist der separate Raumanteil). Das darf nicht als globaler
Reverb-Insert auf `Master` gebaut werden. Busse idempotent per `AudioServer.get_bus_index()`
finden/anlegen, wie `RadioCommsSystem._ensure_bus()`.

**Startwerte für Hörtests, nicht als endgültige Mischung:**

| Raumprofil | `Area3D.reverb_bus_amount` | `room_size` | `damping` | `predelay` | Erwartung |
|---|---:|---:|---:|---:|---|
| Kleine Wohnung/Büro | 0.15–0.25 | 0.25–0.40 | 0.55–0.75 | 15–25 ms | nahe, kurzer Raum, Sprache verständlich |
| Werkstatt/Halle | 0.25–0.38 | 0.65–0.88 | 0.35–0.60 | 25–45 ms | deutlich längerer Tail, aber kein „Kirchenhall“ |
| Außenraum | 0.00–0.08 | — | — | — | trocken; keine künstliche Stadt-Echo-Decke |
| Außenmix durch Innenraum gehört | LPF zunächst 1.5–2.5 kHz, Bus −3 bis −8 dB | — | — | 250–500 ms Übergang | dumpfer und etwas leiser, noch räumlich ortbar |

Godot-Reverbwerte sind normierte DSP-Parameter und keine gemessene Nachhallzeit in
Sekunden. Die Tabelle sind Startbereiche fürs subjektive A/B-Hören; nicht als Akustikmessung
oder fertiges Mastering ausgeben. `AudioEffectDelay` nur sehr sparsam für ausgewählte
große/leere Hallen, nicht zusätzlich zum vollen Hall auf jedem Fußtritt.

## Umsetzung in kleinen, testbaren Schritten

1. **Quelltypen festlegen:** `exterior`, `interior`, `player_close`, `voice`, `radio`, `ui`.
   Bestehende `Sound.play_3d()`-Aufrufe nicht blind alle auf Exterior setzen: Spielerwaffe,
   Nahkampf und Indoor-Foley brauchen korrekte Kategorie. Fahrzeug-Außenloops und Verkehr
   sind gute erste Exterior-Quellen.
2. **Audio-Busse/-Effekte idempotent anlegen:** `ExteriorSFX`, `InteriorSFX`,
   `InteriorReverb`; Reverb-Send wet-only konfigurieren und gegen die bestehenden Funk-
   Effekte testen. UI/Master unangetastet lassen.
3. **Akustikprofil je Raum:** kleine `Resource`/Dictionary-Profile (Room, Hall, Open/None)
   mit Area-Maske, Priorität, Reverb-Send und optionalem Außenschall-Snapshot. Bereiche nur
   um tatsächlich geschlossene/geometrisch erkennbare Innenräume legen.
4. **Audio-Area ergänzen:** Area-Layer reservieren; `Area3D.audio_bus_override` und/oder
   `reverb_bus_enabled` konfigurieren. Alle relevanten `AudioStreamPlayer3D`-Erzeuger in
   `Sound`, `VehicleAudio`-Loops und `VoiceManager` bekommen die richtige `area_mask`.
   2D-Player bleiben unberührt.
5. **Listener-Snapshot:** Ein Listener-Raum-Stack mit Priorität und kurzer Hysterese für
   überlappende Tür-/Flurvolumen. Beim Eintritt nur `ExteriorSFX` per Tween/gedrosseltem
   Snapshot auf LPF/Pegel ändern; beim Austritt sauber zurückblenden. Nicht pro Frame
   `AudioServer`-Effekte neu erzeugen.
6. **Räume zuerst solide modellieren:** Die aktuelle Türnähe-Innenraumdeko ist kein
   geschlossener Baukörper. Für echte Muffled-Transitions braucht sie wenigstens ein
   konsistentes akustisches Volumen plus klaren Tür-/Schwellenbereich. Werkstatthalle ist
   der sinnvollste erste Raum, dann ein vollständiger Safehouse-Raum. Open-front POIs
   bekommen nur schwachen Raumanteil und keinen harten Außenfilter.
7. **Verifikation:** Headless-Tests für Busanlage, Area-Maske, Profile/Clamp, Enter/Exit,
   Priorität, Hysterese, UI-Unverändertheit, Clean-up nach Despawn/Streaming und
ausbleibendes Master-Reverb. Dazu drei echte Hörszenen (Straße, kleine Wohnung,
   Werkstatthalle) und Low-Spec-Check auf Audio-CPU/Knackser. Headless-Tests beweisen keine
   subjektive Hallqualität.

## Risiken und offene Entscheidungen

- Die Spielwelt hat momentan eine Hauptkamera/einen Listener. Ein globales `ExteriorSFX`
  Snapshot-Filter funktioniert damit. Bei mehreren lokalen Hörern/Viewport-Listenern wäre
  ein globaler Busfilter falsch, da die Hörumgebung pro Listener unterschiedlich sein kann.
- Der Slice nutzt einen Overlap-Stack und 400-ms-Crossfade; native `Area3D.priority`
  entscheidet bei überlappenden Quell-Areas. Es gibt noch keine zusätzliche räumliche
  Türhysterese oder Portal-Occulsion. Das ist für den breiten Garagentorzugang zunächst
  akzeptiert und muss beim kleinen Wohnungsslice neu bewertet werden.
- Reverb auf jedem NPC-/Foley-Event kann den Mix verwaschen. Send niedrig halten und Quellen
  nach Raum statt global routen; `MAX_PLAYERS`/`MAX_LOOPS` weiter respektieren.
- Keine Reverbänderung für 2D-KiezFon/Radio/UI. Radio hat eigene Ästhetik und soll nicht
  pauschal über Raum-Hall und Außen-LPF geschickt werden.
- Ein echter „Echo“-Sound ist nicht dasselbe wie Hall: kurze frühe Reflexionen passen in
  Hallen, aber wiederholte Delay-Taps bleiben ein gezielter Spezialeffekt.

**Nächste Schritte nach dem Werkstatt-Slice:** echte Hörszenen in Werkstatt und Straße
gegen den trockenen Baseline-Mix vergleichen, Außenfilter/Reverb nach Gehör justieren und
Audio-CPU/Knackser auf Low-Spec prüfen. Danach erst eine kleine Wohnung mit echter
Innenraumhülle und eine getrennte Hallen-/Echoprobe ergänzen. Für gestreamte Gebäude erst
Geometrie/Lifecycle-Signale inventarisieren und nur visuell geschlossene Räume zonieren.
`AudioEffectDelay` bleibt ein gezielter Echo-Spezialeffekt; das Werkstattprofil nutzt nur
Reverb und behauptet noch keine diskreten Echo-Wiederholungen.
