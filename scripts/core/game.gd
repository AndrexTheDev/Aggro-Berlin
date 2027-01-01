extends Node
## ============================================================
## Game — Autoload: Maus-Capture, Pause, Perf-HUD, Hinweis-Labels
## ------------------------------------------------------------
## PERFORMANCE:
##  * HUD wird nur 4x pro Sekunde aktualisiert (nicht pro Frame!)
##    -> keine String-Allokationen im 60-FPS-Hot-Path.
##  * Perf-HUD (F3) zeigt FPS, Draw Calls, VRAM, RAM live gegen
##    die Budgets (300-500 Draw Calls, 2.5-3.5 GB RAM).
##  * Pause stoppt die gesamte Szene (process_mode), der Baum
##    läuft nicht weiter -> 0 % CPU im Pause-Menü.
## ============================================================

signal hint_changed(text: String)

var mouse_sensitivity: float = 0.0022
var controller_sensitivity: float = 1.0
var invert_y: bool = false
var paused: bool = false
var perf_visible: bool = false
# Kamera-Shake-Trauma (0..1), klingt quadratisch ab. Explosionen/Tritte speisen es.
var shake_trauma: float = 0.0
# Phase 69 (Rausch): FX-Skalare — vom IntoxSystem (1 Hz) geschrieben, hier pro
# Frame gelesen. Kein Post-Prozess: FOV-Offset, Kamera-Sway, Vignette-Alpha,
# ein ColorRect (Tönung) und ein Faktor auf den Heat einer Straftat (Aggression).
var fx_fov: float = 0.0
var fx_sway: float = 0.0
var fx_vignette: float = 0.0
var fx_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
var crime_aggro: float = 0.0
## Amplituden des Rausch-Sways (Meter bzw. Radiant je Sway-Punkt).
const FX_SWAY_X := 0.06
const FX_SWAY_Y := 0.04
const FX_SWAY_ROLL := 0.10
# Phase 3: Werkbank-Modus (Spieler-Bewegung/Kamera dann aus) + Komponenten-Inventar.
var workbench_active: bool = false
# Phase 8: Auftragsmenü blockiert Spieler/Waffe/Fahrzeug (wie Werkbank).
var mission_menu_active: bool = false
# Phase 9: Schnellreise-Menü (Bahnhof/Metro/Flughafen) blockiert wie Werkbank.
var travel_menu_active: bool = false
# Phase 94: experimental co-op lobby overlay blocks local gameplay input.
var coop_lobby_active: bool = false
# Phase 10: Bahn-Fahrt (Spieler im Zug) + Waffenrad blockieren wie Menüs.
var transit_riding: bool = false
var weapon_wheel_active: bool = false
var utility_radial_active: bool = false
# Phase 11: Telefon/Karte/Tuning/Cutscene blockieren den Spieler wie Menüs.
var phone_active: bool = false
var map_active: bool = false
var tuning_active: bool = false
var cutscene_active: bool = false
# Phase 11: Fahrzeug-Upgrades persistiert pro Personal-Wagen (vehicle_id).
var vehicle_upgrades: Dictionary = {}
# Phase 11: Story-Fortschritt (contact_id -> abgeschlossene Kapitel).
var story_progress: Dictionary = {}
# Phase 10: Waffen-Locker (GTA5-Waffenrad-Inventar), serialisiert im Save.
var weapon_locker: Array[Dictionary] = []
## Phase 83: Kofferraum-Inhalte je Fahrzeug-ID {"grid": …, "rack": […]}.
var trunk_data: Dictionary = {}
# Phase 78: Grafik-Einstellungen (3 Presets + Einzelwerte + einheitlicher
# Farbfilter). Persistiert im Spielstand unter "settings" -> "graphics".
var gfx: Dictionary = GraphicsSettings.DEFAULTS.duplicate()
# Phase 10: Letztes vom Spieler angegriffenes Ziel (Gang fokussiert es).
var last_enemy: Node3D = null
var _last_enemy_ms: int = 0
var playtime: float = 0.0
var components: Dictionary = {}
# Phase 9: GTA5-orientierte Ökonomie — Geld verdienen (Aufträge) + ausgeben (POI-Shops).
var money: int = 500
signal money_changed(amount: int)
# Phase 5: Polizei-Wanted-Level (0..5) aus "Heat", klingt langsam ab.
var wanted_level: int = 0
var wanted_heat: float = 0.0
# Phase 74: Fahndung & Abtauchen — vom HeatService veröffentlichte Skalare
# (kein Node-Lookup in den Hot-Loops der NPCs).
var heat_seen: bool = false           # Polizei hat Sichtlinie
var heat_lkp: Vector3 = Vector3.ZERO  # letzte bekannte Position
var heat_lkp_valid: bool = false
var heat_lkp_node: Node3D = null
var heat_hidden: bool = false         # abgetaucht im eigenen Versteck
var heat_hide_factor: float = 1.0
var _heat_timer: float = 0.0
# Phase 75: Nahkampf (Besitz + Auswahl) und Schusswaffen-Meldung.
var melee_owned: Dictionary = {}       # id -> verbleibende Treffer (Fäuste implizit)
var melee_equipped: String = "fists"
var gun_alert_s: float = 0.0           # > 0: Schusswaffen gemeldet (Heat-Floor 2★)
## Phase 76: einmalige Hinweise (id -> true) + entdeckte Karten-Spots (POI-id -> true).
var tutorial_seen: Dictionary = {}
var discovered: Dictionary = {}
var _discover_timer: float = 0.0
const DISCOVER_RADIUS := 45.0
## Einmalige Hinweise (Phase 76). Wer den Auslöser trifft, ruft tutorial_hint(id).
const TUTORIAL := {
	"wanted": "Gesucht! Brich die Sichtlinie — im eigenen Versteck klingt die Fahndung schneller ab (Karte: grünes Haus).",
	"carry": "Traglast voll — verkaufe Beute beim Hehler oder lagere sie im Versteck.",
	"gun": "Schuss gemeldet — mindestens 2★, solange die Meldung läuft. Zeugen machen alles schlimmer.",
	"melee": "Nahkampf: Linksklick schlägt zu. Ohne Zeugen bleibt der Kiez-Ruf fast unberührt.",
	"hideout": "Versteck gekauft — dort lagerst du Beute, schläfst und lässt die Fahndung abklingen.",
	"fence": "Hehler: Beute gegen Bargeld. Der Schnitt hängt von deinem Kiez-Ruf ab.",
	"injury": "Verletzt — Verbandszeug und Schmerzmittel helfen, im Versteck heilt es schneller.",
	"intox": "Rausch — Ausdauer und Treffer leiden. Mischrausch und Kater beachten.",
	"phone": "KiezFon: Kontakte, Aufträge, Börse — im Tab „Kiez“ stehen Ruf, Look und Kiez-Konflikte.",
	"conflict": "Kiez-Konflikt — zwei Fraktionen prügeln sich. Unterstütze eine Seite im KiezFon oder vor Ort.",
	"description": "Täterbeschreibung — wer dich erkennt, meldet dich. Wechsel den Look im Kleiderschrank.",
	"klamotten": "Klamottenladen — Stücke und Sets kaufen. Kiez-Ruf schlägt auf den Preis, Business-Look gibt 5 % Rabatt.",
}
var _gun_alert_heat: float = 0.0       # Heat dieser Episode (max. GUN_ALERT_MAX)
const GUN_ALERT_TIME := 90.0
const GUN_ALERT_FIRST := 12.0
const GUN_ALERT_NEXT := 2.0
const GUN_ALERT_MAX := 20.0
const GUN_ALERT_FLOOR := 40.0
## Phase 13: Charterbescheinigung (darf >15 PS fahren).
var charter_license: bool = false
# Phase 14: Ziel-Assist-Stärke (0 aus / 1 sanft / 2 stark), persistiert.
var aim_assist_strength: int = 1
signal wanted_changed(level: int)
## Phase 27: Cop verletzt → setzt die Verhaftungs-Verfolgungszeit zurück
## (GTA: Fahrzeug-Verhaftung nur "without hurting any cop").
signal police_hurt
## Phase 29: Criminal-Profile (GTA VI) — separat vom Wanted, persistent.
signal profile_changed(tier: int)
var profile_points: float = 0.0
var profile_irredeemable: bool = false
var _last_crime_time: float = -100.0
## Phase 30: Bewährung nach Busted — sauber bleiben = Profil-Bonus,
## Rückfall (Wanted >0) = Widerruf. Separat vom Wanted, persistiert.
signal probation_changed(active: bool)
var probation_active: bool = false
var probation_remaining: float = 0.0
## Phase 31: Schutzweste (Ammu-Nation) — Rüstungspunkte, schlucken Schaden.
var armor: float = 0.0
# Phase 5: Gefahren-Event (Schuss/Explosion) — NPCs hören/sehen es.
signal danger_event(pos: Vector3, loud: bool)
# Phase 7: Persistenz — Berlin bleibt Berlin, Spielstand bleibt erhalten.
const SAVE_PATH := "user://save.bin"
const SAVE_VERSION := 1
const AUTOSAVE_INTERVAL := 30.0


func emit_danger(pos: Vector3, loud: bool = true) -> void:
	danger_event.emit(pos, loud)


## Fügt Kamera-Shake hinzu (geclampt). Wird vom PlayerController konsumiert.
func add_shake(amount: float) -> void:
	shake_trauma = clampf(shake_trauma + amount, 0.0, 1.0)


## Phase 5: Verbrechen meldet "Heat" (NPC-Tod, Explosion, Polizei-Angriff).
## Phase 74: mit pos + kind reicht der Aufrufer die Straftat an den
## HeatService weiter (Zeugen-Faktor + Täterbeschreibung). Ohne pos
## bleibt der Betrag unverändert (skriptete Ereignisse, Tests).
func add_crime(amount: float, pos: Vector3 = Vector3.INF, kind: String = "", skip: Object = null) -> void:
	_last_crime_time = float(Time.get_ticks_msec()) / 1000.0
	var heat := amount
	if pos != Vector3.INF:
		var hs := get_tree().get_first_node_in_group("heat_service")
		if hs != null and hs.has_method("crime_heat"):
			heat = float(hs.call("crime_heat", amount, pos, kind, skip))
	# Phase 69: Aggression (Rausch) lässt Straftaten mehr Heat erzeugen.
	_set_heat(wanted_heat + heat * (1.0 + crime_aggro))


## Phase 69: Heat auf mindestens `target` anheben — ohne Rausch-Faktor
## (Widerstand gegen die Festnahme, Aufpasser am Hehler sind keine Straftaten
## „mit Aggression").
func raise_heat_to(target: float) -> void:
	_last_crime_time = float(Time.get_ticks_msec()) / 1000.0
	_set_heat(maxf(wanted_heat, target))


func _set_heat(value: float) -> void:
	wanted_heat = clampf(value, 0.0, 100.0)
	var lvl := clampi(int(wanted_heat / 20.0), 0, 5)
	if lvl != wanted_level:
		wanted_level = lvl
		wanted_changed.emit(lvl)


## Zentraler Block-Check — Spieler/Waffe/Fahrzeug eingefroren,
## sobald irgendein Menü/Radial/Telefon/Karte/Tuning/Cutscene/Fahrt aktiv ist.
## ignore_own: ein Menü darf sich selbst schließen (M-Toggle im Missionsmenü),
## ohne dass die eigene Sperre den Toggle verschluckt.
func input_blocked(ignore_mission_menu: bool = false) -> bool:
	var mission_block := mission_menu_active and not ignore_mission_menu
	return paused or workbench_active or mission_block or travel_menu_active or coop_lobby_active \
		or weapon_wheel_active or utility_radial_active or transit_riding or phone_active or map_active \
		or tuning_active or cutscene_active


## Phase 11: Einstellungen (Maus) — werden im Spielstand persistiert.
func get_settings() -> Dictionary:
	return {
		"mouse_sensitivity": mouse_sensitivity,
		"controller_sensitivity": controller_sensitivity,
		"invert_y": invert_y,
		"insult_keycode": insult_keycode,
		"gesture_subtitles_enabled": gesture_subtitles_enabled,
		"npc_voice_volume": npc_voice_volume,
		"graphics": gfx.duplicate(),
	}


func apply_settings(d: Dictionary) -> void:
	mouse_sensitivity = clampf(float(d.get("mouse_sensitivity", 0.0022)), 0.0005, 0.006)
	controller_sensitivity = clampf(float(d.get("controller_sensitivity", 1.0)), 0.25, 3.0)
	invert_y = bool(d.get("invert_y", false))
	set_insult_keycode(int(d.get("insult_keycode", KEY_V)))
	set_gesture_subtitles_enabled(bool(d.get("gesture_subtitles_enabled", true)))
	set_npc_voice_volume(float(d.get("npc_voice_volume", 1.0)))
	# Phase 78: Grafik-Block (fehlt in alten Spielständen -> Standardwerte).
	gfx = GraphicsSettings.sanitize(d.get("graphics", {}))
	apply_graphics()


## Ändert nur die Tastaturbelegung; der Gamepad-Button bleibt als zweite
## Belegung erhalten. Das macht die Aktion sowohl im Menü als auch in
## Benutzerkonfigurationen remappbar und speichert den Wert im Spielstand.
func set_insult_keycode(keycode: int) -> void:
	if keycode <= KEY_NONE or keycode == KEY_ESCAPE:
		keycode = KEY_V
	insult_keycode = keycode
	if not InputMap.has_action("insult"):
		InputMap.add_action("insult")
	for event in InputMap.action_get_events("insult"):
		if event is InputEventKey:
			InputMap.action_erase_event("insult", event)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = insult_keycode
	InputMap.action_add_event("insult", key_event)
	if _insult_rebind_button != null:
		_insult_rebind_button.text = "Geste umbelegen: %s" % OS.get_keycode_string(insult_keycode)


func set_gesture_subtitles_enabled(enabled: bool) -> void:
	gesture_subtitles_enabled = enabled
	if _gesture_subtitles_check != null:
		_gesture_subtitles_check.set_pressed_no_signal(enabled)
	var voice := get_node_or_null("/root/VoiceManager")
	if voice != null and voice.has_method("set_subtitles_enabled"):
		voice.call("set_subtitles_enabled", enabled)


func set_npc_voice_volume(volume: float) -> void:
	npc_voice_volume = clampf(volume, 0.0, 1.0)
	if _npc_voice_volume_slider != null:
		_npc_voice_volume_slider.set_value_no_signal(npc_voice_volume * 100.0)
	var voice := get_node_or_null("/root/VoiceManager")
	if voice != null and voice.has_method("set_npc_voice_volume"):
		voice.call("set_npc_voice_volume", npc_voice_volume)


