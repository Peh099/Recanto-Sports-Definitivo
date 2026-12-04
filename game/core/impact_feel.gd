class_name ImpactFeel
extends RefCounted
## Lightweight shared game-feel helper: clean camera shake via h_offset/v_offset
## (never drifting camera.position, respecting GameConfig.reduce_motion) and
## LAN-safe micro-hitstop (35-65 ms, disabled in online sessions).

var shake_left := 0.0
var shake_max := 0.0
var shake_amp := 0.0
var hitstop_left := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func reset() -> void:
	shake_left = 0.0
	shake_max = 0.0
	shake_amp = 0.0
	hitstop_left = 0.0

func trigger(shake_dur: float, amp: float, hitstop_s := 0.0, haptic_kind := -1, haptic_scale := 1.0, lan_active := false, device := -1) -> void:
	if shake_dur > 0.0 and amp > 0.0:
		if shake_dur >= shake_left or amp > shake_amp:
			shake_left = maxf(shake_left, shake_dur)
			shake_max = maxf(shake_max, shake_dur)
			shake_amp = maxf(shake_amp, amp)
	if not lan_active and hitstop_s > 0.0:
		hitstop_left = maxf(hitstop_left, clampf(hitstop_s, 0.0, 0.08))
	if haptic_kind >= 0:
		Haptics.pulse(haptic_kind, device, haptic_scale)

func step_hitstop(dt: float, lan_active := false) -> float:
	if lan_active or hitstop_left <= 0.0:
		hitstop_left = 0.0
		return dt
	hitstop_left = maxf(0.0, hitstop_left - dt)
	return 0.0

func apply_shake(camera: Camera3D, dt: float) -> void:
	if camera == null:
		return
	if GameConfig.reduce_motion or shake_left <= 0.0:
		shake_left = 0.0
		shake_max = 0.0
		shake_amp = 0.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	shake_left = maxf(0.0, shake_left - dt)
	if shake_left <= 0.0:
		shake_max = 0.0
		shake_amp = 0.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	var strength := shake_amp * (shake_left / maxf(shake_max, 0.001))
	camera.h_offset = _rng.randf_range(-1.0, 1.0) * strength
	camera.v_offset = _rng.randf_range(-1.0, 1.0) * strength
