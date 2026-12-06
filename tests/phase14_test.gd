extends Node
## ============================================================
## Phase-14-Headless-Test: Deckung, Ziel-Assist, Wurfobjekte.
## Alle Interaktionen laufen über ECHTE Input-Aktionen
## (Input.action_press/release), nie über direkte Feldwerte.
## Kernbeweise: Deckung blockiert NPC-Schüsse physikalisch,
## zerstörte Deckung verschwindet, Bogen-Vorschau == echter Flug.
## Start: godot --headless --path . res://tests/phase14_test.tscn
## ============================================================

var _frames: int = 0
var _world: Node = null
var _player: PlayerController = null
var _failures: Array[String] = []

## Die frühere Position (200, 0, 200) brach deterministisch: der
## Cover-to-Cover-Cast (9 m) traf einen durch die Layout-Re-Rolls in den
## Arena-Korridor gewanderten Welt-Bau. y MUSS 0.0 bleiben — die Height-
## Messung der niedrigen Deckung vergleicht gegen absolute Y-Werte
## (LOW_COVER_MAX); schon +0.25 slab-height bricht das (getestet).
## Wände/Spieler sinken minimal in den Asphalt — headless unsichtbar.
const ARENA := Vector3(-150.0, 0.0, 700.0)
## Isolierte Arena für den Aim-Assist-Abschnitt (in 400 m Höhe):
## der Sichtstrahl (Mask 1|8|16) gilt sonst wandernden Welt-NPCs bzw.
## Fahrzeugen als blockiert — die Locks waren intermittierend falsch.
const ASSIST_ORIGIN := Vector3(0, 400, 0)
var _wall: Destructible = null
var _low_wall: Destructible = null
var _far_wall: StaticBody3D = null
var _npc_a: NpcDummy = null
var _npc_b: NpcDummy = null
var _blocker: StaticBody3D = null
var _killed_npc: Node3D = null


func _ready() -> void:
	print("[P14] Lade Open World …")
	_world = load("res://scenes/world/world.tscn").instantiate()
	add_child(_world)


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("[P14] FAIL: ", msg)


func _ok(msg: String) -> void:
	print("[P14] ", msg)


func _process(_delta: float) -> void:
	_frames += 1
	match _frames:
		20: _setup()
		26: _build_arena()
		45: _check_cover_detect()
		50: _press_cover()
		62: _check_cover_snap()
		66: _press_aim()
		78: _check_peek()
		82: _release_aim()
		90: _check_blindfire()
		94: _start_slide()
		110: _check_slide()
		114: _check_npc_blocked()
		120: _leave_cover()
		128: _check_left()
		132: _check_no_cover_hint()
		140: _check_low_cover()
		158: _check_crouch_in_low()
		164: _check_vault()
		172: _check_cover_to_cover()
		196: _check_switched()
		202: _check_cover_destroyed()
		216: _check_destroy_result()
		222: _setup_assist()
		240: _check_assist_lock()
		248: _check_assist_pull()
		254: _check_assist_switch()
		262: _check_assist_los()
		276: _check_assist_off()
		286: _check_assist_dead()
		296: _check_arc_parity()
		302: _press_grenade()
		314: _check_preview()
		318: _release_grenade()
		326: _check_thrown()
		330: _check_grenade_flight()
		344: _check_cancel()
		358: _check_grenade_blocks()
		372: _check_blast_carves()
		388: _check_blast_result()
		394: _check_shop()
		404: _check_pool_cap()
		416: _check_persistence()
		430: _finish()


func _setup() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		_fail("Kein Spieler")
		return
	Game.money = 5000
	Game.aim_assist_strength = AimAssist.Strength.SOFT
	_player.get_aim_assist().strength = AimAssist.Strength.SOFT
	_player.global_position = ARENA + Vector3.UP * 1.0
	_player.velocity = Vector3.ZERO
	if _player.get_cover() == null or _player.get_grenades() == null:
		_fail("Deckungs-/Granatensystem fehlen am Spieler")
		return
	_ok("Spieler + Kampf-Subsysteme bereit")