## Phase 78: Grafik-Einstellungen auf Viewport, Sonne, Umgebungen, Kamera
## und Engine anwenden. Wird beim Start, nach dem Laden der Welt und bei
## jeder Änderung im Menü aufgerufen.
func apply_graphics() -> void:
	GraphicsSettings.apply(get_tree(), gfx)
	if _grain_rect != null:
		var gm := _grain_rect.material as ShaderMaterial
		if gm != null:
			gm.set_shader_parameter("grain", float(gfx["grain"]))
		_grain_rect.visible = float(gfx["grain"]) > 0.001
	for dn in get_tree().get_nodes_in_group("day_night"):
		if dn.has_method("refresh_look"):
			dn.call("refresh_look")
	for weather in get_tree().get_nodes_in_group("weather_system"):
		if weather.has_method("set_quality_preset"):
			weather.call("set_quality_preset", int(gfx.get("preset", 1)))


## Einzelnen Grafik-Wert setzen (Menü) — sofort wirksam.
func set_gfx(key: String, value: Variant) -> void:
	if not GraphicsSettings.DEFAULTS.has(key):
		return
	var d := gfx.duplicate()
	d[key] = value
	gfx = GraphicsSettings.sanitize(d)
	apply_graphics()


## Preset (0 Niedrig, 1 Mittel, 2 Hoch) anwenden; Farbfilter bleibt erhalten.
func apply_gfx_preset(idx: int) -> void:
	gfx = GraphicsSettings.sanitize(GraphicsSettings.with_preset(gfx, idx))
	apply_graphics()


func reset_gfx() -> void:
	gfx = GraphicsSettings.DEFAULTS.duplicate()
	apply_graphics()


## Dichte-Faktor für Passanten und Verkehr (0.5 .. 1.5).
func gfx_npc_density() -> float:
	return float(gfx["npc_density"])


## Sichtfeld-Offset gegenüber dem Standard (75 Grad).
func gfx_fov_offset() -> float:
	return float(gfx["fov"]) - GraphicsSettings.DEFAULT_FOV


## Phase 9: Wanted komplett löschen (Polizei-Bestechung am POI).
func clear_wanted() -> void:
	wanted_heat = 0.0
	if wanted_level != 0:
		wanted_level = 0
		wanted_changed.emit(0)
	# Phase 75: Bestechung/Verhaftung beendet auch die Schusswaffen-Meldung.
	gun_alert_s = 0.0
	_gun_alert_heat = 0.0
	# Phase 74: Fahndung vorbei → Beschreibung, Verdacht und lkp löschen.
	var hs := get_tree().get_first_node_in_group("heat_service")
	if hs != null and hs.has_method("clear_all"):
		hs.call("clear_all")


# ------------------------------------------------------------
# Phase 29: Criminal-Profile (GTA VI) — misst WIE man Verbrechen
# begeht. Separat vom Wanted, überlebt Busted/Flucht (kein Reset
# in clear_wanted). Steuert Polizei-Tödlichkeit + Ergeben/Verhaftung.
# ------------------------------------------------------------

## Aktuelle Profil-Stufe (ProfileLib.Tier).
func profile_tier() -> int:
	return ProfileLib.tier_for_points(profile_points, profile_irredeemable)


## Profil-Punkte ändern (Kills/Cop-Treffer hoch, sauberer Decay runter).
## Irredeemable ist permanent — danach keine Änderung mehr.
func add_profile(amount: float) -> void:
	if profile_irredeemable:
		return
	var old_tier := profile_tier()
	profile_points = maxf(0.0, profile_points + amount)
	if ProfileLib.reaches_irredeemable(profile_points):
		profile_irredeemable = true
		show_hint("⚠️ PROFIL: IRREDEEMABLE — die Polizei schießt jetzt sofort. Kein Zurück.", 5.0)
	var new_tier := profile_tier()
	if new_tier != old_tier:
		profile_changed.emit(new_tier)
		if new_tier > old_tier:
			show_hint("Criminal-Profile: %s" % ProfileLib.tier_name(new_tier), 2.5)


## Kill melden (NpcDummy.die): Cop- oder Zivilisten-Tod → Profil-Punkte.
func report_kill(is_police: bool) -> void:
	add_profile(ProfileLib.COP_KILL if is_police else ProfileLib.CIV_KILL)


## Sauberer Abstieg (wanted 0 + Karenz vorbei): driftet Richtung Professional.
func _tick_profile_decay(delta: float) -> void:
	if profile_irredeemable or profile_points <= 0.0 or wanted_level > 0:
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - _last_crime_time < ProfileLib.CLEAN_GRACE:
		return
	add_profile(-ProfileLib.CLEAN_DECAY * delta)


# ------------------------------------------------------------
# Phase 30: Bewährung (Probation) — nach Busted eine Frist sauber
# bleiben. Erfolg = Profil-Bonus; Rückfall (Wanted >0) = Widerruf.
# Kein Heat-/Bail-Multiplikator (hält P27/P29-Regression stabil).
# ------------------------------------------------------------

## Bewährung starten (nach Busted). Läuft bereits eine, wird sie neu gesetzt.
func start_probation() -> void:
	probation_active = true
	probation_remaining = ProbationLib.DURATION
	probation_changed.emit(true)


## Bewährung pro Frame: Rückfall widerruft, sauber bleiben zählt herunter.
func _tick_probation(delta: float) -> void:
	if not probation_active:
		return
	if ProbationLib.is_violation(wanted_level):
		probation_active = false
		probation_remaining = 0.0
		probation_changed.emit(false)
		show_hint("Bewährung widerrufen — rückfällig geworden!", 3.0)
		return
	probation_remaining -= delta
	if probation_remaining <= 0.0:
		probation_active = false
		probation_remaining = 0.0
		probation_changed.emit(false)
		add_profile(-ProbationLib.CLEAN_BONUS)
		show_hint("Bewährung erfolgreich — Criminal-Profile gesunken.", 3.0)


## Phase 9: Geld gutschreiben (Auftragsbelohnung, Verkauf).
func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	money_changed.emit(money)
	if amount > 0:
		Sound.play_coin()   # Phase 42 (Audio): Münz-Ding


