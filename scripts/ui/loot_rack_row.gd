class_name LootRackRow
extends HBoxContainer
## ============================================================
## LootRackRow — Waffenfach-Zeile im Beute-Menü (Phase 83)
## ------------------------------------------------------------
## Wird nur bei Quellen mit rack_info/rack_store/rack_take gezeigt
## (Kofferraum). „Waffe einlagern" legt die ausgerüstete Schusswaffe
## ins Fach, „Waffe entnehmen" holt die letzte Waffe zurück ins
## Waffenrad. Nach jeder Aktion meldet die Zeile `changed`.
## ============================================================

signal changed

var _source: Node = null
var _label: Label
var _store_btn: Button
var _take_btn: Button


func _init() -> void:
	add_theme_constant_override("separation", 8)
	visible = false
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	_label.custom_minimum_size = Vector2(260, 0)
	add_child(_label)
	_store_btn = Button.new()
	_store_btn.text = "Waffe einlagern"
	_store_btn.pressed.connect(_store)
	add_child(_store_btn)
	_take_btn = Button.new()
	_take_btn.text = "Waffe entnehmen"
	_take_btn.pressed.connect(_take)
	add_child(_take_btn)


## Quelle setzen (null oder ohne Waffenfach = Zeile ausblenden) und Anzeige auffrischen.
func refresh(source: Node) -> void:
	_source = source
	var has_rack := source != null and is_instance_valid(source) and source.has_method("rack_info")
	visible = has_rack
	if has_rack:
		_label.text = str(source.call("rack_info"))
		_store_btn.disabled = bool(source.call("rack_full"))
		_take_btn.disabled = bool(source.call("rack_empty"))


## Ausgerüstete Schusswaffe ins Waffenfach der Quelle legen.
func _store() -> void:
	if _source == null or not is_instance_valid(_source) or not _source.has_method("rack_store"):
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	var ws := player.get_weapon_system() if player != null else null
	var w := ws.get_weapon() if ws != null else null
	if w == null:
		Game.show_hint("Keine Schusswaffe ausgerüstet", 1.4)
		return
	if w.is_manipulator:
		Game.show_hint("Der Manipulator passt nicht ins Waffenfach", 1.4)
		return
	if not bool(_source.call("rack_store", w)):
		Game.show_hint("Waffenfach voll", 1.4)
		return
	Game.remove_weapon_from_locker(w.display_name)
	if ws.get_left_weapon() != null and ws.get_left_weapon().display_name == w.display_name:
		ws.set_left_weapon(null)
	ws.unequip()   # Fäuste
	changed.emit()


## Letzte Waffe aus dem Waffenfach der Quelle ins Waffenrad holen.
func _take() -> void:
	if _source == null or not is_instance_valid(_source) or not _source.has_method("rack_take"):
		return
	if Game.weapon_locker.size() >= 8:
		Game.show_hint("Waffenrad voll (8 Waffen)", 1.4)
		return
	var w: Variant = _source.call("rack_take")
	if w == null:
		Game.show_hint("Waffenfach leer", 1.4)
		return
	Game.store_weapon(w as WeaponResource)
	Game.show_hint("%s ins Waffenrad gelegt" % (w as WeaponResource).display_name, 1.4)
	changed.emit()