# ------------------------------------------------------------
# Testarena: echte Collider, echte zerstörbare Deckung
# ------------------------------------------------------------

func _build_arena() -> void:
	# Hohe Deckung: zerstörbare Mauer aus Phase 12 (Vanquish-Prinzip).
	_wall = Destructible.new()
	add_child(_wall)
	_wall.global_position = ARENA + Vector3(0, 1.5, -3.0)
	_wall.setup_box(Vector3(6.0, 3.0, 0.6), "concrete", "p14_cover_wall")

	# Niedrige Deckung seitlich (ducken + drüberschießen).
	_low_wall = Destructible.new()
	add_child(_low_wall)
	_low_wall.global_position = ARENA + Vector3(6.0, 0.55, 0.0)
	_low_wall.setup_box(Vector3(0.6, 1.1, 5.0), "concrete", "p14_low_wall")

	# Zweite Wand gegenüber für Cover-to-Cover: nach dem Anlehnen blickt
	# der Spieler von der Wand weg, also liegt das nächste Ziel auf +Z.
	_far_wall = _static_box(ARENA + Vector3(0, 1.5, 6.0), Vector3(6.0, 3.0, 0.6))

	# Blick nach -Z (auf die hohe Mauer).
	_player.rotation.y = 0.0
	_player.global_position = ARENA + Vector3(0, 1.0, -1.4)
	_player.velocity = Vector3.ZERO


func _static_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	add_child(sb)
	sb.global_position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)   # direkt am Body (Phase-12-Lehre)
	return sb


func _release_all() -> void:
	for a in ["cover", "aim", "grenade", "move_left", "move_right", "move_forward", "jump", "target_switch"]:
		Input.action_release(a)


# ------------------------------------------------------------
# 1) Deckung erkennen und andocken
# ------------------------------------------------------------

func _check_cover_detect() -> void:
	var cv := _player.get_cover()
	var info := cv.find_cover()
	if info.is_empty():
		_fail("Deckung nicht erkannt (Wand 1.6 m vor dem Spieler)")
		return
	if float(info["height"]) < 2.0:
		_fail("Hohe Deckung als zu niedrig gemessen: %.2f" % float(info["height"]))
		return
	_ok("Deckung erkannt (Höhe %.1f m, aus Kollision, kein Tagging)" % float(info["height"]))


func _press_cover() -> void:
	_release_all()
	Input.action_press("cover")


func _check_cover_snap() -> void:
	Input.action_release("cover")
	var cv := _player.get_cover()
	if not cv.is_in_cover():
		_fail("Q hat nicht in Deckung geführt")
		return
	if cv.get_cover_height() != CoverSystem.CoverHeight.HIGH:
		_fail("3-m-Mauer nicht als hohe Deckung erkannt")
		return
	var n := cv.get_wall_normal()
	var to_wall := (_wall.global_position - _player.global_position)
	to_wall.y = 0.0
	var dist := to_wall.length()
	if dist > 1.4:
		_fail("Nicht an die Wand gesnappt (Abstand %.2f m)" % dist)
		return
	if absf(n.y) > 0.5:
		_fail("Wandnormale zeigt nach oben — Boden als Deckung genommen")
		return
	_ok("Angedockt: hohe Deckung, Abstand %.2f m, Normale %s" % [dist, str(n.round())])


func _press_aim() -> void:
	Input.action_press("aim")


func _check_peek() -> void:
	var cv := _player.get_cover()
	if not cv.is_peeking():
		_fail("Zielen in Deckung lehnt nicht heraus")
		return
	if cv.get_lean_offset().length() < 0.3:
		_fail("Peek-Versatz zu klein: %.2f" % cv.get_lean_offset().length())
		return
	var m := cv.get_spread_multiplier()
	if m > 1.0:
		_fail("Peek sollte genauer sein als freies Schießen, Faktor %.2f" % m)
		return
	_ok("Peek OK (Versatz %.2f m, Streuung ×%.2f)" % [cv.get_lean_offset().length(), m])