## Phase 9: Geld ausgeben (POI-Shops/Bestechung). False, wenn zu wenig da ist.
func spend_money(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	money_changed.emit(money)
	Sound.play_purchase()   # Phase 42 (Audio): Registrierkassen-Chunk
	return true


## Phase 10: Spieler hat ein Ziel angegriffen — Gang fokussiert es (6 s).
func notify_enemy(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	last_enemy = target
	_last_enemy_ms = Time.get_ticks_msec()


func get_recent_enemy() -> Node3D:
	if last_enemy != null and is_instance_valid(last_enemy) and Time.get_ticks_msec() - _last_enemy_ms < 6000:
		return last_enemy
	return null


## Phase 10: Waffe serialisieren (Module als IDs) für Locker/Save.
func serialize_weapon(w: WeaponResource) -> Dictionary:
	var mods: Dictionary = {}
	for slot in w.modules:
		var m: AttachmentModule = w.modules[slot]
		if m != null:
			mods[str(slot)] = m.id
	return {"name": w.display_name, "tuning": w.tuning, "modules": mods, "ammo": w.current_ammo, "durability": w.durability}


func deserialize_weapon(d: Dictionary) -> WeaponResource:
	var w := ModuleLibrary.build_default_pistol()
	w.display_name = str(d.get("name", "Waffe"))
	w.tuning = float(d.get("tuning", 0.0))
	w.modules.clear()
	var mods: Dictionary = d.get("modules", {})
	for slot in mods:
		var m := ModuleLibrary.get_module(str(mods[slot]))
		if m != null:
			w.modules[int(slot)] = m
	w.current_ammo = int(d.get("ammo", w.get_magazine_size()))
	w.durability = float(d.get("durability", 100.0))
	return w


## Waffe im Locker ablegen (upsert nach Name, max 8 — GTA5-Rad-Größe).
func store_weapon(w: WeaponResource) -> void:
	if w == null:
		return
	var data := serialize_weapon(w)
	for i in weapon_locker.size():
		if str(weapon_locker[i].get("name", "")) == w.display_name:
			weapon_locker[i] = data
			return
	if weapon_locker.size() >= 8:
		weapon_locker.pop_front()
	weapon_locker.append(data)


## Phase 83: Waffe aus dem Locker (Waffenrad) entfernen.
func remove_weapon_from_locker(wname: String) -> bool:
	for i in weapon_locker.size():
		if str(weapon_locker[i].get("name", "")) == wname:
			weapon_locker.remove_at(i)
			return true
	return false


## Komponenten-Inventar (Phase 3 Werkbank).
## Phase 73: zählt nur die Stückzahl — das Raster (loot_sync) wird daraus
## abgeleitet und darf dabei "überladen" sein (Belohnungen passen immer).
func add_component(id: String, amount: int = 1) -> void:
	components[id] = int(components.get(id, 0)) + amount
	_loot_dirty = true


func has_components(recipe: Dictionary) -> bool:
	for id in recipe:
		if int(components.get(id, 0)) < int(recipe[id]):
			return false
	return true


func consume_components(recipe: Dictionary) -> bool:
	if not has_components(recipe):
		return false
	for id in recipe:
		components[id] = int(components.get(id, 0)) - int(recipe[id])
	_loot_dirty = true
	return true


func component_name(id: String) -> String:
	return ModuleLibrary.COMPONENT_NAMES.get(id, id)


# ------------------------------------------------------------
# Phase 72: Beute & Hehlerei — Waren liegen im Komponenten-Inventar
# (neue IDs), zählen aber gegen die Traglast. Missionen/Asservaten-
# kammer nutzen weiter add_component (Belohnung, kein Aufheben).
# ------------------------------------------------------------

## Stückzahl aller Waren (GoodsLib) im Inventar.
func goods_count() -> int:
	return GoodsLib.count(components)


## Traglast: Grundwert + Kleidung (Phase 70: Rucksack +4, Cargohose +2 …).
func carry_limit() -> int:
	var bonus := 0
	if is_inside_tree():
		var cs := get_tree().get_first_node_in_group("clothing_system")
		if cs != null and cs.has_method("carry_bonus"):
			bonus = int(cs.call("carry_bonus"))
	return GoodsLib.CARRY_BASE + bonus + LootLib.backpack_carry(backpack_id)


## Freie Plätze bis zur Traglast.
func carry_free() -> int:
	return GoodsLib.free_slots(components, carry_limit())


## Ware aufnehmen (Aufheben/Raub/Bergung): begrenzt durch die Traglast
## (Stück). Was nicht ins Raster passt, bleibt als Stückzahl erhalten
## (Phase 73: kein Verlust). Liefert die aufgenommene Stückzahl.
func add_good(id: String, amount: int = 1) -> int:
	if not GoodsLib.is_good(id) or amount <= 0:
		return 0
	var n := add_item(id, amount)
	if n < amount and not tutorial_hint("carry"):
		show_hint("Traglast voll — abgeben oder ins Versteck", 2.2)
	return n


## Ware abgeben (Verkauf). Liefert die entnommene Stückzahl.
func remove_good(id: String, amount: int) -> int:
	var have := int(components.get(id, 0))
	var n := mini(amount, have)
	if n > 0:
		components[id] = have - n
		loot_take(id, n)
	return n


## Busted: heiße Ware (hot ≥ 2) konfiszieren. Liefert {id: Stückzahl}.
func confiscate_hot_goods() -> Dictionary:
	var taken := GoodsLib.confiscatable(components)
	for id in taken:
		components[str(id)] = 0
	_loot_dirty = true   # Phase 73: Raster folgt den Stückzahlen
	return taken

# ------------------------------------------------------------
# Phase 73: Beute-Inventar — Raster (Taschen + Rucksack-Slot) über
# `components`. `components` bleibt die Stückzahl-Wahrheit (Werkbank,
# Hehler, POI, Tests); das Raster ist die räumliche Schicht darüber.
# ------------------------------------------------------------

var backpack_id: String = ""            # Rucksack im Slot (LootLib.BACKPACKS)
var _pockets: GridInventory = null      # Taschen-Raster
var _backpack: GridInventory = null     # Raster des Rucksacks im Slot
var _loot_dirty: bool = true            # Raster passt nicht zu `components`
var _loot_editing: bool = false         # Raster wird gerade direkt bearbeitet (Loot-Menü)
var _loot_left: Dictionary = {}         # Stück, die (noch) nicht ins Raster passen
var _loot_overflow: int = 0             # Summe von _loot_left


## Stückzahlen ohne den Rucksack im Slot (der liegt nicht im Raster).
func _loot_counts() -> Dictionary:
	var out: Dictionary = {}
	for id in components:
		var n := int(components[id])
		if n > 0 and LootLib.is_item(str(id)):
			out[str(id)] = n
	if backpack_id != "" and out.has(backpack_id):
		out[backpack_id] = int(out[backpack_id]) - 1
		if int(out[backpack_id]) <= 0:
			out.erase(backpack_id)
	return out


static func _same_counts(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for id in a:
		if not b.has(id) or int(b[id]) != int(a[id]):
			return false
	return true


## Raster aus `components` (neu) aufbauen. force = auch wenn es schon passt.
## Ein manuell sortiertes Raster bleibt erhalten, solange die Stückzahlen
## stimmen. Liefert die Stückzahl, die NICHT ins Raster passt.
##
## WICHTIG: Während das Loot-Menü das Raster direkt bearbeitet (Drag & Drop,
## "Alles nehmen"), darf ein ungezwungenes loot_sync() NICHT neu aufbauen —
## es würde die halbfertige Verschiebung (Raster ≠ Stückzahlen) verwerfen.
## Dafür gibt es loot_begin_edit()/loot_end_edit(); force und `_loot_dirty`
## (externe Stückzahl-Änderung, z. B. Verband verbraucht) gewinnen immer.
func loot_sync(force: bool = false) -> int:
	if _loot_editing and not force and not _loot_dirty:
		return _loot_overflow
	var counts := _loot_counts()
	if not force and _pockets != null and _backpack != null and not _loot_dirty:
		var cur := _pockets.counts()
		var bc := _backpack.counts()
		for id in bc:
			cur[id] = int(cur.get(id, 0)) + int(bc[id])
		for id in _loot_left:
			cur[id] = int(cur.get(id, 0)) + int(_loot_left[id])
		if _same_counts(cur, counts):
			return _loot_overflow
	var bp := LootLib.backpack(backpack_id)
	var p := GridInventory.new(LootLib.POCKET_COLS, LootLib.POCKET_ROWS)
	var b := GridInventory.new(int(bp["cols"]), int(bp["rows"]))
	var left: Dictionary = {}
	var total := 0
	for id in LootLib.sorted_ids(counts):
		var want := int(counts[id])
		var got := p.add(str(id), want)
		if got < want and b.cols > 0:
			got += b.add(str(id), want - got)
		if got < want:
			left[str(id)] = want - got
			total += want - got
	_pockets = p
	_backpack = b
	_loot_left = left
	_loot_overflow = total
	_loot_dirty = false
	return total


## Loot-Menü: Raster wird jetzt direkt bearbeitet (Drag & Drop, Alles nehmen).
## Solange aktiv, baut loot_sync() nicht ungefragt neu auf. Jede Änderung
## endet mit loot_commit() (Raster -> Stückzahlen).
func loot_begin_edit() -> void:
	_loot_editing = true


## Bearbeitung beendet (Menü zu). Danach darf loot_sync() wieder prüfen.
func loot_end_edit() -> void:
	_loot_editing = false


## Raster -> Stückzahlen (nach Drag & Drop / Ablegen im Loot-Menü).
func loot_commit() -> void:
	if _pockets == null or _backpack == null:
		return
	if _loot_dirty:
		# Stückzahlen wurden von außen geändert (z. B. Belohnung, Konfiszierung)
		# und es liegt KEINE frische Raster-Änderung vor -> Stückzahlen gewinnen.
		loot_sync(true)
		return
	var out: Dictionary = {}
	for id in components:
		if not LootLib.is_item(str(id)):
			out[str(id)] = int(components[id])   # unbekannte IDs bleiben unangetastet
	for s in _pockets.stacks:
		var id := str(s["id"])
		out[id] = int(out.get(id, 0)) + int(s["count"])
	for s in _backpack.stacks:
		var id := str(s["id"])
		out[id] = int(out.get(id, 0)) + int(s["count"])
	for id in _loot_left:   # was nicht ins Raster passt, bleibt als Stückzahl erhalten
		out[id] = int(out.get(id, 0)) + int(_loot_left[id])
	if backpack_id != "":
		out[backpack_id] = int(out.get(backpack_id, 0)) + 1
	components = out
	_loot_dirty = false
	_loot_settle()


## Item aufnehmen (Beute, Kauf, Belohnung): Waren sind auf die Traglast
## gedeckelt. Liefert die aufgenommene Stückzahl; was nicht ins Raster
## passt, bleibt als Stückzahl "lose" daneben (kein Verlust).
func add_item(id: String, amount: int = 1) -> int:
	if not LootLib.is_item(id) or amount <= 0:
		return 0
	if id == "cash":
		add_money(amount)
		return amount
	var want := amount
	if GoodsLib.is_good(id):
		want = mini(want, carry_free())
	if want <= 0:
		return 0
	loot_sync()
	var got := 0
	if _loot_overflow == 0:
		got = _pockets.add(id, want)
		if got < want and _backpack.cols > 0:
			got += _backpack.add(id, want - got)
	if got < want:
		# Was nicht ins Raster passt, bleibt als Stückzahl "lose" daneben
		# (kein Verlust) und wird im Loot-Menü als Überladung angezeigt.
		_loot_left[id] = int(_loot_left.get(id, 0)) + (want - got)
		_loot_overflow += want - got
	components[id] = int(components.get(id, 0)) + want
	return want


## Lose Stücke in frei gewordene Zellen rücken lassen.
func _loot_settle() -> void:
	if _loot_left.is_empty() or _pockets == null or _backpack == null:
		return
	for id in _loot_left.keys():
		var n := int(_loot_left[id])
		var got := _pockets.add(str(id), n)
		if got < n and _backpack.cols > 0:
			got += _backpack.add(str(id), n - got)
		if got > 0:
			_loot_overflow = maxi(0, _loot_overflow - got)
			if n - got > 0:
				_loot_left[id] = n - got
			else:
				_loot_left.erase(id)


## Stück aus dem Raster nehmen (Verkauf, Verbrauch im Menü).
func loot_take(id: String, count: int) -> void:
	if _pockets == null or _backpack == null or _loot_dirty:
		_loot_dirty = true
		return
	var n := count
	if _backpack.cols > 0:
		n -= _backpack.remove(id, n)
	if n > 0:
		n -= _pockets.remove(id, n)
	if n > 0:
		var have := int(_loot_left.get(id, 0))
		var take := mini(have, n)
		_loot_left[id] = have - take
		_loot_overflow = maxi(0, _loot_overflow - take)
		n -= take
	if n > 0:
		_loot_dirty = true   # Raster hatte weniger als die Stückzahl
	else:
		_loot_settle()


func loot_pockets() -> GridInventory:
	loot_sync()
	return _pockets


func loot_backpack() -> GridInventory:
	loot_sync()
	return _backpack


## Stück, die nicht ins Raster passen (0 = alles drin).
func loot_overflow() -> int:
	loot_sync()
	return _loot_overflow


## Stück, die nicht ins Raster passen (id -> Anzahl).
func loot_left() -> Dictionary:
	loot_sync()
	return _loot_left


## Freie Zellen (Taschen + Rucksack).
func loot_free_cells() -> int:
	loot_sync()
	return _pockets.free_cells() + _backpack.free_cells()


## Rucksack anlegen (aus dem Bestand). Der alte wandert zurück ins Raster.
func equip_backpack(id: String) -> bool:
	if not LootLib.is_backpack(id) or int(components.get(id, 0)) <= 0:
		return false
	var old_counts := components.duplicate()
	var old_id := backpack_id
	components[id] = int(components.get(id, 0)) - 1
	backpack_id = id
	if loot_sync(true) > 0:
		components = old_counts
		backpack_id = old_id
		loot_sync(true)
		return false
	return true


func unequip_backpack() -> bool:
	if backpack_id == "":
		return true
	var old_id := backpack_id
	backpack_id = ""
	if loot_sync(true) > 0:
		backpack_id = old_id
		loot_sync(true)
		return false
	return true


var _hint_label: Label
var _perf_label: RichTextLabel
var _wanted_label: Label
var _heat_label: Label
var _money_label: Label
var _weapon_label: Label
var _air_label: Label
var _weapon_hud_timer: float = 0.0
var _area_label: Label
var _area_fade: float = 0.0
var _last_district: String = ""
var _passed_layer: CanvasLayer
var _passed_root: Control
var _passed_title: Label
var _passed_sub: Label
var _passed_timer: float = 0.0
var _district_label: Label
var _pause_stats: Label
var _pause_tabs: TabContainer
var _pause_navigation_hint: Label
var _gameplay_controls_hint: Label
var _full_map: BerlinFullMap
var _sens_slider: HSlider
var _controller_sens_slider: HSlider
var _invert_check: CheckBox
var _insult_rebind_button: Button
var _awaiting_insult_rebind: bool = false
var _controller_action_option: OptionButton
var _controller_rebind_button: Button
var _controller_reset_button: Button
var _controller_cancel_button: Button
var _controller_binding_status: Label
var insult_keycode: int = KEY_V
var gesture_subtitles_enabled: bool = true
var npc_voice_volume: float = 1.0
var _gesture_subtitles_check: CheckBox
var _npc_voice_volume_slider: HSlider

const CONTROLLER_ACTION_LABELS := {
	"insult": "Geste provozieren",
	"move_forward": "Vorwärts", "move_back": "Rückwärts",
	"move_left": "Links bewegen", "move_right": "Rechts bewegen",
	"jump": "Springen", "sprint": "Sprint", "crouch": "Ducken",
	"interact": "Interagieren", "landing_gear": "Fahrwerk", "cover": "Deckung",
	"grenade": "Granate", "aim": "Zielen", "target_switch": "Ziel wechseln",
	"throw": "Werfen", "rotate_hold": "Objekt drehen", "kick": "Tritt",
	"camera_toggle": "Kamera wechseln", "hold_near": "Objekt heranziehen",
	"hold_far": "Objekt entfernen", "pause": "Pause", "reload": "Nachladen",
	"mission_menu": "Aufträge", "weapon_wheel": "Waffenrad",
	"utility_radial": "Aktionsradial", "gang_recruit": "Crew rekrutieren",
	"phone": "KiezFon", "full_map": "Vollkarte", "hydraulic": "Hydraulik",
	"surrender": "Ergeben", "pee": "Wasser lassen", "pour_fuel": "Benzin ausgießen",
	"pour_alcohol": "Alkohol ausgießen", "ignite": "Entzünden",
	"dual_wield": "Zwei Waffen", "lasso": "Lasso", "radio_next": "Radiosender",
	"horn": "Hupe", "special_ability": "Spezialfähigkeit",
	"look_left": "Kamera links", "look_right": "Kamera rechts",
	"look_up": "Kamera hoch", "look_down": "Kamera runter",
	"workbench_slot_1": "Werkbank: Slot 1", "workbench_slot_2": "Werkbank: Slot 2",
	"workbench_slot_3": "Werkbank: Slot 3", "workbench_slot_4": "Werkbank: Slot 4",
	"workbench_slot_5": "Werkbank: Slot 5", "workbench_slot_6": "Werkbank: Slot 6",
	"workbench_slot_7": "Werkbank: Slot 7",
	"workbench_module_previous": "Werkbank: Vorheriges Modul",
	"workbench_module_next": "Werkbank: Nächstes Modul",
	"workbench_craft": "Werkbank: Modul bauen",
	"workbench_tune_up": "Werkbank: Tuning erhöhen",
	"workbench_tune_down": "Werkbank: Tuning verringern",
	"workbench_disassemble": "Werkbank: Zerlegung",
	"workbench_manipulator": "Werkbank: Manipulator bauen",
	"use_bandage": "Verband anlegen",
	"use_painkiller": "Schmerzmittel nehmen",
	"take_substance": "Substanz aus Vorrat nehmen",
}
var _crosshair: Control
var _save_timer: float = 0.0
var _district_timer: float = 0.0
var _hud_layer: CanvasLayer
var _vignette_layer: CanvasLayer
var _vignette_rect: TextureRect = null
# Phase 78: Filmkorn-Overlay (LookFilter-Shader) + Grafik-Tab im Pausenmenü.
var _grain_rect: ColorRect = null
var _gfx_menu: GraphicsMenu = null
var _fx_tint: ColorRect = null
var _water_tint: ColorRect = null
var _pause_layer: CanvasLayer
var _pause_resume: Button
var _perf_timer: float = 0.0
var _hint_timer: float = 0.0
var _current_hint: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_vignette()
	_build_hud()
	_build_pause_menu()
	if not Gamepad.rebind_state_changed.is_connected(_on_controller_rebind_state_changed):
		Gamepad.rebind_state_changed.connect(_on_controller_rebind_state_changed)
	if not Gamepad.joypad_binding_changed.is_connected(_on_controller_binding_changed):
		Gamepad.joypad_binding_changed.connect(_on_controller_binding_changed)
	call_deferred("_refresh_controller_hints")
	apply_graphics()   # Phase 78: Grafik-Standardwerte sofort setzen
	# Wanted-HUD nur bei Level-Wechsel aktualisieren (Signal, kein Per-Frame-String).
	wanted_changed.connect(_on_wanted_changed)
	# Phase 9: Geld-HUD nur bei Änderung (Signal).
	money_changed.connect(_on_money_changed)
	_on_money_changed(money)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Start-Inventar für die Werkbank (genug für Manipulator + Langlauf).
	# Phase 73: muss ins Taschen-Raster passen (6 × 4 Zellen) — sperrige
	# Teile (Rohr/Fass 2×2, Kanister, Kette) gibt es deshalb nur einzeln,
	# den Rest muss man sich zusammensuchen (Loot).
	components = {"scrap_metal": 12, "spring": 6, "gear": 4, "electronics": 5, "fuel_tank": 1, "schnaps": 1, "chain": 1, "barrel_scrap": 2, "lens": 2, "cell": 4}


## Phase 7: Beim Schließen des Fensters den Spielstand sichern.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func _unhandled_input(event: InputEvent) -> void:
	if _awaiting_insult_rebind and event is InputEventKey:
		var rebind_key := event as InputEventKey
		if rebind_key.pressed and not rebind_key.echo:
			_awaiting_insult_rebind = false
			if rebind_key.keycode != KEY_ESCAPE:
				var new_key := int(rebind_key.physical_keycode if rebind_key.physical_keycode > 0 else rebind_key.keycode)
				set_insult_keycode(new_key)
				if _insult_rebind_button != null:
					_insult_rebind_button.text = "Geste umbelegen: %s" % OS.get_keycode_string(insult_keycode)
				save_game()
				show_hint("Geste: %s" % OS.get_keycode_string(insult_keycode), 1.5)
			elif _insult_rebind_button != null:
				_insult_rebind_button.text = "Geste umbelegen: %s" % OS.get_keycode_string(insult_keycode)
			get_viewport().set_input_as_handled()
			return
	var is_joypad_event := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if paused and _pause_tabs != null and is_joypad_event:
		if Gamepad.joypad_action_just_pressed(event, &"weapon_wheel"):
			_pause_tabs.current_tab = (_pause_tabs.current_tab + 1) % _pause_tabs.get_tab_count()
			_focus_pause_tab()
			get_viewport().set_input_as_handled()
			return
		elif Gamepad.joypad_action_just_pressed(event, &"cover"):
			_pause_tabs.current_tab = posmod(_pause_tabs.current_tab - 1, _pause_tabs.get_tab_count())
			_focus_pause_tab()
			get_viewport().set_input_as_handled()
			return
	var cancel_top_layer := event.is_action_pressed("ui_cancel") \
		and (paused or workbench_active or travel_menu_active or cutscene_active)
	if event.is_action_pressed("pause") or cancel_top_layer:
		if workbench_active:
			var wb := get_tree().get_first_node_in_group("workbench")
			if wb != null and wb.has_method("deactivate"):
				wb.call("deactivate")
			else:
				workbench_active = false
		elif mission_menu_active:
			mission_menu_active = false   # Esc schließt erst das Auftragsmenü.
		elif travel_menu_active:
			travel_menu_active = false    # Phase 9: dann das Schnellreise-Menü.
		# Phase 11: Esc schließt das oberste Overlay, statt zusätzlich zu pausieren.
		elif phone_active and has_node("/root/Phone"):
			get_node("/root/Phone").close()
		elif map_active and has_node("/root/FullMap"):
			get_node("/root/FullMap").close()
		elif tuning_active and has_node("/root/Tuning"):
			get_node("/root/Tuning").close()
		elif cutscene_active and has_node("/root/Story"):
			get_node("/root/Story").end_cutscene()   # Cutscene überspringen
		else:
			set_paused(not paused)
	elif event.is_action_pressed("perf_hud"):
		perf_visible = not perf_visible
		_perf_label.visible = perf_visible
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F5:
			save_game()
			show_hint("Spielstand gespeichert (F5)", 1.2)
		elif key.keycode == KEY_F9:
			if load_game():
				show_hint("Spielstand geladen (F9)", 1.2)
			else:
				show_hint("Kein Spielstand vorhanden", 1.2)


func _refresh_controller_hints() -> void:
	_update_gameplay_controls_hint()
	_update_pause_navigation_hint()


func _controller_action_label(action: StringName, fallback: String) -> String:
	if Gamepad == null:
		return fallback
	return Gamepad.joypad_action_label(action, fallback)


func _controller_movement_label() -> String:
	if Gamepad == null:
		return "LS"
	var actions: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]
	var bindings: Array[String] = []
	var all_left_stick := true
	var has_binding := false
	for action in actions:
		var summary := Gamepad.joypad_binding_summary(action)
		if summary == "Nicht belegt":
			all_left_stick = false
			continue
		has_binding = true
		for label in summary.split(" / "):
			if not bindings.has(label):
				bindings.append(label)
			all_left_stick = all_left_stick and label.begins_with("Left Stick")
	if not has_binding or not all_left_stick:
		return ", ".join(bindings) if not bindings.is_empty() else "unbelegt"
	return "LS"


func _update_gameplay_controls_hint() -> void:
	if _gameplay_controls_hint == null:
		return
	var keyboard_line_1 := "WASD+Shift | Space Springen | F Tritt | E Greifen/Shop | LMB Feuern/Werfen"
	var keyboard_line_2 := "Tab Waffenrad | G Gang | M Aufträge | V Kamera | F5/F9 Save | F3 Perf | Esc Pause"
	var controller_line := "Pad: %s bewegen | %s sprinten | %s springen | %s interagieren | %s/%s zielen/werfen | %s Waffenrad | %s Pause" % [
		_controller_movement_label(),
		_controller_action_label(&"sprint", "LS drücken"),
		_controller_action_label(&"jump", "A"),
		_controller_action_label(&"interact", "Y"),
		_controller_action_label(&"aim", "LT"),
		_controller_action_label(&"throw", "RT"),
		_controller_action_label(&"weapon_wheel", "LB"),
		_controller_action_label(&"pause", "Start"),
	]
	_gameplay_controls_hint.text = "%s\n%s\n%s" % [keyboard_line_1, keyboard_line_2, controller_line]


func _update_pause_navigation_hint() -> void:
	if _pause_navigation_hint == null or Gamepad == null:
		return
	var next_tab := Gamepad.joypad_action_label(&"weapon_wheel", "LB")
	var previous_tab := Gamepad.joypad_action_label(&"cover", "RB")
	var accept := Gamepad.joypad_action_label(&"ui_accept", "A")
	var cancel := Gamepad.joypad_action_label(&"ui_cancel", "B")
	_pause_navigation_hint.text = "%s/%s Tabs · D-Pad/Stick Fokus · %s auswählen · %s zurück" % [
		next_tab, previous_tab, accept, cancel,
	]


func _focus_pause_tab() -> void:
	if _pause_tabs == null:
		return
	var page := _pause_tabs.get_current_tab_control()
	var target: Control = _find_focusable_control(page) if page != null else null
	if target != null:
		target.grab_focus()
	elif _pause_resume != null:
		_pause_resume.grab_focus()


func _controller_rebindable_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	for action_variant in InputMap.get_actions():
		var action := StringName(action_variant)
		var action_name := String(action)
		# Preserve native menu navigation and keep debug-only toggles out of player settings.
		if action_name.begins_with("ui_") or action == &"perf_hud":
			continue
		actions.append(action)
	actions.sort()
	return actions


func _build_controller_rebind_controls(parent: VBoxContainer) -> void:
	var label := Label.new()
	label.text = "Controller-Belegung (Taste/Achse auswählen)"
	parent.add_child(label)
	_controller_action_option = OptionButton.new()
	_controller_action_option.focus_mode = Control.FOCUS_ALL
	for action in _controller_rebindable_actions():
		_controller_action_option.add_item(str(CONTROLLER_ACTION_LABELS.get(String(action), String(action))))
		_controller_action_option.set_item_metadata(
			_controller_action_option.get_item_count() - 1, action)
	if _controller_action_option.get_item_count() > 0:
		_controller_action_option.select(0)
	parent.add_child(_controller_action_option)
	_controller_action_option.item_selected.connect(func(_index: int) -> void:
		_refresh_controller_rebind_controls())
	_controller_binding_status = Label.new()
	_controller_binding_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_controller_binding_status)
	_controller_rebind_button = Button.new()
	_controller_rebind_button.text = "Controller-Eingabe aufnehmen"
	_controller_rebind_button.focus_mode = Control.FOCUS_ALL
	_controller_rebind_button.pressed.connect(_on_controller_rebind_pressed)
	parent.add_child(_controller_rebind_button)
	_controller_reset_button = Button.new()
	_controller_reset_button.text = "Projektbelegung wiederherstellen"
	_controller_reset_button.focus_mode = Control.FOCUS_ALL
	_controller_reset_button.pressed.connect(_on_controller_rebind_reset_pressed)
	parent.add_child(_controller_reset_button)
	_controller_cancel_button = Button.new()
	_controller_cancel_button.text = "Aufnahme abbrechen"
	_controller_cancel_button.focus_mode = Control.FOCUS_ALL
	_controller_cancel_button.visible = false
	_controller_cancel_button.pressed.connect(_on_controller_rebind_cancel_pressed)
	parent.add_child(_controller_cancel_button)
	_refresh_controller_rebind_controls()


func _selected_controller_action() -> StringName:
	if _controller_action_option == null or _controller_action_option.get_item_count() == 0:
		return &""
	return StringName(str(_controller_action_option.get_item_metadata(
		_controller_action_option.selected)))


func _refresh_controller_rebind_controls() -> void:
	if _controller_binding_status == null:
		return
	var action := _selected_controller_action()
	if action.is_empty():
		_controller_binding_status.text = "Keine Controller-Aktionen verfügbar."
		return
	var summary := Gamepad.joypad_binding_summary(action)
	var conflicts := Gamepad.joypad_conflicts(action)
	_controller_binding_status.text = "Aktuelle Belegung: %s" % summary
	if not conflicts.is_empty():
		var conflict_names: Array[String] = []
		for conflict in conflicts:
			conflict_names.append(str(conflict))
		_controller_binding_status.text += "\nAchtung — doppelt belegt mit: %s" % ", ".join(conflict_names)
		_controller_binding_status.add_theme_color_override("font_color", Color(1.0, 0.65, 0.3))
	else:
		_controller_binding_status.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96))
	_controller_reset_button.disabled = not Gamepad.has_custom_joypad_binding(action)


