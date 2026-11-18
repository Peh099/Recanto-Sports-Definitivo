extends Node
## Close camera on one cast member of the opening (runs after the intro's own
## camera each frame). Used by tools/captura_volei_perto.gd.
var intro: Node
var index := 8
var offset := Vector3(1.1, 0.4, 1.9)

func _process(_delta: float) -> void:
	if intro == null or not is_instance_valid(intro):
		return
	var who: Node3D = intro._cast[index]
	var look := who.global_position + Vector3(0, 1.1, 0)
	intro._camera.fov = 34.0
	intro._camera.look_at_from_position(look + who.global_basis * offset, look)