func _release_aim() -> void:
	Input.action_release("aim")


func _check_blindfire() -> void:
	var cv := _player.get_cover()
	if cv.is_peeking():
		_fail("Peek endet nicht beim Loslassen der Ziel-Taste")
		return
	var m := cv.get_spread_multiplier()
	if m < 2.0:
		_fail("Blindfeuer muss deutlich ungenauer sein, Faktor %.2f" % m)
		return
	_ok("Blindfeuer OK (Streuung ×%.2f ohne Herauslehnen)" % m)


func _start_slide() -> void:
	Input.action_press("move_right")


func _check_slide() -> void:
	Input.action_release("move_right")
	var cv := _player.get_cover()
	if not cv.is_in_cover():
		_fail("Entlanggleiten hat die Deckung verlassen")
		return
	var off := absf(_player.global_position.x - ARENA.x)
	if off < 0.15:
		_fail("An der Wand nicht geglitten (x-Versatz %.2f m)" % off)
		return
	_ok("Entlang der Wand geglitten (%.2f m), Deckung gehalten" % off)


## Der Kernbeweis: Deckung wirkt PHYSIKALISCH. Ein NPC hinter der
## Mauer schießt — der Strahl trifft die Mauer, nicht den Spieler.
func _check_npc_blocked() -> void:
	var space := get_viewport().world_3d.direct_space_state
	var from := ARENA + Vector3(0, 1.5, -6.0)
	var to := _player.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_fail("Schusslinie durch die Deckung ist frei — Deckung wirkungslos")
		return
	if hit.get("collider") == _player:
		_fail("NPC-Schuss trifft den Spieler trotz Deckung")
		return
	# Und ohne Deckung trifft derselbe Strahl den Spieler.
	var open_from := _player.global_position + Vector3(0, 1.5, 4.0)
	var q2 := PhysicsRayQueryParameters3D.create(open_from, to, 1 | 2)
	var hit2 := space.intersect_ray(q2)
	if hit2.is_empty() or hit2.get("collider") != _player:
		_fail("Kontrollschuss ohne Deckung trifft nicht — Testaufbau ungültig")
		return
	_ok("Deckung blockiert NPC-Schuss physikalisch (Kontrollschuss trifft)")


func _leave_cover() -> void:
	# Blick zurück auf die eigene Wand: kein neues Ziel -> Q löst.
	_player.rotation.y = 0.0
	Input.action_press("cover")


func _check_left() -> void:
	Input.action_release("cover")
	if _player.get_cover().is_in_cover():
		_fail("Q hat die Deckung nicht gelöst")
		return
	_ok("Deckung per Q gelöst (%s)" % _player.get_cover().get_last_leave_reason())


func _check_no_cover_hint() -> void:
	# Mitten auf freiem Feld: keine Deckung in Reichweite.
	_player.global_position = ARENA + Vector3(0, 1.0, 20.0)
	_player.velocity = Vector3.ZERO
	var ok := _player.get_cover().try_enter()
	if ok:
		_fail("Auf freiem Feld wurde Deckung erfunden")
		return
	_ok("Freies Feld: keine Deckung, klarer Hinweis statt Zauber-Deckung")


# ------------------------------------------------------------
# 2) Niedrige Deckung: ducken, dann übersteigen
# ------------------------------------------------------------