func _on_controller_rebind_pressed() -> void:
	var action := _selected_controller_action()
	if action.is_empty() or not Gamepad.begin_rebind(action):
		return
	_controller_binding_status.text = "Taste drücken oder Stick deutlich auslenken (Esc oder Abbrechen)."
	show_hint("Controller-Eingabe aufnehmen — Esc oder Abbrechen beendet die Aufnahme", 3.0)


func _on_controller_rebind_reset_pressed() -> void:
	var action := _selected_controller_action()
	if not action.is_empty():
		Gamepad.reset_joypad_binding(action)
		_refresh_controller_rebind_controls()


func _on_controller_rebind_cancel_pressed() -> void:
	Gamepad.cancel_rebind()
	_refresh_controller_rebind_controls()


func _on_controller_rebind_state_changed(action: StringName, active: bool) -> void:
	if action != _selected_controller_action() or _controller_rebind_button == null:
		return
	_controller_cancel_button.visible = active
	_controller_rebind_button.text = "Aufnahme aktiv — Esc oder Abbrechen" if active \
		else "Controller-Eingabe aufnehmen"
	if not active:
		_refresh_controller_rebind_controls()


func _on_controller_binding_changed(action: StringName) -> void:
	_update_gameplay_controls_hint()
	_update_pause_navigation_hint()
	if action == _selected_controller_action():
		_refresh_controller_rebind_controls()


func _find_focusable_control(node: Node) -> Control:
	if node is Control and (node as Control).get_focus_mode_with_override() != Control.FOCUS_NONE:
		return node as Control
	for child in node.get_children():
		var found := _find_focusable_control(child)
		if found != null:
			return found
	return null


func _process(delta: float) -> void:
	if not paused:
		playtime += delta
	# Shake-Trauma klingt ab (quadratisch in der Wirkung, linear im Abbau).
	if shake_trauma > 0.0:
		shake_trauma = maxf(0.0, shake_trauma - delta * 1.6)
	# Phase 10: Waffen-/Munitions-HUD (4 Hz) + Gebiets-Popup abklingen lassen.
	_weapon_hud_timer += delta
	if _weapon_hud_timer >= 0.25:
		_weapon_hud_timer = 0.0
		_update_weapon_hud()
		_update_air_hud()
	if _area_fade > 0.0:
		_area_fade = maxf(0.0, _area_fade - delta)
		_area_label.modulate.a = clampf(_area_fade, 0.0, 1.0)
	# "Mission Passed"-Screen: 0,5 s einblenden, halten, 1 s ausblenden.
	if _passed_timer > 0.0:
		_passed_timer = maxf(0.0, _passed_timer - delta)
		var a := 1.0
		if _passed_timer > 4.0:
			a = (4.5 - _passed_timer) / 0.5
		elif _passed_timer < 1.0:
			a = _passed_timer
		_passed_root.modulate.a = clampf(a, 0.0, 1.0)
		if _passed_timer <= 0.0:
			_passed_layer.visible = false
	# Wanted-Heat klingt ab (3/s); Level = Heat/20, gecacht (kein Signal-Spam).
	# Phase 13: Wasser bricht die Verfolgung (GTA5: unter Brücken tauchen).
	var hidden_under := false
	var pc := get_tree().get_first_node_in_group("player") as PlayerController
	if pc != null:
		hidden_under = pc.is_underwater()
		if _water_tint != null:
			_water_tint.visible = hidden_under
	# Phase 69: Rausch-FX — Skalare aus dem IntoxSystem (1 Hz), hier nur
	# auf die vorhandene Vignette und ein ColorRect gelegt (kein Shader).
	if _vignette_rect != null:
		var va := float(gfx["vignette"]) * (1.0 + fx_vignette)   # Phase 78: Grafik-Faktor
		if _vignette_rect.modulate.a != va:
			_vignette_rect.modulate.a = va
	if _fx_tint != null:
		var show_tint := fx_tint.a > 0.004
		if _fx_tint.visible != show_tint:
			_fx_tint.visible = show_tint
		if show_tint:
			_fx_tint.color = fx_tint
	if wanted_heat > 0.0:
		# Phase 23: stufenabhängiger Abbau (GTA5: 30/45/60/75/90 s je Stern).
		var decay := 9.0 if hidden_under else PoliceLib.decay_rate(wanted_level)
		# Phase 74: Sichtlinie stoppt den Abbau ab 2★; im eigenen Versteck
		# baut die Fahndung ×2/×3/×4 schneller ab (Architektur §3.7/§3.8).
		if heat_seen and wanted_level >= 2:
			decay = 0.0
		elif heat_hidden:
			decay *= heat_hide_factor
		wanted_heat = maxf(0.0, wanted_heat - delta * decay)
		var lvl := clampi(int(wanted_heat / 20.0), 0, 5)
		if lvl != wanted_level:
			wanted_level = lvl
			wanted_changed.emit(lvl)
	# Phase 75: Schusswaffen-Meldung — solange sie läuft, bleibt die Fahndung
	# mindestens bei 2★ (nur wenn überhaupt Heat da ist).
	if gun_alert_s > 0.0:
		gun_alert_s = maxf(0.0, gun_alert_s - delta)
		if gun_alert_s > 0.0 and wanted_heat > 0.0 and wanted_heat < GUN_ALERT_FLOOR:
			wanted_heat = GUN_ALERT_FLOOR
			var flvl := clampi(int(wanted_heat / 20.0), 0, 5)
			if flvl != wanted_level:
				wanted_level = flvl
				wanted_changed.emit(flvl)
	# Phase 29: Criminal-Profile driftet bei sauberer Zeit zurück.
	_tick_profile_decay(delta)
	# Phase 30: Bewährung herunterzählen / bei Rückfall widerrufen.
	_tick_probation(delta)
	# Phase 74: Fahndungs-Statuszeile (4 Hz, nur wenn sich der Text ändert).
	_heat_timer += delta
	if _heat_timer >= 0.25 and _heat_label != null:
		_heat_timer = 0.0
		var txt := ""
		var hs := get_tree().get_first_node_in_group("heat_service")
		if hs != null and hs.has_method("hud_text"):
			txt = str(hs.call("hud_text"))
		if _heat_label.text != txt:
			_heat_label.text = txt
	# Perf-HUD: 4 Hz statt 60 Hz -> spart ~90 % der HUD-Kosten.
	if perf_visible:
		_perf_timer += delta
		if _perf_timer >= 0.25:
			_perf_timer = 0.0
			_update_perf_label()
	# Hinweis-Label automatisch ausblenden.
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_current_hint = ""
			_hint_label.text = ""
			hint_changed.emit("")
	# Phase 7: Autosave (30 s) + Bezirks-HUD (2 Hz) — billige, gedrosselte Writes.
	_save_timer += delta
	if _save_timer >= AUTOSAVE_INTERVAL:
		_save_timer = 0.0
		save_game()
	_district_timer += delta
	if _district_timer >= 0.5:
		_district_timer = 0.0
		_update_district_label()
	# Phase 76: Kartenmarker — POIs in der Nähe werden „entdeckt" (1 Hz).
	_discover_timer += delta
	if _discover_timer >= 1.0:
		_discover_timer = 0.0
		_discover_nearby()


