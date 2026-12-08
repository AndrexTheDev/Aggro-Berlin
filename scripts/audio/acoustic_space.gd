class_name AcousticSpace
extends Area3D
## Lightweight audio/ listener volume for an authored closed room.
## Geometry and lifetime belong to the owning streamed world node.

const PLAYER_LAYER := 1 << 1
const ROOM_AREA_LAYER := 1 << 20

@export var reverb_amount := 0.28
@export var room_priority := 10


func configure(room_size: Vector3, send_amount: float = 0.28, room_priority: int = 10) -> void:
	name = "AcousticSpace"
	collision_layer = ROOM_AREA_LAYER
	collision_mask = PLAYER_LAYER
	monitoring = true
	monitorable = true
	audio_bus_override = true
	audio_bus_name = "InteriorSFX"
	reverb_bus_enabled = true
	reverb_bus_name = "InteriorReverb"
	reverb_bus_amount = clampf(send_amount, 0.0, 1.0)
	reverb_bus_uniformity = 0.8
	reverb_amount = reverb_bus_amount
	priority = room_priority
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(room_size.x, 0.1), maxf(room_size.y, 0.1), maxf(room_size.z, 0.1))
	var collision := CollisionShape3D.new()
	collision.name = "RoomVolume"
	collision.shape = shape
	add_child(collision)


func _ready() -> void:
	if has_node("/root/Sound"):
		Sound.register_acoustic_space(self)
