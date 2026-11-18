extends Node3D

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")

const CRATER = preload("res://game/volleyball/venues/chaos_impact_cracks.gdshader")

func _ready() -> void:
	var plate := PlaneMesh.new()
	plate.size = Vector2(6.2, 6.2)
	var cracks := ShaderMaterial.new()
	cracks.shader = CRATER
	var mark := _mesh(plate, cracks)
	mark.position.y = 0.033
	var fade := create_tween().set_ignore_time_scale(true)
	fade.tween_interval(0.48)
	fade.tween_method(func(value: float): cracks.set_shader_parameter("opacity", value), 1.0, 0.0, 0.82)
	fade.tween_callback(queue_free)

	var shard := PrismMesh.new()
	shard.size = Vector3(0.13, 0.22, 0.07)
	var colors: Array[Color] = [VISUAL.CREAM, VISUAL.YELLOW, VISUAL.CORAL, VISUAL.CREAM]
	var materials: Array[StandardMaterial3D] = []
	for tint in colors:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = tint
		materials.append(material)
	for i in range(24):
		var angle := TAU * i / 24.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var piece := _mesh(shard, materials[i % materials.size()])
		piece.position.y = 0.23
		piece.rotation = Vector3(i * 0.57, angle, i * 0.3)
		var distance := 1.25 + (i % 7) * 0.25
		var height := 0.45 + (i % 5) * 0.30
		var arc := create_tween().set_ignore_time_scale(true)
		arc.tween_property(piece, "position", direction * distance * 0.58 + Vector3.UP * height, 0.19).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		arc.tween_property(piece, "position", direction * distance + Vector3.UP * 0.04, 0.29).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		arc.tween_property(piece, "scale", Vector3.ZERO, 0.20)
		var spin := create_tween().set_ignore_time_scale(true)
		spin.tween_property(piece, "rotation", piece.rotation + Vector3(5.0, -3.0, 7.0), 0.68)

func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part