## Liefert einen billigen Shake-Offset (Sinus-Rauschen, keine Noise-Allokation).
## trauma^2 sorgt für "viel bei Explosion, kaum bei kleinem Stoß".
func get_shake_offset(time: float) -> Vector3:
	var t := shake_trauma * shake_trauma
	var out := Vector3.ZERO
	if t > 0.0001:
		out = Vector3(
			sin(time * 47.0) * 0.06 * t,
			sin(time * 61.0 + 1.7) * 0.05 * t,
			sin(time * 39.0 + 4.2) * 0.03 * t)
	# Phase 69: Rausch-Sway — langsamer Sinus, auch ohne Trauma.
	if fx_sway > 0.0001:
		out += Vector3(
			sin(time * 1.9) * FX_SWAY_X * fx_sway,
			sin(time * 1.3 + 1.1) * FX_SWAY_Y * fx_sway,
			sin(time * 0.9 + 2.3) * FX_SWAY_ROLL * fx_sway)
	return out


## Zeigt einen kontextsensitiven Hinweis (z. B. "[E] Aufheben").
func show_hint(text: String, duration: float = 0.15) -> void:
	if text == _current_hint:
		_hint_timer = duration
		return
	_current_hint = text
	_hint_label.text = text
	_hint_timer = duration
	hint_changed.emit(text)


# ------------------------------------------------------------
# Phase 76: Hinweise (einmalig) + Kartenmarker (entdeckte Spots)
# ------------------------------------------------------------

## Einmaligen Hinweis zeigen. true = gezeigt (erstes Mal), false = schon bekannt.
func tutorial_hint(id: String) -> bool:
	if tutorial_seen.has(id) or not TUTORIAL.has(id):
		return false
	tutorial_seen[id] = true
	show_hint(str(TUTORIAL[id]), 6.0)
	return true


func discover(id: String) -> void:
	if id != "":
		discovered[id] = true


func is_discovered(id: String) -> bool:
	return discovered.has(id)


## 1-Hz-Scan: POIs im Umkreis von DISCOVER_RADIUS werden entdeckt.
func _discover_nearby() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var pp := player.global_position
	for p in BerlinPOI.CATALOG:
		var id := str(p["id"])
		if discovered.has(id):
			continue
		var pos: Vector3 = p["pos"]
		if absf(pos.x - pp.x) <= DISCOVER_RADIUS and absf(pos.z - pp.z) <= DISCOVER_RADIUS:
			discovered[id] = true


func set_paused(value: bool) -> void:
	if value:
		save_game()   # Phase 7: beim Pausieren sichern (Berlin bleibt erhalten).
		_refresh_controller_rebind_controls()
		_update_pause_stats()
		# Phase 11: Vollkarte + Einstellungen beim Öffnen aktualisieren.
		if _full_map != null:
			_full_map.refresh()
		if _sens_slider != null:
			_sens_slider.value = mouse_sensitivity
		if _controller_sens_slider != null:
			_controller_sens_slider.value = controller_sensitivity
		if _invert_check != null:
			_invert_check.button_pressed = invert_y
		if _gfx_menu != null:
			_gfx_menu.refresh()
	else:
		Gamepad.cancel_rebind()
	paused = value
	get_tree().paused = value
	_pause_layer.visible = value
	if value and _pause_resume != null:
		_pause_resume.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	Sound.play_ui()   # Phase 42: Pause auf/zu tickt


## Phase 10: GTA5-Wanted — immer 5 Sterne, aktive gold/rot, inaktive grau.
## Nur bei Level-Wechsel aufgerufen -> keine Frame-Kosten.
func _on_wanted_changed(level: int) -> void:
	var stars := ""
	for i in 5:
		stars += "★" if i < level else "☆"
	_wanted_label.text = stars
	_wanted_label.visible = true
	var col := Color(1.0, 0.85, 0.2) if level <= 2 else Color(1.0, 0.4, 0.25)
	if level <= 0:
		col = Color(0.4, 0.4, 0.45, 0.6)
	_wanted_label.add_theme_color_override("font_color", col)
	if level >= 1:
		tutorial_hint("wanted")