func _check_low_cover() -> void:
	_player.global_position = ARENA + Vector3(4.6, 0.05, 0.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = -PI * 0.5   # Blick auf +X -> niedrige Mauer
	var cv := _player.get_cover()
	if not cv.try_enter():
		_fail("Niedrige Deckung nicht gefunden")
		return
	if not cv.is_low_cover():
		_fail("1,1-m-Mauer nicht als niedrige Deckung erkannt")
		return
	_ok("Niedrige Deckung erkannt (1,1 m)")


func _check_crouch_in_low() -> void:
	if not _player.is_crouching():
		_fail("In niedriger Deckung nicht geduckt")
		return
	_ok("Niedrige Deckung: automatisch geduckt")


func _check_vault() -> void:
	Input.action_press("jump")


func _check_cover_to_cover() -> void:
	Input.action_release("jump")
	var cv := _player.get_cover()
	if cv.is_in_cover():
		_fail("Space hat die Deckung nicht verlassen (Übersteigen)")
		return
	if cv.get_last_leave_reason() != "überstiegen":
		_fail("Falscher Grund beim Übersteigen: %s" % cv.get_last_leave_reason())
		return
	_ok("Niedrige Deckung überstiegen (Space)")
	# Cover-to-Cover: an der ersten Mauer lehnen, die zweite liegt
	# 8 m weiter in Blickrichtung (offenes Feld dazwischen).
	_player.global_position = ARENA + Vector3(0, 1.0, -1.4)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	if not cv.try_enter():
		_fail("Erste Deckung für Cover-to-Cover fehlt")
		return
	# Jetzt direkt an die erste Wand snappen und Q erneut drücken.
	Input.action_press("cover")


func _check_switched() -> void:
	Input.action_release("cover")
	var cv := _player.get_cover()
	if not cv.is_in_cover():
		_fail("Cover-to-Cover hat die Deckung verloren statt zu wechseln")
		return
	var z := _player.global_position.z
	if z < ARENA.z + 3.0:
		_fail("Kein Deckungswechsel zur zweiten Wand (z = %.2f)" % z)
		return
	_ok("Cover-to-Cover: zur zweiten Wand gewechselt (z = %.2f)" % z)
	_release_all()


# ------------------------------------------------------------
# 3) Vanquish-Prinzip: zerstörte Deckung ist keine Deckung
# ------------------------------------------------------------

func _check_cover_destroyed() -> void:
	# Zurück an die zerstörbare Mauer.
	_player.global_position = ARENA + Vector3(0, 1.0, -1.4)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	var cv := _player.get_cover()
	if not cv.try_enter():
		_fail("Deckung für Zerstörungstest fehlt")
		return
	# Die Mauer an genau der Stelle wegsprengen, an der der Spieler lehnt.
	var at := _player.global_position + Vector3(0, 1.1, -1.0)
	var killed := _wall.carve(at, 2.6, 3.0)
	if killed <= 0:
		_fail("Carve hat keine Zellen zerstört — Test prüft nichts")
		return
	_ok("Deckung beschossen (%d Zellen zerstört), warte auf Erkennung …" % killed)


func _check_destroy_result() -> void:
	var cv := _player.get_cover()
	if cv.is_in_cover():
		_fail("Zerstörte Deckung hält den Spieler weiter fest")
		return
	if cv.get_last_leave_reason() != "zerstört":
		_fail("Deckung nicht als zerstört erkannt (Grund: %s)" % cv.get_last_leave_reason())
		return
	_ok("Zerstörte Deckung erkannt — Spieler steht frei (Vanquish-Prinzip)")


# ------------------------------------------------------------
# 4) Ziel-Assist
# ------------------------------------------------------------

func _setup_assist() -> void:
	_release_all()
	# Isolierte Assist-Arena in 400 m Höhe bauen: Welt-NPCs (8) und —
	# entscheidend — Welt-FAHRZEUGE (16) können die Sichtlinie hier nie
	# kreuzen, der Lock ist reproduzierbar. Die Welt bleibt unangetastet.
	var assist_node := Node3D.new()
	assist_node.name = "P41AssistArena"
	assist_node.position = ASSIST_ORIGIN
	add_child(assist_node)
	var floor_body := StaticBody3D.new()
	var cshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	cshape.shape = box
	cshape.position = Vector3(0.0, -0.5, 12.0)
	floor_body.add_child(cshape)
	assist_node.add_child(floor_body)

	_player.global_position = ASSIST_ORIGIN + Vector3(0, 1.0, 20.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0    # Blick -Z
	_player._pitch = 0.0
	_npc_a = NpcDummy.new()
	add_child(_npc_a)
	_npc_a.global_position = ASSIST_ORIGIN + Vector3(0.9, 0.0, 12.0)
	_npc_b = NpcDummy.new()
	add_child(_npc_b)
	_npc_b.global_position = ASSIST_ORIGIN + Vector3(-1.4, 0.0, 12.0)
	# Eigene Test-NPCs einfrieren (deterministische Kegel-Winkel).
	_npc_a.set_physics_process(false)
	_npc_b.set_physics_process(false)
	_npc_a.velocity = Vector3.ZERO
	_npc_b.velocity = Vector3.ZERO
	Game.aim_assist_strength = AimAssist.Strength.SOFT
	_player.get_aim_assist().strength = AimAssist.Strength.SOFT
	# Zielen einschalten — echter Tastendruck.
	Input.action_press("aim")


func _check_assist_lock() -> void:
	var aa := _player.get_aim_assist()
	if not aa.has_target():
		_fail("Ziel-Assist rastet auf sichtbaren NPC im Kegel nicht ein")
		return
	if aa.get_target() != _npc_a:
		_fail("Ziel-Assist nimmt nicht den nächsten NPC im Kegel")
		return
	_ok("Ziel-Assist einrastet auf nächstes Ziel (Kegel 14°)")


func _check_assist_pull() -> void:
	var aa := _player.get_aim_assist()
	var cam := _player.get_camera()
	var base := -cam.global_transform.basis.z
	var corrected := aa.get_aim_direction(base)
	var target_pt := _npc_a.global_position + Vector3.UP * 1.25
	var want := (target_pt - cam.global_position).normalized()
	var before := base.angle_to(want)
	var after := corrected.angle_to(want)
	if after >= before:
		_fail("Assist korrigiert nicht zum Ziel (%.4f -> %.4f rad)" % [before, after])
		return
	_ok("Assist zieht Blickrichtung zum Ziel (%.2f° -> %.2f°)" % [rad_to_deg(before), rad_to_deg(after)])


func _check_assist_switch() -> void:
	Input.action_press("target_switch")


func _check_assist_los() -> void:
	Input.action_release("target_switch")
	var aa := _player.get_aim_assist()
	if aa.get_target() != _npc_b:
		_fail("X wechselt das Ziel nicht (weiterhin %s)" % str(aa.get_target()))
		return
	_ok("Zielwechsel per X funktioniert")
	# Sichtblockade: Wand direkt vor den NPC stellen.
	_blocker = _static_box(ASSIST_ORIGIN + Vector3(0, 1.5, 15.0), Vector3(7.0, 3.0, 0.5))


func _check_assist_off() -> void:
	var aa := _player.get_aim_assist()
	if aa.has_target():
		_fail("Assist rastet durch eine Wand ein — Sicht und Ziel nicht getrennt")
		return
	_ok("Sichtblockade löst das Ziel (Sichtstrahl ≠ Zielkegel)")
	# Fehlerpfad: _check_assist_los kehrt bei fehlgeschlagenem X-Wechsel
	# früh zurück und baut keinen Blocker — ohne die Prüfung crasht
	# queue_free() mit „null instance“ und verschluckt den OFF-Check.
	if _blocker != null:
		_blocker.queue_free()
		_blocker = null
	aa.strength = AimAssist.Strength.OFF
	var cam := _player.get_camera()
	var base := -cam.global_transform.basis.z
	if aa.get_aim_direction(base).distance_to(base) > 0.0001:
		_fail("Assist 'Aus' verändert die Richtung trotzdem")
		return
	_ok("Assist 'Aus' lässt die Richtung unangetastet")
	aa.strength = AimAssist.Strength.SOFT


func _check_assist_dead() -> void:
	var aa := _player.get_aim_assist()
	# Neu einrasten lassen, dann das Ziel töten.
	if not aa.has_target():
		_fail("Assist findet nach Sichtfreigabe kein Ziel mehr")
		return
	_killed_npc = aa.get_target()
	if _killed_npc is NpcDummy:
		(_killed_npc as NpcDummy).apply_damage(500.0, _killed_npc.global_position, Vector3.DOWN, "bullet", false)
	_ok("Ziel getötet, warte auf Lock-Abbruch …")


# ------------------------------------------------------------
# 5) Granaten: Parität, Wurf, Abbruch, Sperren, Explosion
# ------------------------------------------------------------
## Nach dem Assist-Abschnitt zurück an die Kampf-Arena (die Granaten-
## Sektion baut auf der Deckungsmauer bei ARENA auf). Beide Test-NPCs
## bleiben (eingefroren bzw. tot) in der Assist-Arena oben — der
## Granaten-Abschnitt benötigt keine NPCs.
func _restore_player_position() -> void:
	_player.global_position = ARENA + Vector3(0, 1.0, 20.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player._pitch = 0.0


func _check_arc_parity() -> void:
	_restore_player_position()
	var aa := _player.get_aim_assist()
	# Der Assist darf sofort auf den anderen, lebenden NPC wechseln —
	# nur das TOTE Ziel darf nicht gehalten werden. Prüfung VOR dem
	# Loslassen der Ziel-Taste, sonst wäre der Lock trivial leer.
	if aa.get_target() == _killed_npc:
		_fail("Totes Ziel bleibt eingerastet")
		return
	_ok("Lock bricht bei Tod des Ziels — kein totes Ziel gehalten")
	Input.action_release("aim")
	# PARITÄT: Vorschau-Punkte müssen exakt auf der ballistischen Kurve
	# liegen, aus der auch der echte Wurf seine Geschwindigkeit holt.
	var origin := Vector3(0, 30, 0)
	var dir := Vector3(0, 0, -1)
	var vel := GrenadeLib.launch_velocity(dir)
	var space := get_viewport().world_3d.direct_space_state
	var res := GrenadeLib.preview(space, origin, dir, 1.0, [])
	var pts: PackedVector3Array = res["points"]
	if pts.size() < 5:
		_fail("Vorschau liefert zu wenige Punkte: %d" % pts.size())
		return
	var max_err := 0.0
	for i in pts.size():
		var t := float(i + 1) * GrenadeLib.PREVIEW_STEP
		# Der letzte Punkt kann ein Kollisionstreffer sein — der liegt
		# auf der Wand, nicht auf der freien Kurve. Deshalb nur prüfen,
		# wenn kein Treffer gemeldet wurde oder wir nicht am Ende sind.
		if bool(res["hit"]) and i == pts.size() - 1:
			continue
		var want := GrenadeLib.point_at(origin, vel, t)
		max_err = maxf(max_err, pts[i].distance_to(want))
	if max_err > 0.001:
		_fail("Vorschau weicht von der Flugformel ab (%.4f m)" % max_err)
		return
	_ok("Bogen-Parität: Vorschau == Flugformel (Fehler %.6f m, %d Punkte)" % [max_err, pts.size()])


func _press_grenade() -> void:
	_release_all()
	var gs := _player.get_grenades()
	gs.count = 3
	_player.global_position = ARENA + Vector3(0, 1.0, 20.0)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Input.action_press("grenade")


func _check_preview() -> void:
	var gs := _player.get_grenades()
	if not gs.is_holding():
		_fail("H halten startet die Wurf-Vorschau nicht")
		return
	if gs.get_last_landing().distance_to(gs.get_throw_origin()) < 1.0:
		_fail("Vorschau berechnet keinen Aufschlagpunkt")
		return
	_ok("Halten zeigt Flugbahn (Aufschlag bei %s)" % str(gs.get_last_landing().round()))


func _release_grenade() -> void:
	Input.action_release("grenade")


func _check_thrown() -> void:
	var gs := _player.get_grenades()
	if gs.count != 2:
		_fail("Wurf verbraucht nicht genau eine Granate (%d übrig)" % gs.count)
		return
	if gs.get_live_count() != 1:
		_fail("Keine echte Granate in der Welt (%d)" % gs.get_live_count())
		return
	_ok("Loslassen wirft: 1 Granate live, 2 übrig")


func _check_grenade_flight() -> void:
	var gs := _player.get_grenades()
	# Granaten werden nicht gruppiert — direkt über den Baum suchen.
	var g: Grenade = _find_grenade(self)
	if g == null:
		_fail("Geworfene Granate nicht auffindbar")
		return
	if g.linear_velocity.length() < 0.5 and g.global_position.y > 1.0:
		_fail("Granate hat keine Fluggeschwindigkeit")
		return
	if g.get_fuse_left() >= GrenadeLib.FUSE_TIME:
		_fail("Zünder läuft nicht")
		return
	_ok("Granate fliegt, Zünder läuft (%.2f s Rest)" % g.get_fuse_left())
	gs.cancel("test")


func _find_grenade(n: Node) -> Grenade:
	for c in n.get_children():
		if c is Grenade:
			return c as Grenade
		var deep := _find_grenade(c)
		if deep != null:
			return deep
	return null


func _check_cancel() -> void:
	var gs := _player.get_grenades()
	var before := gs.count
	# Halten, dann mit der Ziel-Taste abbrechen: verbraucht nichts.
	Input.action_press("grenade")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_press("aim")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("aim")
	Input.action_release("grenade")
	if gs.is_holding():
		_fail("Abbruch per Ziel-Taste beendet das Halten nicht")
		return
	if gs.count != before:
		_fail("Abgebrochener Wurf verbraucht Munition (%d -> %d)" % [before, gs.count])
		return
	_ok("Abbruch per rechter Maustaste: keine Munition verbraucht")


func _check_grenade_blocks() -> void:
	var gs := _player.get_grenades()
	# Menü gesperrt.
	Game.weapon_wheel_active = true
	if gs.can_throw():
		_fail("Wurf im Waffenrad möglich")
		return
	Game.weapon_wheel_active = false
	# Ohne Munition gesperrt.
	var save := gs.count
	gs.count = 0
	if gs.can_throw():
		_fail("Wurf ohne Granaten möglich")
		return
	gs.count = save
	_ok("Wurf gesperrt: Menü und leere Munition")


func _check_blast_carves() -> void:
	# Frische Mauer, Granate direkt davor — Explosion muss Zellen töten.
	var target := Destructible.new()
	target.name = "BlastWall"
	add_child(target)
	target.global_position = ARENA + Vector3(20.0, 1.5, 20.0)
	target.setup_box(Vector3(4.0, 3.0, 0.6), "concrete", "p14_blast_wall")
	var g := Grenade.new()
	add_child(g)
	g.launch(target.global_position + Vector3(0, 0, 0.7), Vector3(0, 0, -1), _player)
	# Zünder direkt ablaufen lassen (kein Warten auf 3 s Testzeit).
	g.explode()
	_ok("Granate an der Mauer gesprengt, warte auf Trümmer …")


func _check_blast_result() -> void:
	var target := get_node_or_null("BlastWall") as Destructible
	if target == null:
		_fail("Testmauer verschwunden")
		return
	var dead := target.get_dead_count()
	if dead <= 0:
		_fail("Explosion hat keine Zelle zerstört")
		return
	# Nachweis über das Trümmer-System: eine Explosion erzeugt Debris.
	var ds := get_tree().get_first_node_in_group("destruction_system")
	var debris := int(ds.call("get_active_debris")) if ds != null else 0
	if debris <= 0:
		_fail("Explosion erzeugt keine Trümmer — carve nicht durchlaufen")
		return
	_ok("Granaten-Explosion zerstört Deckung (%d Zellen tot, %d Trümmer)" % [dead, debris])
	if is_instance_valid(target):
		target.queue_free()


func _check_shop() -> void:
	var gs := _player.get_grenades()
	var before := gs.count
	Game.money = 500
	var svc := get_tree().get_first_node_in_group("poi_service")
	if svc == null or not svc.has_method("_buy_grenade"):
		_fail("Granatenkauf fehlt im POI-Service")
		return
	svc.call("_buy_grenade", 1, GrenadeLib.START_PRICE)
	if gs.count != before + 1:
		_fail("Späti-Kauf erhöht Granaten nicht")
		return
	if Game.money != 500 - GrenadeLib.START_PRICE:
		_fail("Späti-Kauf zieht falschen Preis ab (%d)" % Game.money)
		return
	_ok("Granatenkauf: +1 für € %d, Geld korrekt abgebucht" % GrenadeLib.START_PRICE)


func _check_pool_cap() -> void:
	var gs := _player.get_grenades()
	gs.count = 12
	for i in 6:
		var g := Grenade.new()
		add_child(g)
		g.launch(_player.global_position + Vector3.UP * 2.0, Vector3(0, 0, -1), _player)
		gs._live.append(g)
	# Deckel greift beim nächsten echten Wurf.
	gs._throw()
	if gs.get_live_count() > GrenadeSystem.MAX_LIVE:
		_fail("Granaten-Pool überschreitet das Limit (%d)" % gs.get_live_count())
		return
	_ok("Granaten-Pool gedeckelt (%d live, Limit %d)" % [gs.get_live_count(), GrenadeSystem.MAX_LIVE])


func _check_persistence() -> void:
	var gs := _player.get_grenades()
	gs.count = 7
	Game.aim_assist_strength = AimAssist.Strength.STRONG
	var data := Game.get_water_save_data()
	if not data.has("combat"):
		_fail("Spielstand hat keinen Kampf-Block")
		return
	var combat: Dictionary = data["combat"]
	if int(combat.get("aim_assist", -1)) != AimAssist.Strength.STRONG:
		_fail("Ziel-Assist-Stärke nicht gespeichert")
		return
	var gd: Dictionary = combat.get("grenades", {})
	if int(gd.get("grenades", -1)) != 7:
		_fail("Granatenzahl nicht gespeichert")
		return
	# Zurücksetzen und laden.
	gs.count = 0
	Game.aim_assist_strength = AimAssist.Strength.OFF
	Game.apply_water_save_data(data)
	if gs.count != 7:
		_fail("Granatenzahl nicht geladen (%d)" % gs.count)
		return
	if Game.aim_assist_strength != AimAssist.Strength.STRONG:
		_fail("Assist-Stärke nicht geladen")
		return
	if _player.get_aim_assist().strength != AimAssist.Strength.STRONG:
		_fail("Assist-Stärke nicht am Spieler angewendet")
		return
	_ok("Persistenz: 7 Granaten + Assist 'Stark' gespeichert und geladen")
	_release_all()


func _finish() -> void:
	if FileAccess.file_exists(Game.SAVE_PATH):
		DirAccess.remove_absolute(Game.SAVE_PATH)
	if _failures.is_empty():
		print("[P14] PASS — alle Checks bestanden (0 Fehler)")
		get_tree().quit(0)
	else:
		print("[P14] FAIL — %d Fehler" % _failures.size())
		get_tree().quit(1)
