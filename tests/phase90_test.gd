extends Node
## Phase 90 — procedural landmarks, deterministic placement, streamed static props.

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_check_feature_builders()
	_check_generation_and_binary_roundtrip()
	if _failures.is_empty():
		print("[P90] PASS — Ruinen, Wracks und Treehouse-Streaming/Determinismus grün")
	else:
		print("[P90] FAIL — %d Fehler: %s" % [_failures.size(), str(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(name: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures.append("%s: %s" % [name, detail])
		print("[P90] FAIL: ", name, " — ", detail)


func _check_feature_builders() -> void:
	for kind in [
		WorldFeatureFactory.RUIN, WorldFeatureFactory.WRECKED_CAR, WorldFeatureFactory.TREEHOUSE
	]:
		var feature := WorldFeatureFactory.build(kind, 9000 + kind)
		var mesh_count := 0
		var collider_count := 0
		if feature == null:
			_check("builder_%d" % kind, false, "Factory must build each requested feature type")
			continue
		for child in feature.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
				mesh_count += 1
			if child is CollisionShape3D and (child as CollisionShape3D).shape != null:
				collider_count += 1
		_check(
			"builder_%d" % kind,
			(
				feature != null
				and feature is StaticBody3D
				and feature.collision_layer == 1
				and mesh_count >= 1
				and collider_count >= 1
			),
			"Feature muss ein statisches, sichtbares und kollidierbares Landmark sein"
		)
		if feature != null:
			feature.free()


func _check_generation_and_binary_roundtrip() -> void:
	var found := {
		WorldFeatureFactory.RUIN: false,
		WorldFeatureFactory.WRECKED_CAR: false,
		WorldFeatureFactory.TREEHOUSE: false,
	}
	var sample: WorldChunk = null
	var generated_candidates := 0
	var regions: Array[Rect2i] = [
		Rect2i(12, 8, 12, 12), Rect2i(-25, 1, 14, 14), Rect2i(13, 13, 12, 12)
	]
	for region in regions:
		for x in range(region.position.x, region.end.x):
			for z in range(region.position.y, region.end.y):
				var coord := Vector2i(x, z)
				var zone := ChunkGenerator.zone_at(coord)
				if zone != WorldChunk.Zone.INDUSTRIAL and zone != WorldChunk.Zone.FOREST:
					continue
				var chunk := ChunkGenerator.generate(coord)
				generated_candidates += 1
				for i in chunk.prop_count():
					var kind := int(chunk.props[i * 4])
					if found.has(kind):
						found[kind] = true
						if sample == null:
							sample = chunk
				if (
					found[WorldFeatureFactory.RUIN]
					and found[WorldFeatureFactory.WRECKED_CAR]
					and found[WorldFeatureFactory.TREEHOUSE]
				):
					break
			if (
				found[WorldFeatureFactory.RUIN]
				and found[WorldFeatureFactory.WRECKED_CAR]
				and found[WorldFeatureFactory.TREEHOUSE]
			):
				break
		if (
			found[WorldFeatureFactory.RUIN]
			and found[WorldFeatureFactory.WRECKED_CAR]
			and found[WorldFeatureFactory.TREEHOUSE]
		):
			break
	var all_found: bool = (
		bool(found[WorldFeatureFactory.RUIN])
		and bool(found[WorldFeatureFactory.WRECKED_CAR])
		and bool(found[WorldFeatureFactory.TREEHOUSE])
	)
	_check(
		"distribution",
		all_found,
		(
			"Features fehlen in deterministischer Karte: %s (Chunks geprüft: %d)"
			% [str(found), generated_candidates]
		)
	)
	if sample == null:
		return
	var repeat := ChunkGenerator.generate(sample.coord)
	_check(
		"determinism",
		sample.to_binary() == repeat.to_binary(),
		"Derselbe Chunk muss identische Feature-Daten liefern"
	)
	var restored := WorldChunk.from_binary(sample.to_binary())
	_check(
		"binary_schema",
		restored.coord == sample.coord and restored.props == sample.props,
		"Feature-IDs müssen das existierende 4-Float-Binärschema verlustfrei nutzen"
	)
	var kind := -1
	for i in range(restored.prop_count()):
		var candidate := int(restored.props[i * 4])
		if candidate >= WorldFeatureFactory.RUIN and candidate <= WorldFeatureFactory.TREEHOUSE:
			kind = candidate
			break
	var streamer := WorldStreamer.new()
	var host := Node3D.new()
	var feature_data := WorldChunk.new()
	feature_data.coord = restored.coord
	feature_data.props = PackedFloat32Array([float(kind), 0.0, 0.0, 0.0])
	streamer._add_props(host, feature_data)
	var streamed := host.get_child_count() == 1 and host.get_child(0) is StaticBody3D
	_check(
		"stream_spawn",
		streamed,
		"WorldStreamer muss neue Landmark-IDs als statische Nodes aufbauen"
	)
	host.free()
	streamer.free()