## Phase 10: "Mission Passed"-Overlay (GTA5-Look: goldener Titel + Belohnung).
func _build_mission_passed() -> void:
	_passed_layer = CanvasLayer.new()
	_passed_layer.layer = 15
	_passed_layer.visible = false
	add_child(_passed_layer)
	_passed_root = Control.new()
	_passed_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_passed_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_passed_layer.add_child(_passed_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_passed_root.add_child(dim)
	_passed_title = Label.new()
	_passed_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_passed_title.position = Vector2(-300, 220)
	_passed_title.size = Vector2(600, 60)
	_passed_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_passed_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	_passed_title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_passed_title.add_theme_constant_override("outline_size", 6)
	_passed_title.add_theme_font_size_override("font_size", 44)
	_passed_root.add_child(_passed_title)
	# Phase 42 (CC0): Erfolgs-Burst (gleiches Motiv wie Statistik-Tab) über dem Titel.
	var passed_icon := UIIcons.rect("progress", 84.0)
	passed_icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	passed_icon.position = Vector2(-42, 120)
	_passed_root.add_child(passed_icon)
	_passed_sub = Label.new()
	_passed_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_passed_sub.position = Vector2(-300, 290)
	_passed_sub.size = Vector2(600, 120)
	_passed_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_passed_sub.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	_passed_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_passed_sub.add_theme_constant_override("outline_size", 4)
	_passed_sub.add_theme_font_size_override("font_size", 22)
	_passed_root.add_child(_passed_sub)


## Phase 9: Geld-HUD ("€ 500") — GTA5-Cash oben rechts.
func _on_money_changed(amount: int) -> void:
	_money_label.text = "€ %d" % amount


## Phase 7: Spielstand speichern (Position/HP/Kamera/Inventar/Wanted).
## Binär via StreamPeerBuffer.put_var — kompakt, keine JSON-Allocations.
func save_game() -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return
	var data := {
		"version": SAVE_VERSION,
		"pos": player.global_position,
		"health": player.health,
		"cam_mode": int(player.cam_mode),
		"components": components,
		"wanted_heat": wanted_heat,
		"money": money,
		"weapon_locker": weapon_locker,
		"dual_weapon": player.get_weapon_system().get_dual_save_data() if player.get_weapon_system() != null else {},
		"trunks": trunk_data,
		"playtime": playtime,
		"settings": get_settings(),
		"vehicle_upgrades": vehicle_upgrades,
		"destruction": get_node("/root/Destruction").get_save_data() if has_node("/root/Destruction") else {},
		"water": get_water_save_data(),
		"air": get_air_save_data(),
		"weather": get_weather_save_data(),
		"story": get_node("/root/Story").get_save_data() if has_node("/root/Story") else {"progress": story_progress},
		"missions": get_node("/root/Missions").get_save_data() if has_node("/root/Missions") else {},
		"events": get_events_save_data(),
		"flight_school": get_flight_school_save_data(),
		"phase18": get_phase18_save_data(),
		"phase19": get_phase19_save_data(),
		"phase20": get_phase20_save_data(),
		"phase21": get_phase21_save_data(),
		"phase22": get_phase22_save_data(),
		"phase23": get_phase23_save_data(),
		"phase24": get_phase24_save_data(),
		"phase25": get_phase25_save_data(),
		"phase26": get_phase26_save_data(),
		"phase27": get_phase27_save_data(),
		"phase28": get_phase28_save_data(),
		"phase29": get_phase29_save_data(),
		"phase30": get_phase30_save_data(),
		"phase31": get_phase31_save_data(),
		"phase68": get_phase68_save_data(),
		"phase69": get_phase69_save_data(),
		"phase70": get_phase70_save_data(),
		"phase71": get_phase71_save_data(),
		"phase72": get_phase72_save_data(),
		"phase73": get_phase73_save_data(),
		"phase74": get_phase74_save_data(),
		"phase75": get_phase75_save_data(),
		"phase76": get_phase76_save_data(),
	}
	var spb := StreamPeerBuffer.new()
	spb.put_var(data)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_buffer(spb.data_array)
		f.close()


## Spielstand laden (beim Start). Liefert false, wenn keiner existiert.
func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var spb := StreamPeerBuffer.new()
	spb.data_array = f.get_buffer(f.get_length())
	f.close()
	var data: Variant = spb.get_var()
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != SAVE_VERSION:
		return false
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	if player == null:
		return false
	player.global_position = data.get("pos", player.global_position)
	player.velocity = Vector3.ZERO
	player.health = float(data.get("health", 100.0))
	player.cam_mode = int(data.get("cam_mode", 0)) as PlayerController.CamMode
	components = data.get("components", components)
	wanted_heat = float(data.get("wanted_heat", 0.0))
	apply_water_save_data(data.get("water", {}))
	apply_air_save_data(data.get("air", {}))
	wanted_level = clampi(int(wanted_heat / 20.0), 0, 5)
	money = int(data.get("money", 500))
	money_changed.emit(money)
	weapon_locker = data.get("weapon_locker", [])
	if player.get_weapon_system() != null:
		player.get_weapon_system().apply_dual_save_data(data.get("dual_weapon", {}))
	trunk_data = data.get("trunks", {})
	playtime = float(data.get("playtime", 0.0))
	apply_settings(data.get("settings", {}))
	vehicle_upgrades = data.get("vehicle_upgrades", {})
	apply_vehicle_upgrades()
	if has_node("/root/Destruction"):
		get_node("/root/Destruction").load_save_data(data.get("destruction", {}))
	var story: Dictionary = data.get("story", {})
	story_progress = story.get("progress", {})
	if has_node("/root/Missions"):
		get_node("/root/Missions").load_save_data(data.get("missions", {}))
	apply_events_save_data(data.get("events", {}))
	apply_flight_school_save_data(data.get("flight_school", {}))
	apply_phase18_save_data(data.get("phase18", {}))
	apply_phase19_save_data(data.get("phase19", {}))
	apply_phase20_save_data(data.get("phase20", {}))
	apply_phase21_save_data(data.get("phase21", {}))
	apply_weather_save_data(data.get("weather", {}))
	apply_phase22_save_data(data.get("phase22", {}))
	apply_phase23_save_data(data.get("phase23", {}))
	apply_phase24_save_data(data.get("phase24", {}))
	apply_phase25_save_data(data.get("phase25", {}))
	apply_phase26_save_data(data.get("phase26", {}))
	apply_phase27_save_data(data.get("phase27", {}))
	apply_phase28_save_data(data.get("phase28", {}))
	apply_phase29_save_data(data.get("phase29", {}))
	apply_phase30_save_data(data.get("phase30", {}))
	apply_phase31_save_data(data.get("phase31", {}))
	apply_phase68_save_data(data.get("phase68", {}))
	apply_phase69_save_data(data.get("phase69", {}))
	apply_phase70_save_data(data.get("phase70", {}))
	apply_phase71_save_data(data.get("phase71", {}))
	apply_phase72_save_data(data.get("phase72", {}))
	apply_phase73_save_data(data.get("phase73", {}))
	apply_phase74_save_data(data.get("phase74", {}))
	apply_phase75_save_data(data.get("phase75", {}))
	apply_phase76_save_data(data.get("phase76", {}))
	return true


## Phase 16: Erledigte Zufalls-Events persistieren (Einweg pro Typ).

# ------------------------------------------------------------
# Phase 68: Körperzustand (Ausdauer, Verletzungen, Blutung)
# ------------------------------------------------------------

func get_phase68_save_data() -> Dictionary:
	var out := {"body": {}}
	var bs := get_tree().get_first_node_in_group("body_system")
	if bs != null and bs.has_method("get_save_data"):
		out["body"] = bs.call("get_save_data")
	return out


func apply_phase68_save_data(data: Dictionary) -> void:
	var bs := get_tree().get_first_node_in_group("body_system")
	if bs != null and bs.has_method("load_data"):
		bs.call("load_data", data.get("body", {}))

# ------------------------------------------------------------
# Phase 69: Rausch & Kater (Dosen, Toleranz, Vorrat)
# ------------------------------------------------------------

func get_phase69_save_data() -> Dictionary:
	var out := {"intox": {}}
	var ix := get_tree().get_first_node_in_group("intox_system")
	if ix != null and ix.has_method("get_save_data"):
		out["intox"] = ix.call("get_save_data")
	return out


func apply_phase69_save_data(data: Dictionary) -> void:
	var ix := get_tree().get_first_node_in_group("intox_system")
	if ix != null and ix.has_method("load_save_data"):
		ix.call("load_save_data", data.get("intox", {}))


# ------------------------------------------------------------
# Phase 70: Klamotten (Besitz, angelegte Stücke, Look-Signatur)
# ------------------------------------------------------------

func get_phase70_save_data() -> Dictionary:
	var out := {"clothing": {}}
	var cs := get_tree().get_first_node_in_group("clothing_system")
	if cs != null and cs.has_method("get_save_data"):
		out["clothing"] = cs.call("get_save_data")
	return out


func apply_phase70_save_data(data: Dictionary) -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system")
	if cs != null and cs.has_method("load_data"):
		cs.call("load_data", data.get("clothing", {}))


# ------------------------------------------------------------
# Phase 71: Kiez-Ruf (3 Fraktionen) + Kontroll-Vektor
# ------------------------------------------------------------

func get_phase71_save_data() -> Dictionary:
	var out := {"factions": {}}
	var fs := get_tree().get_first_node_in_group("faction_system")
	if fs != null and fs.has_method("get_save_data"):
		out["factions"] = fs.call("get_save_data")
	return out


func apply_phase71_save_data(data: Dictionary) -> void:
	var fs := get_tree().get_first_node_in_group("faction_system")
	if fs != null and fs.has_method("load_data"):
		fs.call("load_data", data.get("factions", {}))


# ------------------------------------------------------------
# Phase 72: Hehler-Netz (Markt, Zuverlässigkeit, Sperren)
# ------------------------------------------------------------

func get_phase72_save_data() -> Dictionary:
	var out := {"fence": {}}
	var fz := get_tree().get_first_node_in_group("fence_system")
	if fz != null and fz.has_method("get_save_data"):
		out["fence"] = fz.call("get_save_data")
	return out


func apply_phase72_save_data(data: Dictionary) -> void:
	var fz := get_tree().get_first_node_in_group("fence_system")
	if fz != null and fz.has_method("load_save_data"):
		fz.call("load_save_data", data.get("fence", {}))


# ------------------------------------------------------------
# Phase 73: Beute-Inventar (Rucksack-Slot + Raster-Anordnung)
# ------------------------------------------------------------

func get_phase73_save_data() -> Dictionary:
	if _loot_dirty or _pockets == null or _backpack == null:
		loot_sync(true)
	loot_commit()   # components = Stückzahl-Wahrheit (inkl. Rucksack im Slot)
	var containers: Dictionary = {}
	var ls := get_tree().get_first_node_in_group("loot_system")
	if ls != null and ls.has_method("get_save_data"):
		containers = ls.call("get_save_data")
	return {"backpack": backpack_id, "pockets": _pockets.to_dict(), "pack": _backpack.to_dict(),
		"containers": containers}


func apply_phase73_save_data(data: Dictionary) -> void:
	backpack_id = str(data.get("backpack", ""))
	if not LootLib.is_backpack(backpack_id):
		backpack_id = ""
	_pockets = null
	_backpack = null
	_loot_left = {}
	_loot_overflow = 0
	loot_sync(true)
	var p: Dictionary = data.get("pockets", {})
	if not p.is_empty():
		_pockets.apply_layout(p)
	var b: Dictionary = data.get("pack", {})
	if not b.is_empty() and _backpack.cols > 0:
		_backpack.apply_layout(b)
	var ls := get_tree().get_first_node_in_group("loot_system")
	if ls != null and ls.has_method("load_save_data"):
		ls.call("load_save_data", data.get("containers", {}))


func get_events_save_data() -> Dictionary:
	var es := get_tree().get_first_node_in_group("random_event_system")
	if es != null and es.has_method("get_save_data"):
		return es.call("get_save_data")
	return {}


func apply_events_save_data(data: Dictionary) -> void:
	var es := get_tree().get_first_node_in_group("random_event_system")
	if es != null and es.has_method("load_save_data"):
		es.call("load_save_data", data)


## Phase 17: Flugschul-Fortschritt persistieren (bestandene Prüfungen).
func get_flight_school_save_data() -> Dictionary:
	var fs := get_tree().get_first_node_in_group("flight_school")
	if fs != null and fs.has_method("get_save_data"):
		return fs.call("get_save_data")
	return {}


func apply_flight_school_save_data(data: Dictionary) -> void:
	var fs := get_tree().get_first_node_in_group("flight_school")
	if fs != null and fs.has_method("load_save_data"):
		fs.call("load_save_data", data)


## Phase 18: Rennen (Bestzeit), Garage (Roster), Rettungsdienst (Statistik).
func get_phase18_save_data() -> Dictionary:
	var out := {"race": {}, "garage": {}, "medic": {}}
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("get_save_data"):
		out["race"] = race.call("get_save_data")
	var garage := get_tree().get_first_node_in_group("garage_system")
	if garage != null and garage.has_method("get_save_data"):
		out["garage"] = garage.call("get_save_data")
	var medic := get_tree().get_first_node_in_group("medic_service")
	if medic != null and medic.has_method("get_save_data"):
		out["medic"] = medic.call("get_save_data")
	return out


func apply_phase18_save_data(data: Dictionary) -> void:
	var race := get_tree().get_first_node_in_group("race_system")
	if race != null and race.has_method("load_save_data"):
		race.call("load_save_data", data.get("race", {}))
	var garage := get_tree().get_first_node_in_group("garage_system")
	if garage != null and garage.has_method("load_save_data"):
		garage.call("load_save_data", data.get("garage", {}))
	var medic := get_tree().get_first_node_in_group("medic_service")
	if medic != null and medic.has_method("load_save_data"):
		medic.call("load_save_data", data.get("medic", {}))


## Phase 19: Feuerwehr-Statistik (gelöschte Feuer, beste Stufe).
func get_phase19_save_data() -> Dictionary:
	var out := {"fire": {}}
	var fire := get_tree().get_first_node_in_group("fire_service")
	if fire != null and fire.has_method("get_save_data"):
		out["fire"] = fire.call("get_save_data")
	return out


func apply_phase19_save_data(data: Dictionary) -> void:
	var fire := get_tree().get_first_node_in_group("fire_service")
	if fire != null and fire.has_method("load_save_data"):
		fire.call("load_save_data", data.get("fire", {}))


## Phase 20: Parks (besuchte Parks + vereitelte Überfälle).
func get_phase20_save_data() -> Dictionary:
	var out := {"parks": {}}
	var parks := get_tree().get_first_node_in_group("park_system")
	if parks != null and parks.has_method("get_save_data"):
		out["parks"] = parks.call("get_save_data")
	return out


func apply_phase20_save_data(data: Dictionary) -> void:
	var parks := get_tree().get_first_node_in_group("park_system")
	if parks != null and parks.has_method("load_save_data"):
		parks.call("load_save_data", data.get("parks", {}))


## Phase 21: Nebenjobs (Vigilante/Taxi-Schicht) + Spieltag (Jahreszeiten).
## Renn-Serien persistieren bereits über den P18-Race-Block (get_save_data).
func get_phase21_save_data() -> Dictionary:
	var out := {"vigilante": {}, "taxi": {}, "day": 0}
	var vs := get_tree().get_first_node_in_group("vigilante_service")
	if vs != null and vs.has_method("get_save_data"):
		out["vigilante"] = vs.call("get_save_data")
	var tj := get_tree().get_first_node_in_group("taxi_job")
	if tj != null and tj.has_method("get_save_data"):
		out["taxi"] = tj.call("get_save_data")
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("get_day"):
		out["day"] = dn.call("get_day")
	return out


func apply_phase21_save_data(data: Dictionary) -> void:
	var vs := get_tree().get_first_node_in_group("vigilante_service")
	if vs != null and vs.has_method("load_save_data"):
		vs.call("load_save_data", data.get("vigilante", {}))
	var tj := get_tree().get_first_node_in_group("taxi_job")
	if tj != null and tj.has_method("load_save_data"):
		tj.call("load_save_data", data.get("taxi", {}))
	var dn := get_tree().get_first_node_in_group("day_night")
	if dn != null and dn.has_method("set_day"):
		dn.call("set_day", int(data.get("day", 0)))


## Phase 22: WarStock-Besitz (Panzer/bewaffnetes Boot) persistieren.
func get_phase22_save_data() -> Dictionary:
	var out := {"warstock": {}}
	var ws := get_tree().get_first_node_in_group("warstock")
	if ws != null and ws.has_method("get_save_data"):
		out["warstock"] = ws.call("get_save_data")
	return out


func apply_phase22_save_data(data: Dictionary) -> void:
	var ws := get_tree().get_first_node_in_group("warstock")
	if ws != null and ws.has_method("load_save_data"):
		ws.call("load_save_data", data.get("warstock", {}))


## Phase 23: Abschleppdienst-Statistik persistieren.
func get_phase23_save_data() -> Dictionary:
	var out := {"tow": {}}
	var ts := get_tree().get_first_node_in_group("tow_service")
	if ts != null and ts.has_method("get_save_data"):
		out["tow"] = ts.call("get_save_data")
	return out


func apply_phase23_save_data(data: Dictionary) -> void:
	var ts := get_tree().get_first_node_in_group("tow_service")
	if ts != null and ts.has_method("load_save_data"):
		ts.call("load_save_data", data.get("tow", {}))


## Phase 24: Kurier-Statistik + Heist-Fortschritt persistieren.
func get_phase24_save_data() -> Dictionary:
	var out := {"courier": {}, "heist": {}}
	var cs := get_tree().get_first_node_in_group("courier_service")
	if cs != null and cs.has_method("get_save_data"):
		out["courier"] = cs.call("get_save_data")
	var hs := get_tree().get_first_node_in_group("heist_service")
	if hs != null and hs.has_method("get_save_data"):
		out["heist"] = hs.call("get_save_data")
	return out


func apply_phase24_save_data(data: Dictionary) -> void:
	var cs := get_tree().get_first_node_in_group("courier_service")
	if cs != null and cs.has_method("load_save_data"):
		cs.call("load_save_data", data.get("courier", {}))
	var hs := get_tree().get_first_node_in_group("heist_service")
	if hs != null and hs.has_method("load_save_data"):
		hs.call("load_save_data", data.get("heist", {}))


## Phase 25: Speditions-Statistik persistieren. (Safehouse-Upgrades
## liegen im Property-Save, Drift-Upgrades in Game.vehicle_upgrades.)
func get_phase25_save_data() -> Dictionary:
	var out := {"trailer": {}}
	var ts := get_tree().get_first_node_in_group("trailer_service")
	if ts != null and ts.has_method("get_save_data"):
		out["trailer"] = ts.call("get_save_data")
	return out


func apply_phase25_save_data(data: Dictionary) -> void:
	var ts := get_tree().get_first_node_in_group("trailer_service")
	if ts != null and ts.has_method("load_save_data"):
		ts.call("load_save_data", data.get("trailer", {}))


## Phase 26: Boots-Speditions-Statistik persistieren. (Neon/Felgen
## liegen im vehicle_upgrades-Block, Innenraum am Besitz.)
func get_phase26_save_data() -> Dictionary:
	var out := {"boat_haul": {}}
	var bhs := get_tree().get_first_node_in_group("boat_haul_service")
	if bhs != null and bhs.has_method("get_save_data"):
		out["boat_haul"] = bhs.call("get_save_data")
	return out


func apply_phase26_save_data(data: Dictionary) -> void:
	var bhs := get_tree().get_first_node_in_group("boat_haul_service")
	if bhs != null and bhs.has_method("load_save_data"):
		bhs.call("load_save_data", data.get("boat_haul", {}))


## Phase 27: Verhaftungs-Statistik + Outfit persistieren. (Xenon/Kennzeichen
## liegen im vehicle_upgrades-Block, Kleiderschrank/TV am Besitz.)
var outfit_id: String = ""


func get_phase27_save_data() -> Dictionary:
	var out := {"arrest": {}, "outfit": outfit_id}
	var ars := get_tree().get_first_node_in_group("arrest_service")
	if ars != null and ars.has_method("get_save_data"):
		out["arrest"] = ars.call("get_save_data")
	return out


func apply_phase27_save_data(data: Dictionary) -> void:
	var ars := get_tree().get_first_node_in_group("arrest_service")
	if ars != null and ars.has_method("load_save_data"):
		ars.call("load_save_data", data.get("arrest", {}))
	set_outfit(str(data.get("outfit", "")))


## Phase 27: Outfit setzen + auf den Player-Rig anwenden (Kleiderschrank).
## Phase 70: dünner Adapter — Alt-Looks werden zu Sets mit gleichem Farbton,
## outfit_id ist danach die aktive Set-ID (z. B. „kiez", „business").
func set_outfit(id: String) -> void:
	var cs := get_tree().get_first_node_in_group("clothing_system")
	if cs != null and cs.has_method("apply_legacy"):
		cs.call("apply_legacy", id)
		outfit_id = str(cs.call("active_set"))
		return
	outfit_id = id
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p == null:
		return
	var body := p.get_body_mesh()
	if body != null and body.get_rig() != null:
		body.get_rig().apply_outfit(OutfitLib.material_for(id))


## Phase 28: Verwahrstelle persistieren (eingezogener Wagen-Snapshot).
## (Hydraulik liegt im vehicle_upgrades-Block, Deko am PropertySystem.)
func get_phase28_save_data() -> Dictionary:
	var out := {"impound": {}}
	var imp := get_tree().get_first_node_in_group("impound_service")
	if imp != null and imp.has_method("get_save_data"):
		out["impound"] = imp.call("get_save_data")
	return out


func apply_phase28_save_data(data: Dictionary) -> void:
	var imp := get_tree().get_first_node_in_group("impound_service")
	if imp != null and imp.has_method("load_save_data"):
		imp.call("load_save_data", data.get("impound", {}))


## Phase 29: Criminal-Profile + konfiszierte Waffe persistieren.
func get_phase29_save_data() -> Dictionary:
	var out := {"profile": {"points": profile_points, "irredeemable": profile_irredeemable}, "confiscation": {}}
	var cf := get_tree().get_first_node_in_group("confiscation_service")
	if cf != null and cf.has_method("get_save_data"):
		out["confiscation"] = cf.call("get_save_data")
	return out


func apply_phase29_save_data(data: Dictionary) -> void:
	var prof: Dictionary = data.get("profile", {})
	profile_points = float(prof.get("points", 0.0))
	profile_irredeemable = bool(prof.get("irredeemable", false))
	profile_changed.emit(profile_tier())   # HUD nach Load auffrischen
	var cf := get_tree().get_first_node_in_group("confiscation_service")
	if cf != null and cf.has_method("load_save_data"):
		cf.call("load_save_data", data.get("confiscation", {}))


## Phase 30: Bewährung persistieren (aktiv + Restzeit).
func get_phase30_save_data() -> Dictionary:
	return {"probation": {"active": probation_active, "remaining": probation_remaining}}


func apply_phase30_save_data(data: Dictionary) -> void:
	var prob: Dictionary = data.get("probation", {})
	probation_active = bool(prob.get("active", false))
	probation_remaining = float(prob.get("remaining", 0.0))
	probation_changed.emit(probation_active)   # HUD nach Load auffrischen


## Phase 31: Rüstung + Börse (Kurse/Portfolio) persistieren.
func get_phase31_save_data() -> Dictionary:
	var out := {"armor": armor, "stocks": {}}
	var ss := get_tree().get_first_node_in_group("stock_service")
	if ss != null and ss.has_method("get_save_data"):
		out["stocks"] = ss.call("get_save_data")
	return out


func apply_phase31_save_data(data: Dictionary) -> void:
	armor = clampf(float(data.get("armor", 0.0)), 0.0, AmmuLib.ARMOR_MAX)
	var ss := get_tree().get_first_node_in_group("stock_service")
	if ss != null and ss.has_method("load_save_data"):
		ss.call("load_save_data", data.get("stocks", {}))


## Phase 11: Gespeicherte Upgrades auf Personal-Wagen anwenden (vehicle_id).
func apply_vehicle_upgrades() -> void:
	for v in get_tree().get_nodes_in_group("vehicle"):
		var car := v as SandboxVehicle
		if car != null and car.vehicle_id != "" and vehicle_upgrades.has(car.vehicle_id):
			car.apply_upgrade_data(vehicle_upgrades[car.vehicle_id])


## Phase 10: GTA5-Gebiets-Popup unten rechts — erscheint beim Bezirkswechsel
## und blendet nach 5 s ab (wie die Straßennamen-Einblendung in GTA5).
func _update_district_label() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or _area_label == null:
		return
	var district := BerlinMap.district_name(player.global_position)
	if district == _last_district:
		return
	_last_district = district
	var lm := BerlinMap.nearest_landmark(player.global_position)
	var txt := district
	if not lm.is_empty() and lm["dist"] < 600.0:
		txt += "\n%s" % lm["name"]
	_area_label.text = txt
	_area_fade = 5.0
	_area_label.modulate.a = 1.0


## Phase 10: Waffen-/Munitions-Anzeige oben rechts (GTA5: Waffe + Ammo).
## Phase 13: Lungenkapazität + Boot-Zustand wandern in den Spielstand.
func get_water_save_data() -> Dictionary:
	var out := {"lung_capacity": 0.0, "charter": false, "boat": {}, "combat": {}}
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p != null:
		out["lung_capacity"] = p.lung_capacity
	out["charter"] = charter_license
	out["combat"] = get_combat_save_data()
	var bs := get_tree().get_first_node_in_group("boat_service")
	if bs != null and bs.has_method("get_save_data"):
		out["boat"] = bs.call("get_save_data")
	return out


func apply_water_save_data(data: Dictionary) -> void:
	charter_license = bool(data.get("charter", false))
	apply_combat_save_data(data.get("combat", {}))
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p != null:
		p.lung_capacity = clampf(float(data.get("lung_capacity", 0.0)), 0.0, 1.0)
	var bs := get_tree().get_first_node_in_group("boat_service")
	if bs != null and bs.has_method("load_save_data"):
		bs.call("load_save_data", data.get("boat", {}))


func get_weather_save_data() -> Dictionary:
	var weather := get_tree().get_first_node_in_group("weather_system")
	if weather != null and weather.has_method("get_save_data"):
		return weather.call("get_save_data")
	return {"weather": WeatherLib.CLEAR, "segment": 0}


func apply_weather_save_data(data: Dictionary) -> void:
	var weather := get_tree().get_first_node_in_group("weather_system")
	if weather != null and weather.has_method("load_save_data"):
		weather.call("load_save_data", data)


## Phase 14: Granaten + Ziel-Assist-Einstellung im Spielstand.
## Phase 15: Fallschirm, Immobilien und Flugzeug im Spielstand.
## Phase 17: Hubschrauber dazu (alter Stand ohne "heli" bleibt ladbar).
func get_air_save_data() -> Dictionary:
	var out := {"chute": {}, "property": {}, "plane": {}, "heli": {}}
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	var ch := p.get_parachute() if p != null else null
	if ch != null:
		out["chute"] = ch.get_save_data()
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("get_save_data"):
		out["property"] = ps.call("get_save_data")
	var af := get_tree().get_first_node_in_group("airfield")
	if af != null and af.has_method("get_save_data"):
		out["plane"] = af.call("get_save_data")
	if af != null and af.has_method("get_heli_save_data"):
		out["heli"] = af.call("get_heli_save_data")
	return out


func apply_air_save_data(data: Dictionary) -> void:
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	var ch := p.get_parachute() if p != null else null
	if ch != null:
		ch.load_save_data(data.get("chute", {}))
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("load_save_data"):
		ps.call("load_save_data", data.get("property", {}))
	var af := get_tree().get_first_node_in_group("airfield")
	if af != null and af.has_method("load_save_data"):
		af.call("load_save_data", data.get("plane", {}))
	if af != null and af.has_method("load_heli_save_data"):
		af.call("load_heli_save_data", data.get("heli", {}))


func get_combat_save_data() -> Dictionary:
	var out := {"aim_assist": aim_assist_strength, "grenades": {}}
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	var gs := p.get_grenades() if p != null else null
	if gs != null:
		out["grenades"] = gs.get_save_data()
	return out


func apply_combat_save_data(data: Dictionary) -> void:
	aim_assist_strength = clampi(int(data.get("aim_assist", 1)), 0, 2)
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p == null:
		return
	var gs := p.get_grenades()
	if gs != null:
		gs.load_save_data(data.get("grenades", {}))
	var assist := p.get_aim_assist()
	if assist != null:
		assist.strength = aim_assist_strength


## Phase 15: Luft-HUD — Höhe, Fahrt, Schirm, Landeprognose.
## Ein Label, nur in der Luft/im Flugzeug aktualisiert.
func _update_air_hud() -> void:
	if _air_label == null:
		return
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p == null:
		_air_label.text = ""
		return
	var plane := get_tree().get_first_node_in_group("plane") as SandboxPlane
	var heli := get_tree().get_first_node_in_group("heli") as SandboxHeli
	var text := ""
	if plane != null and plane.is_driven():
		text = "HÖHE %.0f m   FAHRT %.0f km/h   GAS %.0f %%   AoA %.1f°%s" % [
			plane.get_altitude(), plane.get_airspeed_kmh(), plane.get_throttle() * 100.0,
			rad_to_deg(plane.get_aoa()), "  STRÖMUNGSABRISS" if plane.is_stalled() else ""]
	elif heli != null and heli.is_driven():
		# Phase 17: Heli-HUD — Kollektiv statt Gas, Höhe über Grund dazu.
		text = "HÖHE %.0f m   FAHRT %.0f km/h   KOLLEKTIV %.0f %%   ÜBER GRUND %.0f m%s" % [
			heli.get_altitude(), heli.get_speed_kmh(), heli.get_collective() * 100.0,
			heli.get_height_above_ground(), "  SCHWEBEFLUG" if absf(heli.get_collective() - HeliLib.hover_collective()) < 0.05 else ""]
	else:
		var ch := p.get_parachute()
		if ch != null and ch.is_airborne():
			text = "HÖHE %.0f m   SINKEN %.1f m/s   SCHIRM %.0f %%" % [
				ch.get_height(), ch.get_peak_sink(), ch.open_fraction() * 100.0]
			if ch.has_prediction():
				var d := Vector2(ch.get_predicted_landing().x - p.global_position.x,
					ch.get_predicted_landing().z - p.global_position.z).length()
				text += "   LANDUNG in %.0f m" % d
		elif ch != null and ch.has_chute:
			text = "Fallschirm bereit — [F] in der Luft"
	_air_label.text = text


func _update_weapon_hud() -> void:
	if _weapon_label == null:
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	var ws := player.get_weapon_system() if player != null else null
	var w := ws.get_weapon() if ws != null else null
	if w == null:
		_weapon_label.text = ""
		return
	if w.is_manipulator:
		_weapon_label.text = "%s  ·  %d Zellen" % [w.display_name, w.current_ammo]
	else:
		_weapon_label.text = "%s  ·  %d / %d" % [w.display_name, w.current_ammo, w.get_magazine_size()]
		# Phase 82: zweite Waffe (links) mit anzeigen.
		var lw := ws.get_left_weapon() if ws != null else null
		if lw != null:
			_weapon_label.text = "R %d/%d  ·  L %d/%d" % [
				w.current_ammo, w.get_magazine_size(), lw.current_ammo, lw.get_magazine_size()]


## Phase 10: Pause-Statistiken (GTA5-Style: Geld/Aufträge/Gang/Zeit/Ort).
func _update_pause_stats() -> void:
	if _pause_stats == null:
		return
	var done := 0
	if has_node("/root/Missions"):
		done = get_node("/root/Missions").get_completed_count()
	var gang := 0
	var gs := get_tree().get_first_node_in_group("gang_system")
	if gs != null and gs.has_method("get_member_count"):
		gang = gs.call("get_member_count")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var ort := BerlinMap.district_name(player.global_position) if player != null else "—"
	var mins := int(playtime) / 60
	var secs := int(playtime) % 60
	_pause_stats.text = "Geld: € %d\nAufträge: %d / 6\nGang: %d / 3\nSpielzeit: %02d:%02d\nOrt: %s" % [money, done, gang, mins, secs, ort]


## Phase 10: GTA5-"Mission Passed"-Screen (Titel + Belohnung, blendet ab).
func show_mission_passed(title: String, reward: String) -> void:
	if _passed_layer == null:
		return
	_passed_title.text = "AUFTRAG ERLEDIGT"
	_passed_sub.text = "%s\n%s\nRESPEKT +" % [title, reward]
	_passed_layer.visible = true
	_passed_timer = 4.5
	_passed_root.modulate.a = 0.0
	Sound.play_mission_pass()   # Phase 42 (Audio): Erfolgs-Dreiklang


## Phase 45 (HL2-Grafik): Kino-Vignette — dunkle Ecken, 1 2D-Draw-Call.
## Laufzeit-Textur (radialer Gradient), kein Fremdasset, unter dem HUD.
func _build_vignette() -> void:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var dx := (float(x) / 255.0 - 0.5) * 2.0
			var dy := (float(y) / 255.0 - 0.5) * 2.0
			var d := sqrt(dx * dx + dy * dy)
			var a := smoothstep(0.62, 1.42, d) * 0.38
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	_vignette_layer = CanvasLayer.new()
	_vignette_layer.name = "VignetteLayer"
	_vignette_layer.layer = 9
	add_child(_vignette_layer)
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(img)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_layer.add_child(rect)
	_vignette_rect = rect
	# Phase 69 (Rausch): Tönung — ein ColorRect wie _water_tint, nur bei
	# Rausch sichtbar (kein Draw Call im Normalzustand).
	_fx_tint = ColorRect.new()
	_fx_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_tint.color = Color(0.0, 0.0, 0.0, 0.0)
	_fx_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_tint.visible = false
	_vignette_layer.add_child(_fx_tint)
	# Phase 78: Filmkorn (LookFilter-Shader, kein Screen-Texture-Read).
	_grain_rect = ColorRect.new()
	_grain_rect.name = "GrainRect"
	_grain_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gmat := ShaderMaterial.new()
	gmat.shader = LookFilter.grain_shader()
	gmat.set_shader_parameter("grain", 0.0)
	_grain_rect.material = gmat
	_grain_rect.visible = false
	_vignette_layer.add_child(_grain_rect)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	# Phase 13: Unterwasser-Tönung — ein ColorRect, kein Post-Prozess.
	_water_tint = ColorRect.new()
	_water_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_water_tint.color = Color(0.05, 0.18, 0.28, 0.34)
	_water_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water_tint.visible = false
	_hud_layer.add_child(_water_tint)

	# Fadenkreuz: 4 kleine Linien, rein prozedural (kein Textur-Asset).
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.draw.connect(_draw_crosshair)
	_hud_layer.add_child(_crosshair)

	_hint_label = Label.new()
	# Phase 15: Luft-HUD oben Mitte (Höhe/Fahrt/Schirm/Landeprognose).
	_air_label = Label.new()
	_air_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_air_label.position = Vector2(-320, 14)
	_air_label.size = Vector2(640, 26)
	_air_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_air_label.add_theme_color_override("font_color", Color(0.8, 0.92, 1.0))
	_air_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_air_label.add_theme_constant_override("outline_size", 4)
	_air_label.add_theme_font_size_override("font_size", 16)
	_hud_layer.add_child(_air_label)
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.position = Vector2(-200, -90)
	_hint_label.size = Vector2(400, 30)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.add_theme_font_size_override("font_size", 18)
	_hud_layer.add_child(_hint_label)

	# RichTextLabel statt Label: BBCode-Farben für FPS/Draw-Call-Ampel.
	_perf_label = RichTextLabel.new()
	_perf_label.position = Vector2(12, 12)
	_perf_label.size = Vector2(760, 64)
	_perf_label.bbcode_enabled = true
	_perf_label.fit_content = true
	_perf_label.scroll_active = false
	_perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_perf_label.add_theme_color_override("default_color", Color(0.5, 1.0, 0.6))
	_perf_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_perf_label.add_theme_constant_override("outline_size", 3)
	_perf_label.add_theme_font_size_override("normal_font_size", 14)
	_perf_label.visible = false
	_hud_layer.add_child(_perf_label)

	# Wanted-Anzeige oben rechts (Sterne). Wird nur per Signal aktualisiert.
	_wanted_label = Label.new()
	_wanted_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_wanted_label.position = Vector2(-220, 14)
	_wanted_label.size = Vector2(208, 32)
	_wanted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wanted_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_wanted_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_wanted_label.add_theme_constant_override("outline_size", 4)
	_wanted_label.add_theme_font_size_override("font_size", 24)
	_wanted_label.visible = true   # GTA5: 5 Sterne immer sichtbar (inaktive grau).
	_hud_layer.add_child(_wanted_label)
	# Phase 74: Fahndungs-Statuszeile unter den Sternen (4 Hz).
	_heat_label = Label.new()
	_heat_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_heat_label.position = Vector2(-520, 46)
	_heat_label.size = Vector2(508, 24)
	_heat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_heat_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
	_heat_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_heat_label.add_theme_constant_override("outline_size", 3)
	_heat_label.add_theme_font_size_override("font_size", 14)
	_heat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_heat_label)
	# Phase 42 (CC0): Polizei-Abzeichen links neben den Sternen (GTA5-Look).
	var police := UIIcons.rect("police", 24.0)
	police.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	police.position = Vector2(-254, 17)
	_hud_layer.add_child(police)
	_on_wanted_changed(0)

	# Phase 9: Geld-Anzeige unter den Wanted-Sternen (nur per Signal aktualisiert).
	_money_label = Label.new()
	_money_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_money_label.position = Vector2(-220, 48)
	_money_label.size = Vector2(208, 28)
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
	_money_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_money_label.add_theme_constant_override("outline_size", 4)
	_money_label.add_theme_font_size_override("font_size", 20)
	_hud_layer.add_child(_money_label)

	# Phase 10: Waffen-/Munitions-HUD unter dem Geld (GTA5-Position).
	_weapon_label = Label.new()
	_weapon_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_weapon_label.position = Vector2(-300, 78)
	_weapon_label.size = Vector2(288, 26)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	_weapon_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_weapon_label.add_theme_constant_override("outline_size", 4)
	_weapon_label.add_theme_font_size_override("font_size", 16)
	_hud_layer.add_child(_weapon_label)

	# Phase 10: GTA5-Gebiets-Popup unten rechts (blendet bei Bezirkswechsel ein).
	_area_label = Label.new()
	_area_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_area_label.position = Vector2(-340, -110)
	_area_label.size = Vector2(320, 80)
	_area_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_area_label.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	_area_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_area_label.add_theme_constant_override("outline_size", 5)
	_area_label.add_theme_font_size_override("font_size", 26)
	_area_label.modulate.a = 0.0
	_hud_layer.add_child(_area_label)
	_district_label = _area_label   # Kompatibilität: _update_district_label nutzt es.

	# Steuerungs-Legende oben links unter dem Auftrags-HUD (Minimap ist unten links).
	_gameplay_controls_hint = Label.new()
	_gameplay_controls_hint.position = Vector2(12, 120)
	_gameplay_controls_hint.size = Vector2(1000, 62)
	_gameplay_controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gameplay_controls_hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7, 0.75))
	_gameplay_controls_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_gameplay_controls_hint.add_theme_constant_override("outline_size", 3)
	_gameplay_controls_hint.add_theme_font_size_override("font_size", 11)
	_update_gameplay_controls_hint()
	_hud_layer.add_child(_gameplay_controls_hint)

	_build_mission_passed()


