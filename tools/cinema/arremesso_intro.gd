extends "res://tools/cinema/recanto_film.gd"
## Replacement shot for the first 83 frames of the original 24 fps opening.
var frame := 0
const CATCH := 0.58
const PLANT := 1.19
const PREPARED := 1.61
const RELEASE := 2.06
const LAND := 2.42

func _overlay() -> void:
	_environment.background_mode = Environment.BG_COLOR
	_environment.fog_enabled = false
	_environment.background_energy_multiplier = 0.50
	for child in _stage.get_children():
		if child is SpotLight3D:
			child.light_energy *= 0.28
	var set_pieces := _urban.get_children()
	(set_pieces[0] as MeshInstance3D).material_override = ART.paint("#777973", 0.93)
	for i in range(7, set_pieces.size() - 13):
		(set_pieces[i] as Node3D).hide()
	for i in range(set_pieces.size() - 13, set_pieces.size()):
		var building := set_pieces[i] as Node3D
		building.position.z += 3.0
		building.scale *= 1.45
	var wall := ART.paint("#416c42", 0.94)
	ART.box(_urban, Vector3(0, 0.53, -5.4), Vector3(24, 1.10, 0.16), wall)
	_daylight.shadow_opacity = 0.64

func _process(_dt: float) -> void:
	frame += 1
	if frame == 83:
		get_tree().quit()
		return
	_frame(float(frame) / 24.0, 1.0 / 24.0)

func _frame(t: float, _dt: float) -> void:
	_urban.show()
	_garden.hide()
	_beach.hide()
	_tennis_net.hide()
	_volley_net.hide()
	_tennis.hide()
	_volley.hide()
	_racket.hide()
	_hoop.show()
	for i in range(1, _actors.size()):
		_actors[i].hide()
	_environment.background_color = Color("#6396d0").srgb_to_linear()
	_environment.ambient_light_color = Color("#b9c9dd")
	_environment.ambient_light_energy = 0.47
	_daylight.light_energy = 0.72
	_coral.light_energy = 0.3
	_mint.light_energy = 0.35
	_lavender.light_energy = 0.4
	var turn := smoothstep(CATCH, PLANT, t)
	var prep := smoothstep(PLANT, PREPARED, t)
	var push := smoothstep(PREPARED, RELEASE, t)
	var relax := smoothstep(2.43, 3.22, t)
	var air_progress := clampf((t - 1.78) / (LAND - 1.78), 0.0, 1.0)
	var lift := 0.28 * 4.0 * air_progress * (1.0 - air_progress)
	var clip := "jump_rise" if lift > 0.0 else "idle"
	_pose(0, Vector3(lerpf(-0.38, 0.0, smoothstep(0.0, PLANT, t)), lift, 0.64), lerpf(PI * 0.30, PI, turn), air_progress, clip, lift == 0.0)
	var load := sin(PI * smoothstep(PLANT, 1.83, t))
	_motions[0].apply_basketball_stance(load * 0.34, 0, 0.55)
	var wrist_y := 0.70 + 0.40 * prep + 0.38 * push
	var reach := 0.51 + 0.05 * prep + 0.09 * push
	_hand(0, 1, Vector3(0.16 + 0.20 * relax, lerpf(wrist_y, 0.68, relax), reach * (1.0 - relax)), Vector3.UP.lerp(Vector3.FORWARD, smoothstep(RELEASE, 2.25, t)))
	var guide := smoothstep(RELEASE - 0.08, RELEASE + 0.22, t)
	_hand(0, -1, Vector3(-0.065 - 0.27 * guide, wrist_y + 0.06 - 0.71 * guide, reach - 0.42 * guide), Vector3.RIGHT)
	_basket.show()
	if t <= RELEASE:
		_contact = TOUCH.ball_on_palms(_motions[0], [1.0], Vector3.UP, 0.145)
		_basket.position = _contact
		if t < CATCH:
			var bounce := sin(PI * t / CATCH)
			_basket.position.y = lerpf(_basket.position.y, 0.145, bounce)
		_ball_safe(0, _basket, 0.145)
		_contact = _basket.position
	else:
		var travel := clampf((t - RELEASE) / 0.85, 0.0, 1.0)
		var rim := _hoop.position
		_basket.position = _contact.lerp(rim, travel) + Vector3.UP * 4.1 * travel * (1.0 - travel)
		var drop := maxf(0.0, t - RELEASE - 0.85)
		_basket.position.y -= 2.9 * drop * drop
		_basket.rotation.x = travel * 5.0 + drop * 2.0
	_camera.fov = 43.0
	_camera.look_at_from_position(Vector3(0.76 - 0.36 * turn, 1.56, 5.30 - 0.75 * turn), Vector3(0.0, 1.51 + 0.20 * push, -0.90))