func _draw_crosshair() -> void:
	var c := Vector2(0, 0)
	var col := Color(0.9, 0.9, 0.9, 0.8)
	var p := get_tree().get_first_node_in_group("player") as PlayerController
	if p != null:
		# Deckung: gelbes Fadenkreuz, beim Herauslehnen grün.
		var cv := p.get_cover()
		if cv != null and cv.is_in_cover():
			col = Color(0.35, 0.9, 0.45, 0.9) if cv.is_peeking() else Color(0.95, 0.78, 0.1, 0.9)
		# Ziel-Assist: roter Ring um das eingerastete Ziel.
		var aa := p.get_aim_assist()
		if aa != null and aa.has_target():
			_crosshair.draw_arc(c, 12.0, 0.0, TAU, 16, Color(0.9, 0.25, 0.2, 0.85), 1.5)
		var gs := p.get_grenades()
		if gs != null and gs.is_holding():
			_crosshair.draw_arc(c, 18.0, 0.0, TAU, 20, Color(0.95, 0.78, 0.1, 0.8), 1.5)
	_crosshair.draw_line(c + Vector2(-7, 0), c + Vector2(-3, 0), col, 1.5)
	_crosshair.draw_line(c + Vector2(3, 0), c + Vector2(7, 0), col, 1.5)
	_crosshair.draw_line(c + Vector2(0, -7), c + Vector2(0, -3), col, 1.5)
	_crosshair.draw_line(c + Vector2(0, 3), c + Vector2(0, 7), col, 1.5)


func _build_pause_menu() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.visible = false
	add_child(_pause_layer)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)

	# Phase 11: GTA5-Pause-Menü mit Tabs (Karte / Statistik / Einstellungen).
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-390, -300)
	panel.custom_minimum_size = Vector2(780, 600)
	_pause_layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "SPREE-SANDBOX — PAUSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	_pause_navigation_hint = Label.new()
	_pause_navigation_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_navigation_hint.add_theme_font_size_override("font_size", 12)
	_pause_navigation_hint.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
	box.add_child(_pause_navigation_hint)
	_update_pause_navigation_hint()

	_pause_tabs = TabContainer.new()
	_pause_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_pause_tabs)

	# Tab 1: Vollkarte.
	var map_tab := VBoxContainer.new()
	map_tab.name = "Karte"
	_pause_tabs.add_child(map_tab)
	_full_map = BerlinFullMap.new()
	_full_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_tab.add_child(_full_map)

	# Tab 2: Statistik.
	var stats_tab := VBoxContainer.new()
	stats_tab.name = "Statistik"
	_pause_tabs.add_child(stats_tab)
	_pause_stats = Label.new()
	_pause_stats.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	_pause_stats.add_theme_font_size_override("font_size", 16)
	stats_tab.add_child(_pause_stats)

	# Tab 3: Einstellungen (Maus-Sensitivität + Invert-Y, persistiert).
	var settings_scroll := ScrollContainer.new()
	settings_scroll.name = "Einstellungen"
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pause_tabs.add_child(settings_scroll)
	var set_tab := VBoxContainer.new()
	set_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_tab.add_theme_constant_override("separation", 10)
	settings_scroll.add_child(set_tab)
	var sens_label := Label.new()
	sens_label.text = "Maus-Sensitivität"
	set_tab.add_child(sens_label)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0005
	_sens_slider.max_value = 0.006
	_sens_slider.step = 0.0001
	_sens_slider.value = mouse_sensitivity
	_sens_slider.value_changed.connect(func(v: float) -> void: mouse_sensitivity = v)
	set_tab.add_child(_sens_slider)
	var controller_sens_label := Label.new()
	controller_sens_label.text = "Controller-Kameraempfindlichkeit"
	set_tab.add_child(controller_sens_label)
	_controller_sens_slider = HSlider.new()
	_controller_sens_slider.min_value = 0.25
	_controller_sens_slider.max_value = 3.0
	_controller_sens_slider.step = 0.05
	_controller_sens_slider.value = controller_sensitivity
	_controller_sens_slider.focus_mode = Control.FOCUS_ALL
	_controller_sens_slider.value_changed.connect(func(v: float) -> void: controller_sensitivity = v)
	set_tab.add_child(_controller_sens_slider)
	_invert_check = CheckBox.new()
	_invert_check.text = "Kamera-Y invertieren (Maus + Controller)"
	_invert_check.button_pressed = invert_y
	_invert_check.toggled.connect(func(on: bool) -> void: invert_y = on)
	set_tab.add_child(_invert_check)
	_insult_rebind_button = Button.new()
	_insult_rebind_button.focus_mode = Control.FOCUS_ALL
	_insult_rebind_button.pressed.connect(func() -> void:
		_awaiting_insult_rebind = true
		_insult_rebind_button.text = "Geste umbelegen: Taste drücken …"
		show_hint("Neue Taste für die Geste drücken (Esc bricht ab)", 3.0))
	set_tab.add_child(_insult_rebind_button)
	set_insult_keycode(insult_keycode)
	_gesture_subtitles_check = CheckBox.new()
	_gesture_subtitles_check.text = "Gesten- und NPC-Untertitel"
	_gesture_subtitles_check.button_pressed = gesture_subtitles_enabled
	_gesture_subtitles_check.toggled.connect(set_gesture_subtitles_enabled)
	set_tab.add_child(_gesture_subtitles_check)
	var voice_volume_label := Label.new()
	voice_volume_label.text = "Gesten-/NPC-Stimmenlautstärke (0 = stumm)"
	set_tab.add_child(voice_volume_label)
	_npc_voice_volume_slider = HSlider.new()
	_npc_voice_volume_slider.min_value = 0.0
	_npc_voice_volume_slider.max_value = 100.0
	_npc_voice_volume_slider.step = 5.0
	_npc_voice_volume_slider.focus_mode = Control.FOCUS_ALL
	_npc_voice_volume_slider.value = npc_voice_volume * 100.0
	_npc_voice_volume_slider.value_changed.connect(func(value: float) -> void:
		set_npc_voice_volume(value / 100.0))
	set_tab.add_child(_npc_voice_volume_slider)
	_build_controller_rebind_controls(set_tab)
	# Phase 14: Ziel-Assist-Stärke.
	var assist_label := Label.new()
	assist_label.text = "Ziel-Assist"
	set_tab.add_child(assist_label)
	var assist_opt := OptionButton.new()
	for s in 3:
		assist_opt.add_item(AimAssist.strength_name(s), s)
	assist_opt.select(aim_assist_strength)
	assist_opt.item_selected.connect(func(idx: int) -> void:
		aim_assist_strength = idx
		var p := get_tree().get_first_node_in_group("player") as PlayerController
		var aa := p.get_aim_assist() if p != null else null
		if aa != null:
			aa.strength = idx)
	set_tab.add_child(assist_opt)
	var hint := Label.new()
	hint.text = "Einstellungen werden im Spielstand gespeichert (F5/Autosave)."
	hint.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	hint.add_theme_font_size_override("font_size", 12)
	set_tab.add_child(hint)

	# Phase 42: Tab-Icons (CC0, UIIcons) — Karte/Statistik; Einstellungen
	# hat im Motivset keine passende Ikonographie (kein Zahnrad) und bleibt Text.
	var _tab_icon_map := UIIcons.tex("goto")
	if _tab_icon_map != null:
		_pause_tabs.set_tab_icon(0, _tab_icon_map)
	var _tab_icon_stat := UIIcons.tex("progress")
	if _tab_icon_stat != null:
		_pause_tabs.set_tab_icon(1, _tab_icon_stat)

	# Tab 4: Grafik (Phase 78) — Presets, Einzelwerte, einheitlicher Farbfilter.
	_gfx_menu = GraphicsMenu.new()
	_gfx_menu.name = "Grafik"
	_pause_tabs.add_child(_gfx_menu)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	_pause_resume = Button.new()
	_pause_resume.text = "Weiter"
	_pause_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_resume.pressed.connect(func() -> void: set_paused(false))
	buttons.add_child(_pause_resume)
	var quit := Button.new()
	quit.text = "Beenden"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(quit)


func _update_perf_label() -> void:
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var draw_calls := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var tris := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var vram := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / 1048576.0
	var ram := float(OS.get_static_memory_usage()) / 1048576.0
	var bodies := int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	var fps_col := "00ff66" if fps >= 58.0 else ("ffcc00" if fps >= 45.0 else "ff3333")
	var dc_col := "00ff66" if draw_calls <= 500 else "ff3333"
	var gore_info := ""
	if has_node("/root/Gore"):
		gore_info = get_node("/root/Gore").get_perf_line()
	_perf_label.text = "[color=#%s]FPS %d[/color]  |  Draw Calls [color=#%s]%d[/color]/500  |  Tris %d\nVRAM %.1f MB  |  RAM %.0f MB / 3500  |  Aktive Physik-Bodies %d%s" % [fps_col, fps, dc_col, draw_calls, tris, vram, ram, bodies, gore_info]

# ------------------------------------------------------------
# Phase 74: Immobilien als Verstecke — Stash + Fahndung
# ------------------------------------------------------------

func get_phase74_save_data() -> Dictionary:
	var stash: Dictionary = {}
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("get_stash_data"):
		stash = ps.call("get_stash_data")
	var heat: Dictionary = {}
	var hs := get_tree().get_first_node_in_group("heat_service")
	if hs != null and hs.has_method("get_save_data"):
		heat = hs.call("get_save_data")
	return {"stash": stash, "heat": heat}


func apply_phase74_save_data(data: Dictionary) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var ps := get_tree().get_first_node_in_group("property_system")
	if ps != null and ps.has_method("load_stash_data"):
		ps.call("load_stash_data", data.get("stash", {}))
	var hs := get_tree().get_first_node_in_group("heat_service")
	if hs != null and hs.has_method("load_save_data"):
		hs.call("load_save_data", data.get("heat", {}))


# ------------------------------------------------------------
# Phase 75: Nahkampf + Schusswaffen-Meldung
# ------------------------------------------------------------

## Verbleibende Treffer eines Nahkampfmittels (−1 = unendlich, 0 = nicht da).
func melee_uses(id: String) -> int:
	if id == MeleeLib.FISTS:
		return -1
	return int(melee_owned.get(id, 0))


## Nahkampfmittel aufnehmen (volle Haltbarkeit, wenn uses < 0).
func melee_add(id: String, uses: int = -1) -> bool:
	var m := MeleeLib.by_id(id)
	if m.is_empty() or id == MeleeLib.FISTS:
		return false
	melee_owned[id] = int(m["durability"]) if uses < 0 else uses
	return true


## Ein Hieb: true = noch brauchbar, false = zerbrochen (oder Fäuste).
func melee_use(id: String) -> bool:
	if id == MeleeLib.FISTS:
		return true
	var left := MeleeLib.uses_after(id, int(melee_owned.get(id, 0)))
	if left <= 0:
		melee_owned.erase(id)
		if melee_equipped == id:
			melee_equipped = MeleeLib.FISTS
		return false
	melee_owned[id] = left
	return true


## Schuss mit Zeugen: erster Schuss einer Episode +12 Heat, jeder weitere +2
## (zusammen höchstens +20). Die Meldung läuft GUN_ALERT_TIME Sekunden und
## hält die Fahndung in dieser Zeit mindestens auf 2★.
func report_gunshot(pos: Vector3) -> void:
	var first := gun_alert_s <= 0.0
	if first:
		_gun_alert_heat = 0.0
	gun_alert_s = GUN_ALERT_TIME
	var seen := false
	var hs := get_tree().get_first_node_in_group("heat_service")
	if hs != null and hs.has_method("witnesses"):
		var w: Vector2i = hs.call("witnesses", pos)
		seen = w.x >= 1 or w.y >= 1
	if not seen:
		return
	tutorial_hint("gun")
	var add := minf(GUN_ALERT_FIRST if first else GUN_ALERT_NEXT, GUN_ALERT_MAX - _gun_alert_heat)
	if add <= 0.0:
		return
	_gun_alert_heat += add
	add_crime(add)


func get_phase75_save_data() -> Dictionary:
	return {"melee_owned": melee_owned.duplicate(), "melee_equipped": melee_equipped}


func apply_phase75_save_data(data: Dictionary) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	melee_owned = {}
	var raw: Variant = data.get("melee_owned", {})
	if raw is Dictionary:
		for id in (raw as Dictionary).keys():
			if MeleeLib.is_melee(str(id)) and str(id) != MeleeLib.FISTS:
				melee_owned[str(id)] = int(raw[id])
	var eq := str(data.get("melee_equipped", MeleeLib.FISTS))
	melee_equipped = eq if MeleeLib.is_melee(eq) and melee_uses(eq) != 0 else MeleeLib.FISTS
	gun_alert_s = 0.0
	_gun_alert_heat = 0.0


# ------------------------------------------------------------
# Phase 76: Integration — Hinweise, Kartenmarker, Kiez-Konflikt
# ------------------------------------------------------------

func get_phase76_save_data() -> Dictionary:
	var conflict: Dictionary = {}
	var kc := get_tree().get_first_node_in_group("kiez_conflict")
	if kc != null and kc.has_method("get_save_data"):
		conflict = kc.call("get_save_data")
	return {"tutorial": tutorial_seen.duplicate(), "discovered": discovered.duplicate(), "conflict": conflict}


func apply_phase76_save_data(data: Dictionary) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	tutorial_seen = {}
	var t: Variant = data.get("tutorial", {})
	if t is Dictionary:
		for id in (t as Dictionary).keys():
			if TUTORIAL.has(str(id)):
				tutorial_seen[str(id)] = true
	discovered = {}
	var d: Variant = data.get("discovered", {})
	if d is Dictionary:
		var known := {}
		for p in BerlinPOI.CATALOG:
			known[str(p["id"])] = true
		for id in (d as Dictionary).keys():
			if known.has(str(id)):
				discovered[str(id)] = true
	var c: Variant = data.get("conflict", {})
	var kc := get_tree().get_first_node_in_group("kiez_conflict")
	if c is Dictionary and kc != null and kc.has_method("load_save_data"):
		kc.call("load_save_data", c)
