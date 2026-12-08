extends Node3D

const ART := preload("res://game/ui/recanto/court_art.gd")
## Keys of the standard of every sport, changeable in the menu.
const KEYS := preload("res://game/core/teclas_esportes.gd")
const MOTION := preload("res://game/avatar/athlete_motion.gd")
const ATHLETE_ARM := preload("res://game/avatar/athlete_arm.gd")
const LOCOMOTION := preload("res://game/basketball/locomotion.gd")
var locomotion_states: Dictionary = {}
const AVATAR_LOOK := preload("res://game/avatar/avatar_look.gd")
const ATHLETE_PHYSICS := preload("res://game/avatar/athlete_physics.gd")
const BODY_GUARD := preload("res://game/avatar/body_guard.gd")
const COLLIDER := preload("res://game/avatar/body_collider.gd")

const HALF := Vector2(7.0, 12.0)
const HOOP_Y := 3.05
const GRIP := preload("res://game/avatar/basketball_grip.gd")
const BALL_RADIUS := 0.23
const BALL_GROUND_CONTACT := BALL_RADIUS + 0.001
const DRIBBLE_DEPTH := -0.21
## Dribble height and lane, tuned for the athlete body (shoulder ≈ 0.80 m,
## hip ≈ 0.48 m): the ball peaks at the waist, at the side of the hip.
const DRIBBLE_APEX := 0.52
const RIM_RADIUS := 0.36
const NET_DEPTH := 0.43
const NET_SHADER := preload("res://game/basketball/hoop_net.gdshader")
const BASKET_DISPLAY_TIME := 1.40
const BOARD_Z := 11.33
const RIM_TUBE := 0.022
const THREE_POINT_RADIUS := 5.2
const CORNER_LINE_X := 4.85
const BOARD_SIZE := Vector3(1.98, 1.12, 0.12)
const HOOP_SUPPORT := [
	[Vector3(0, 0.13, 12.12), Vector3(0.94, 0.26, 0.72)],
	[Vector3(0, 1.87, 12.12), Vector3(0.24, 3.74, 0.28)],
	[Vector3(0, 3.58, 11.835), Vector3(0.28, 0.28, 0.90)],
	[Vector3(0, 0.83, 12.12), Vector3(0.31, 1.14, 0.35)],
]
var catch_attempts: Dictionary = {}
## Where the ball is (ball_indicator.gd), while the local player does not have it.
var ball_pointer: BALL_INDICATOR
const BALL_INDICATOR := preload("res://game/basketball/ball_indicator.gd")
var camera_pitch := 0.0
var camera_yaw := 0.0
var camera_initialized := false
var developer_camera_enabled := false
var developer_third_person := false
var developer_orbit_yaw := PI
var developer_orbit_pitch := 0.08
## Distance of the F3 developer camera; the mouse wheel zooms between the limits.
var developer_orbit_distance := 4.8
const DEV_ZOOM_MIN := 0.9
const DEV_ZOOM_MAX := 12.0
const DEV_ZOOM_STEP := 1.15
var developer_camera_label: Label
const LOOK_LIMIT := 1.54
const GOAL := 11
## Basquete Caos (design/gdd/basquete-caos.md): the rules and, in a Caos
## match, the node that plays them (null otherwise).
const CHAOS_RULES := preload("res://game/basketball/caos_basquete.gd")
const CHAOS_GAME := preload("res://game/basketball/caos_basquete_jogo.gd")
var chaos: CHAOS_GAME
## The rims as drawn (the Aro gigante card widens them).
var rim_meshes: Array[MeshInstance3D] = []
const GRAVITY := 9.81
const BALL_DYNAMICS := preload("res://game/basketball/ball_dynamics.gd")
var roster: Array[Node3D] = []
var rigs: Array[ModelRig] = []
## Per athlete, the drawn body (rig, hands and arms), a child of the athlete
## turned by hip_turns: running sideways, the hips turn toward where the
## athlete goes while the athlete (the game's facing) still faces the play.
var body_frames: Array[Node3D] = []
## Roles the bots of a team share (bot_tactics.gd _claim): role name -> slot.
var bot_roles := {}
const BOT_ROLES := preload("res://game/basketball/bot_roles.gd")
var owner_index: int = 0
var pass_target: int = -1
var flight_kind: String = ""
var flight_time: float = 0.0
var ball: Node3D
var ball_visual: MeshInstance3D
const RECEIVE_CARRY_TIME := 0.14
var net_rebound := false
var receive_carry_left := 0.0
var receive_carry_from := Vector3.ZERO
var ball_velocity: Vector3
var camera: Camera3D
const IMPACT_FEEL := preload("res://game/core/impact_feel.gd")
var _feel := IMPACT_FEEL.new()
var score := [0, 0]
const POSSESSION_SECONDS := 24.0
var clock: float = POSSESSION_SECONDS
var elapsed: float = 0.0
var shot_charge: float = -1.0
var pass_charge: float = -1.0
var steal_held := false
var shot_held := false
var pass_held := false
var cooldown := [0.0, 0.0, 0.0, 0.0]
var decision: float = 0.0
const BOT_TACTICS := preload("res://game/basketball/bot_tactics.gd")
var bot_tactics: Dictionary = {}
var jump_height: float = 0.0
var jump_speed: float = 0.0
var jump_held := false
const BODY_WIDTH := 0.72
const BODY_HEIGHT := 1.55
var message: String = "Primeiro a 11 pontos"
var hud: Label
var score_home: Label
var score_away: Label
var feedback: Label
const BOT_NAMES := ["Automático", "Luis", "Hian", "Anderson", "Edinho", "Gilvam", "Marcos", "Samuel", "Pedro"]
var opening_tip := true
var tip_hold := 0.8
var tip_circle: MeshInstance3D
const TIP_ORIGIN := Vector3(0, 1.85, 0)
const TIP_RISE := 2.7
var possession_marker: MeshInstance3D
var finished: bool = false
var result_left := 3.5
const PROGRESS := preload("res://game/core/progresso_atleta.gd")
const END_SCREEN := preload("res://game/ui/recanto/fim_de_partida.gd")
const FAVELA := preload("res://game/basketball/favela_builder.gd")
const VERSUS := preload("res://game/ui/recanto/versus_intro.gd")
## True while the pre-match presentation is on screen (play is on hold).
var presenting := false
const ATTR := preload("res://game/core/atributos_atleta.gd")
## Play styles given to bots by slot (people use their profile card).
const BOT_STYLES := ["equilibrado", "velocista", "potencia", "tecnico", "defensor", "saltador"]
## Athlete card in play per slot (game/core/atributos_atleta.gd Live).
var athlete_attrs: Array = []
## Slot of the last shot taken (-1 when nobody in particular: tip, putback).
var shot_shooter := -1
## Reward of the finished match ({} until it ends, see PROGRESS.finish_match).
var match_reward := {}
var match_rewarded := false
var result_overlay: Label
var shooting_practice := false
var practice_lob_queued := false
var match_seconds := 0.0
var timed_match := false
var shot_cancelled := false
var basket_display_left := 0.0
var upward_rim_crossings := 0
var hoop_nets: Array[MultiMeshInstance3D] = []
var net_swing_direction := Vector2.RIGHT
var net_reacting := false
var possession_text: Label
var shot_team: int
var shot_value: int
var pass_window: float
var view_yaw: float = 0.0
var view_pitch: float = 0.0
var hoop_sound_cooldown := 0.0
var backstop_hit := false

@export var arena_kind: String = "street"
var vine_anchors: Array[Vector3] = []
var vine_riders: Array[int] = []
const VINE_LENGTH := 4.15
const VINE_JUMP_SPEED := 8.9
const VINE_JUMP_DRIVE := 8.2
const VINE_GRIP := Vector3(0.30, 1.42, -0.48)
const VINE_CARRY := Vector3(-0.30, 0.70, -0.26)
const ATHLETE_MOTION := preload("res://game/avatar/athlete_motion.gd")
const ATHLETE_HAND := preload("res://game/avatar/athlete_hand.gd")
const FP_VIEW_ARM := preload("res://game/avatar/fp_view_arm.gd")
## Natural hip and torso stride articulation for basketball walking/running:
## pelvis yaw & drop, lateral weight shift, counter-rotating shoulders, torso sway & bob.
const GAIT_TRUNK_TWIST := 2.45
const GAIT_PELVIS_SWING := 0.24
const GAIT_PELVIS_ROLL := 0.11
const GAIT_HIP_SHIFT := 0.052
const GAIT_TRUNK_ROLL := 0.10
const GAIT_TRUNK_BOB := 0.055
const GAIT_RUN_LEAN := 0.02
const GAIT_ARM_SWING := 1.15
var last_vine: Dictionary = {}
var aerial_finish := -1
var vine_swing_signs: Array[int] = []
var net_vine_transforms: Array = []
var vine_angles: Array[Vector2] = []
var vine_rates: Array[Vector2] = []
var crossover_left: Array[float] = []
var release_actor := -1
var release_serial := 0
var court_release_left := 0.0
var court_release_kind := ""
var dunk_actor := -1
var dunk_landing_anchors := {}
var dunk_landing_age := 0.0
var dunk_left := 0.0
var dunk_from := Vector3.ZERO
const DUNK_REACH_TIME := 0.46
const RUN_SPEED := 6.1
const WALK_SPEED := 3.8
const SHOT_ENERGY := 0.25
const PASS_ENERGY := 0.10
var boost_support: Array[float] = []
const SUPPORT_TIME := 2.2
var boosted_jump: Array[bool] = []
var gait_phase: Array[float] = []
var stamina: Array[float] = []
const RADIAL_METER := preload("res://game/ui/recanto/radial_meter.gd")
var stamina_meter: RADIAL_METER
var possession_guard: float = 0.0
var movement_velocity := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var dribble_contact: int = -1
var preferred_hand := 1.0
const DRIBBLE_WIDTH := 0.42
## Dribble width in the local player's first-person view (no legs drawn).
const FIRST_PERSON_DRIBBLE_WIDTH := 0.30
## The arm stretches up to this much (on top of the model's arm length,
## athlete_motion.arm_length_scale()) to keep the palm on a ball bounced
## clear of the legs (rubber-hose stretch). Total ~1.31 of the sculpted arm
## (was 1.40), so the arm stays bent more of the time.
const DRIBBLE_STRETCH := 1.0
## Third-person dribble: a real bounce (dribble_path.gd) timed to the steps.
## Tuning in game/data/movimento_basquete.json ("drible_*").
const DRIBBLE_PATH := preload("res://game/basketball/dribble_path.gd")
## Each athlete's stride (gait.gd): planted feet, cadence by speed.
const GAIT := preload("res://game/basketball/gait.gd")
var gaits := {}
## Per athlete, for the body's look only (the game's facing is unchanged):
## the facing last frame, how far the drawn body still lags behind it
## (radians), how fast the athlete turns (rad/s) and the forward speed last
## frame (m/s, for the lean into starts and stops).
var body_yaws := {}
var body_lags := {}
var turn_rates := {}
var forward_speeds := {}
var lean_now := {}
## The drawn body catches up with the facing over about this long (seconds),
## at most MAX_BODY_LAG behind; turning faster than PIVOT_FROM rad/s while
## standing, the feet step around (full at PIVOT_FULL).
const BODY_TURN_EASE := 0.09
const MAX_BODY_LAG := 1.2
const PIVOT_FROM := 1.2
const PIVOT_FULL := 1.8
## Hips' turn per athlete (radians, + = to the left of the facing; the body
## frame's yaw): moving faster than a slide or a backpedal goes
## (movimento_basquete.json, quadril_virar_de..ate), the hips turn toward
## where the athlete goes (sideways, diagonally, straight back: turn and run,
## the head looking back over the shoulder), as players run; slower, they
## slide or backpedal facing the play. Running nearly straight back, the side
## the body turns through stays the same (HIP_BACK_HOLD) instead of flicking
## between left and right. The turn eases at HIP_TURN_RATE (1/s).
var hip_turns := {}
## Per athlete, for the transitions (_transitions): the flat velocity last
## frame, how much the stride drives the legs now (eased, so stopping fades
## the steps out instead of snapping to the stance), and the speed before a
## hard stop (the braking steps keep that rhythm).
var last_flat_velocities := {}
var gait_shares := {}
var brake_speeds := {}
## Per athlete, how long its feet have been stepping into the stance's places
## (seconds); the stop's steps give up after STOP_STEPS_MAX.
var settle_times := {}
const STOP_STEPS_MAX := 0.7
## On the floor, the velocity eases toward the wanted one at this rate (1/s).
const HIP_BACK_HOLD := deg_to_rad(165.0)
const HIP_TURN_RATE := 9.0
## Defensive stance (production/qa/evidence reference: arms out at the
## shoulders, feet wide): the hands' place (athlete space, per side in x) and
## the feet's extra half width (avatar units).
const DEFENSE_ARMS := Vector3(0.78, 1.12, -0.12)
const DEFENSE_STANCE_WIDTH := 0.1
## Trunk lean per m/s² of forward acceleration (radians) and its limits.
const ACCEL_LEAN := 0.012
const LEAN_LIMIT := Vector2(-0.10, 0.16)
## Per athlete: the ankle's height above the floor with the foot flat (m).
var ankle_heights := {}
## Most the head turns to follow the ball (radians).
const HEAD_TURN_MAX := 0.55
## The planned bounce of the current dribbler: the cycle (dribble_path.plan),
## seconds into it, whose it is, and where the ball left the hand (court space).
var dribble_cycle := {}
var dribble_time := 0.0
var dribble_actor := -1
var dribble_from := Vector3.ZERO
## Ball held at the chest (triple threat) and the chest pass height.
const BALL_HOLD := Vector3(0.0, 0.74, -0.34)
const BALL_PASS_Y := 0.74
## Jump shot, as a real shooter does it (athlete space, x mirrored to the
## shooting hand). Measured athlete: shoulders 0.77 m high (0.82 m standing
## tall at the set), head center 1.02 m, arm 0.31 m; the ball radius is 0.23.
## Dip: the ball at the chest, in front of the body, elbows down. Set point:
## the ball over the forehead on the shooting side, clear of the face and the
## hair, so the shooting hand sits under it with the elbow below. The short
## arm (lengthened by athlete_motion.arm_length_scale()) reaches it without
## stretching (SHOT_STRETCH 1 = never; it was 1.2 on the shorter arm), and
## the athlete hops SHOT_HOP meters on the release.
## The dip sits low and forward enough that the ball stays off the chin (at
## 0.76 m high and 0.45 m ahead it was 8 cm into the head, now 1 cm clear;
## the 1.45 arm reaches the lower, farther ball with the elbows still down,
## tools/captura_arremesso.gd).
const SHOT_DIP := Vector3(0.04, 0.71, -0.53)
const SHOT_SET := Vector3(0.06, 1.24, -0.42)
## SHOT_DIP and SHOT_SET are set for a head at SHOT_HEAD_AT scale; a bigger
## head (athlete_motion.head_scale()) moves the ball this much further out
## (up and ahead) per unit of scale, so it stays clear of the face and hair.
const SHOT_HEAD_AT := 0.5
const SHOT_HEAD_SHIFT := Vector3(0.0, 0.25, -0.45)
const SHOT_STRETCH := 1.0
const SHOT_HOP := 0.22
const SHOT_RELEASE_TIME := 0.38
## Head tilt back at the set point (radians, about 22°): the head goes back
## under the ball, as a shooter looks under it at the rim. Most of it stays
## through the release.
const SHOT_HEAD_TILT := 0.38
## Forward bow of the ball's rise (meters at mid-rise), so it passes in front
## of the face: the face front is about 0.26 m ahead of the neck and the ball
## radius is 0.23.
const SHOT_PATH_BOW := 0.14
## Hands on the ball during the shot: the palm sits PALM_GAP off the ball's
## surface, the fingers curl SHOT_FINGER_WRAP radians in all (the arc a
## 0.06 m finger covers on a 0.23 m ball, plus the knuckle past the palm's
## middle) and the thumb SHOT_THUMB_WRAP; the wrist may turn SHOT_WRIST_LIMIT
## degrees so the palm can face the ball.
const PALM_GAP := 0.005

func _chest_pass_surface(side: float) -> Vector3:
	return Vector3(side * 0.76, -0.18, 0.63).normalized()
const SHOT_FINGER_WRAP := 0.30
const SHOT_THUMB_WRAP := 0.25
const SHOT_WRIST_LIMIT := 90.0
## Finger curl on the ball while dribbling (the fingers spread over its top).
const DRIBBLE_FINGER_WRAP := 0.28

## Skeleton hand of an athlete-space [param side] (> 0 = +x): the imported
## rig is turned half a turn under the athlete, so its ".R" hand (rig side > 0)
## is on the athlete's -x side.
static func _rig_hand_side(side: float) -> float:
	return -1.0 if side > 0.0 else 1.0

## Ball position while charging a shot: [param lift] 0 = dip, 1 = set point.
## The ball rises in front of the face, not through it: the path bows forward
## by SHOT_PATH_BOW at mid-rise, then comes back over the forehead.
func _shot_ball(hand: float, lift: float) -> Vector3:
	var t := smoothstep(0.0, 1.0, lift)
	var at := SHOT_DIP.lerp(SHOT_SET, t) + SHOT_HEAD_SHIFT * (MOTION.head_scale() - SHOT_HEAD_AT)
	at.z -= SHOT_PATH_BOW * sin(t * PI)
	at.x *= signf(hand) if hand != 0.0 else 1.0
	return at

## True while athlete [param index] holds the ball and charges a shot.
func _charging_shot(index: int) -> bool:
	if owner_index != index or not ball_gathered:
		return false
	return shot_charge >= 0.0 if index == local_slot else remote_controls.get(index, {}).has("charge")

## Rise of the ball during the charge (0 = dip, 1 = set point).
func _shot_lift(index: int) -> float:
	var charge: float = shot_charge if index == local_slot else float(remote_controls.get(index, {}).get("charge", 0.0))
	return smoothstep(0.0, 0.36, maxf(charge, 0.0))

## Release progress of a jump shot by [param index] (0..1), or -1 if none.
func _shot_release(index: int) -> float:
	if release_actor != index or court_release_left <= 0.0 or court_release_kind != "shot":
		return -1.0
	return clampf(1.0 - court_release_left / SHOT_RELEASE_TIME, 0.0, 1.0)
var visible_hand := DRIBBLE_WIDTH
var ball_gathered := false
const SHOT_FULL_CHARGE := 0.62
var notice_left: float = 0.0
var steal_notice: Label
var shot_energy_notice: PanelContainer
var shot_energy_notice_left := 0.0
var shot_energy_denials: Dictionary = {}
const BOUNCE_AUDIO = preload("res://game/basketball/audio/bounce.ogg")
const CHARGE_AUDIO = preload("res://game/basketball/audio/charge.ogg")
const PASS_AUDIO = preload("res://game/basketball/audio/pass.ogg")
const SCORE_AUDIO = preload("res://game/basketball/audio/score.ogg")
const STEAL_AUDIO = preload("res://game/basketball/audio/steal.ogg")

const LAN_SOUNDS := [BOUNCE_AUDIO, CHARGE_AUDIO, PASS_AUDIO, SCORE_AUDIO, STEAL_AUDIO]
var net_poses: Array = []
var net_turns: Array = []
var net_motion: Array = []
var net_ball := Vector3.ZERO
var lan_looks: Array = []

func play_lan_sound(index: int, gain: float) -> void:
	if index >= 0 and index < LAN_SOUNDS.size():
		_basket_sound(LAN_SOUNDS[index], gain)
	elif index in [LAN_SOUNDS.size(), LAN_SOUNDS.size() + 1]:
		_play_vine_swing(index - LAN_SOUNDS.size(), gain)
	elif index == LAN_SOUNDS.size() + 2 and vine_voice != null:
		vine_voice.stop()

func _basket_sound(stream: AudioStream, gain: float = 0.0, pitch: float = 1.0) -> void:
	if session != null and session.hosting:
		var sound := LAN_SOUNDS.find(stream)
		if sound >= 0:
			session.broadcast_sound(sound, gain)
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = "sfx"
	voice.volume_db = gain
	voice.pitch_scale = pitch * randf_range(0.95, 1.06)
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
var court_hands: Array[Array] = []
var court_arms: Array[Array] = []
var arm_looks: Array[Dictionary] = []
var vine_meshes: Array[MeshInstance3D] = []
const VINE_ROPE := preload("res://game/basketball/vine_rope.gd")
## Visible bending vines (vine_rope.gd), one per entry of vine_meshes.
var vine_ropes: Array = []
const VINE_MAX_ANGLE := 0.52
const VINE_RESTORE := 4.4
const VINE_THRUST := 4.8
const VINE_SOUNDS := [
	preload("res://game/basketball/audio/vine-forward.wav"),
	preload("res://game/basketball/audio/vine-back.wav"),
]
var vine_voice: AudioStreamPlayer

func _play_vine_swing(half_cycle: int, offset: float = 0.0) -> void:
	if session != null and session.hosting:
		session.broadcast_sound(LAN_SOUNDS.size() + half_cycle % 2, offset)
	if vine_voice == null:
		vine_voice = AudioStreamPlayer.new()
		vine_voice.bus = "sfx"
		add_child(vine_voice)
	vine_voice.stream = VINE_SOUNDS[half_cycle % VINE_SOUNDS.size()]
	vine_voice.play(offset)

func _riding_vine(index: int) -> bool:
	return vine_riders.has(index)

func _vine_hand_target(index: int) -> Vector3:
	return to_global(_vine_tip(vine_riders.find(index)))


func _vine_tip(vine: int) -> Vector3:
	return vine_meshes[vine].position - vine_meshes[vine].basis.y * VINE_LENGTH * 0.5


func _pose_vine(vine: int, rotation: Quaternion) -> void:
	var mesh := vine_meshes[vine]
	mesh.quaternion = rotation
	mesh.position = vine_anchors[vine] - mesh.basis.y * VINE_LENGTH * 0.5

func _release_vine(rider := -1) -> void:
	for vine in vine_riders.size():
		if rider >= 0 and vine_riders[vine] != rider:
			continue
		vine_riders[vine] = -1
		vine_swing_signs[vine] = 0
		if rider < 0:
			vine_angles[vine] = Vector2.ZERO
			vine_rates[vine] = Vector2.ZERO
			_pose_vine(vine, Quaternion.IDENTITY)
	if not vine_riders.any(func(value: int): return value >= 0):
		if session != null and session.hosting:
			session.broadcast_sound(LAN_SOUNDS.size() + 2, 0.0)
		if vine_voice != null:
			vine_voice.stop()

var knock_time := [0.0, 0.0, 0.0, 0.0]
var air_speed := [0.0, 0.0, 0.0, 0.0]
var airtime := [0.0, 0.0, 0.0, 0.0]
var protecting: bool = false
var pass_thrower: int = -1
var ball_from_pass := false
const HARD_PASS_SPEED := 11.5
const HEAD_CONTACT_RADIUS := 0.37
## A loose ball stopped out of everyone's reach (above LODGED_HEIGHT, slower
## than LODGED_SPEED) for LODGED_TIME s is a lodged ball: possession goes to
## the defense, as the rules call it, instead of waiting out the 24 s. A
## ball slowed on top of the backboard or its support is first set rolling
## off at LODGED_ROLL_SPEED (m/s).
const LODGED_HEIGHT := 2.6
const LODGED_SPEED := 0.5
const LODGED_TIME := 1.0
const LODGED_ROLL_SPEED := 0.9
var lodged_left := LODGED_TIME
var aerial_target: int = -1
const DUNK_RELEASE := 0.38
const DUNK_TOLERANCE := 0.055
var steal_attempts: Dictionary = {}
const SWIPE_TIME := 0.34
const STEAL_RECOVERY := 1.15
const STEAL_ENERGY := 0.11
var session: Node
var match_settings: Dictionary = {}
var team_size: int = 2
var local_slot: int = 0
var remote_controls: Dictionary = {}
const FRIEND_SKINS = preload("res://game/core/friend_bot_skins.gd")
## The friends' athlete cards, the same in every sport.
const FRIEND_BOTS = preload("res://game/core/bots_amigos.gd")

static func profile_look() -> Dictionary:
	var cfg := GameConfig.character if GameConfig.character != null else CharacterConfig.new()
	var fit := CharacterConfig.outfit_fit(cfg, GameConfig.menu_outfit)
	var kit: Array = GameConfig.team_kit(true) if GameConfig.menu_outfit == "captain" else fit[1]
	return {"cfg": fit[0].to_dict(), "kit": kit, "avatar": AVATAR_LOOK.local_look()}

func lan_input() -> Dictionary:
	if is_instance_valid(pause_menu) and pause_menu.is_open():
		return {"k": "input", "move": Vector2.ZERO, "yaw": camera_yaw, "pitch": camera_pitch, "guard": false, "shoot": false, "pass": false, "paused": true}
	return {"k": "input", "move": KEYS.move("basquete"),
		"yaw": camera_yaw, "pitch": camera.rotation.x if camera != null and not developer_third_person else camera_pitch, "cancel_shot": KEYS.held("basquete", "cancelar"), "hand": preferred_hand, "fake": KEYS.held("basquete", "pesinho"), "jump": KEYS.held("basquete", "pular"),
		"shoot": KEYS.held("basquete", "arremessar"), "pass": KEYS.held("basquete", "passar"),
		"steal": KEYS.held("basquete", "roubar"), "guard": KEYS.held("basquete", "proteger"),
		"run": KEYS.held("basquete", "correr"), "grab": KEYS.held("basquete", "cipo")}

func lan_state() -> Dictionary:
	var poses: Array[Vector3] = []
	var turns: Array[Vector3] = []
	var motion: Array[Vector3] = []
	for i in roster.size():
		var actor := roster[i]
		poses.append(actor.position)
		turns.append(actor.rotation)
		var velocity: Vector3 = movement_velocity[i]
		velocity.y = jump_speed if i == 0 else float(air_speed[i])
		motion.append(velocity)
	var packet := {"k": "state", "p": poses, "r": turns, "b": ball.position, "v": ball_velocity,
		"motion": motion, "stamina": stamina, "steal_cooldowns": cooldown, "shot_energy_denials": shot_energy_denials, "riders": vine_riders, "last_vine": last_vine, "aerial_finish": aerial_finish, "vines": vine_meshes.map(func(mesh): return mesh.transform), "vine_rates": vine_rates, "facing": rigs.map(func(rig): return rig.rotation.y), "elapsed": elapsed, "match_seconds": match_seconds, "swipes": steal_attempts, "supports": boost_support, "boosted": boosted_jump, "release_id": release_serial, "release_actor": release_actor, "release_kind": court_release_kind, "dunk_actor": dunk_actor, "dunk_left": dunk_left, "hand_offset": visible_hand, "gathered": ball_gathered, "tip": opening_tip, "tip_hold": tip_hold, "basket_display": basket_display_left, "shot_team": shot_team, "guard": possession_guard, "o": owner_index, "s": score, "c": clock, "m": message, "f": finished}
	var charge := -1.0
	var charge_hand := 1.0
	if owner_index >= 0 and _charging_shot(owner_index):
		var controls: Dictionary = remote_controls.get(owner_index, {})
		charge = shot_charge if owner_index == local_slot else float(controls.charge)
		charge_hand = preferred_hand if owner_index == local_slot else float(controls.get("hand", 1.0))
	if charge >= 0.0 or court_release_kind == "shot":
		var release_hand := preferred_hand if release_actor == local_slot else float(remote_controls.get(release_actor, {}).get("hand", 1.0))
		# Both actors already have indices in the snapshot. Keep the pose payload fixed size.
		packet["sp"] = Vector4(charge, charge_hand, release_hand, court_release_left)
	if owner_index >= 0 and ball_gathered and charge < 0.0:
		var controls: Dictionary = remote_controls.get(owner_index, {})
		var pass_load := pass_charge if owner_index == local_slot else float(controls.get("pass_charge", -1.0))
		if pass_load >= 0.0:
			packet["pc"] = pass_load
	if owner_index < 0 and flight_kind == "pass" and pass_target >= 0:
		packet["pt"] = pass_target
	if _rebound_in_flight():
		packet["rebound"] = true
	if chaos != null:
		packet["caos"] = chaos.lan_state()
	return packet

func apply_lan_state(data: Dictionary) -> void:
	if data.p.size() != roster.size() or data.r.size() != roster.size():
		return
	var cooldowns: Array = data.get("steal_cooldowns", [])
	if cooldowns.size() == roster.size():
		cooldown.assign(cooldowns)
	var denials: Dictionary = data.get("shot_energy_denials", {})
	if int(denials.get(local_slot, 0)) > int(shot_energy_denials.get(local_slot, 0)):
		_show_shot_energy_notice()
	shot_energy_denials = denials
	var snap: bool = net_poses.is_empty() or owner_index != data.o
	var next_owner := int(data.o)
	var caught_rebound: bool = net_rebound and next_owner >= 0 and net_poses.size() > next_owner and net_poses[next_owner].y > 0.12
	var caught_air_ball: bool = not net_poses.is_empty() and owner_index < 0 and (caught_rebound or (pass_target >= 0 and pass_target == next_owner))
	net_rebound = bool(data.get("rebound", false))
	net_poses = data.p
	net_turns = data.r
	net_motion = data.motion
	pass_target = int(data.get("pt", -1))
	var shot_pose: Vector4 = data.get("sp", Vector4(-1.0, 1.0, 1.0, SHOT_RELEASE_TIME))
	remote_controls.clear()
	if data.get("release_kind", "") == "shot" and int(data.get("release_actor", -1)) >= 0:
		remote_controls[int(data.release_actor)] = {"hand": shot_pose.z}
	if int(data.o) >= 0 and shot_pose.x >= 0.0:
		remote_controls[int(data.o)] = {"hand": shot_pose.y, "charge": shot_pose.x}
	elif int(data.o) >= 0 and data.has("pc"):
		remote_controls[int(data.o)] = {"pass_charge": float(data.pc)}
	stamina.assign(data.stamina)
	vine_riders.assign(data.get("riders", vine_riders.duplicate()))
	last_vine = data.get("last_vine", {})
	aerial_finish = int(data.get("aerial_finish", -1))
	for i in roster.size():
		rigs[i].rotation.y = data.facing[i]
	net_ball = data.b
	net_vine_transforms = data.get("vines", [])
	var rates: Array = data.get("vine_rates", [])
	if rates.size() == vine_rates.size():
		vine_rates.assign(rates)
	steal_attempts = data.get("swipes", {})
	if data.has("supports"):
		boost_support.assign(data.supports)
	if data.has("boosted"):
		boosted_jump.assign(data.boosted)
	dunk_actor = int(data.get("dunk_actor", -1))
	var was_dunking := dunk_left > 0.0
	dunk_left = float(data.get("dunk_left", 0.0))
	if was_dunking and dunk_left <= 0.0 and court_release_kind == "dunk":
		court_release_left = 0.64
	match_seconds = float(data.get("match_seconds", 0.0))
	elapsed = data.elapsed
	var received_release := int(data.get("release_id", 0))
	if received_release != release_serial:
		dunk_landing_anchors.clear()
		dunk_landing_age = 0.0
		release_serial = received_release
		release_actor = int(data.get("release_actor", -1))
		court_release_kind = String(data.get("release_kind", ""))
		court_release_left = 0.64 if court_release_kind == "dunk" else SHOT_RELEASE_TIME
		if court_release_kind == "shot":
			court_release_left = clampf(shot_pose.w, 0.0, SHOT_RELEASE_TIME)
		if release_actor == local_slot:
			_start_view_release(court_release_kind)
	possession_guard = data.guard
	if snap:
		if caught_air_ball:
			_begin_receive_carry()
		ball.position = net_ball
	for i in roster.size():
		if snap or roster[i].position.distance_to(net_poses[i]) > 3.0:
			roster[i].position = net_poses[i]
			roster[i].rotation = net_turns[i]
	ball_velocity = data.v
	score = data.s
	visible_hand = float(data.get("hand_offset", DRIBBLE_WIDTH))
	ball_gathered = bool(data.get("gathered", false))
	opening_tip = bool(data.get("tip", false))
	tip_hold = float(data.get("tip_hold", 0.0))
	basket_display_left = float(data.get("basket_display", 0.0))
	shot_team = int(data.get("shot_team", 0))
	if owner_index != data.o and int(data.o) >= 0:
		_show_possession_change(int(data.o), owner_index)
	owner_index = data.o
	clock = data.c
	message = data.m
	finished = data.f
	if chaos != null and data.get("caos") is Array:
		chaos.apply_lan_state(data.caos)

func _remote_tick(index: int, data: Dictionary, dt: float) -> void:
	var state: Dictionary = remote_controls.get(index, {})
	if bool(data.get("paused", false)):
		state.clear()
	var yaw: float = fposmod(float(data.get("yaw", 0.0)), TAU)
	var input: Vector2 = data.get("move", Vector2.ZERO)
	if not input.is_finite() or not is_finite(yaw):
		return
	var guarding: bool = bool(data.get("guard", false)) and owner_index == index
	state["guard"] = guarding
	var marking := _marking(index, bool(data.get("guard", false)))
	# Where the guest aims (an aimed poke, _aim_of).
	var pitch_sent := float(data.get("pitch", 0.0))
	state["yaw"] = yaw
	state["pitch"] = clampf(pitch_sent, -LOOK_LIMIT, LOOK_LIMIT) if is_finite(pitch_sent) else 0.0
	var hand := -1.0 if float(data.get("hand", 1.0)) < 0.0 else 1.0
	if owner_index == index and hand != float(state.get("hand", 1.0)) and not _air_carry(index):
		crossover_left[index] = 0.24
	state["hand"] = hand
	var fake := bool(data.get("fake", false))
	if fake and not bool(state.get("fake", false)):
		_request_boost_support(index)
	state["fake"] = fake
	_move(index, Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw), dt, _run_speed(index, dt, data.get("run", false) and not input.is_zero_approx(), guarding or marking))
	if not opening_tip and not _riding_vine(index):
		roster[index].rotation.y = yaw
	rigs[index].rotation.y = PI
	var jumping: bool = data.get("jump", false)
	var jump_pressed := jumping and not bool(state.get("jump", false))
	state["jump"] = jumping
	var was_riding := _riding_vine(index)
	if _tick_vine(index, dt, data.get("grab", false), jump_pressed, Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)):
		air_speed[index] = 0.0
	elif was_riding:
		air_speed[index] = _vine_takeoff_speed(index) if jump_pressed else 5.0
	else:
		# Charged jump, as the local player's (_tick_jump): hold, let go to jump.
		var grounded: bool = roster[index].position.y <= 0.0 and boost_support[index] <= 0.0
		if jump_pressed and grounded:
			state["jump_charge"] = 0.0
		if state.has("jump_charge"):
			if not grounded or bool(data.get("cancel_shot", false)):
				state.erase("jump_charge")
			elif jumping:
				state["jump_charge"] = float(state.jump_charge) + dt
			else:
				var held := float(state.jump_charge)
				state.erase("jump_charge")
				if _spend_energy(index, 0.12):
					air_speed[index] = _charged_takeoff(index, held)
		roster[index].position.y = maxf(0.0, roster[index].position.y + float(air_speed[index]) * dt - 0.5 * _jump_gravity() * dt * dt)
		air_speed[index] = float(air_speed[index]) - _jump_gravity() * dt if roster[index].position.y > 0.0 else 0.0
	if knock_time[index] <= 0.0:
		var shooting: bool = data.get("shoot", false)
		if bool(data.get("cancel_shot", false)):
			state["cancelled"] = true
			state.erase("charge")
		if not shooting:
			if bool(state.get("cancelled", false)):
				state["shoot"] = false
			state["cancelled"] = false
		var passing: bool = data.get("pass", false)
		var stealing: bool = data.get("steal", false)
		if owner_index == index and not guarding:
			if shooting and not bool(state.get("cancelled", false)):
				if not bool(state.get("shoot", false)) and _can_dunk(index):
					_shoot(index, DUNK_RELEASE, Vector3.ZERO)
					state.erase("charge")
				else:
					state["charge"] = minf(2.0, float(state.get("charge", 0.0)) + dt)
			elif state.get("shoot", false) and not bool(state.get("cancelled", false)):
				var pitch := clampf(float(data.get("pitch", 0.0)), -LOOK_LIMIT, LOOK_LIMIT)
				var dir := Vector3(0, sin(pitch), -cos(pitch)).rotated(Vector3.UP, yaw)
				_shoot(index, state.get("charge", 0.0), dir)
				state.erase("charge")
			if passing and owner_index == index:
				if not bool(state.get("pass", false)) and _can_dunk(index):
					_shoot(index, DUNK_RELEASE, Vector3.ZERO)
					state.erase("charge")
					state.erase("pass_charge")
				elif not state.has("pass_charge"):
					_basket_sound(CHARGE_AUDIO, -2.0)
					state["pass_charge"] = dt
				else:
					state["pass_charge"] = minf(2.0, float(state["pass_charge"]) + dt)
			elif state.get("pass", false) and owner_index == index and state.has("pass_charge"):
				var pitch := clampf(float(data.get("pitch", 0.0)), -LOOK_LIMIT, LOOK_LIMIT)
				var direction := Vector3(0, sin(pitch), -cos(pitch)).rotated(Vector3.UP, yaw)
				_release_pass_or_dunk(index, float(state["pass_charge"]), direction)
				state.erase("pass_charge")
				if owner_index != index:
					state.erase("charge")
		else:
			state.erase("charge")
			state.erase("pass_charge")
			if stealing and not state.get("steal", false):
				if owner_index < 0:
					request_catch(index)
				else:
					_request_steal(index)
		state["shoot"] = shooting
		state["pass"] = passing
		state["steal"] = stealing
	remote_controls[index] = state

func _pass_partner(index: int, facing: Vector3 = Vector3.ZERO) -> int:
	var best := -INF
	var choice := -1
	for i in roster.size():
		if i == index or _team(i) != _team(index) or knock_time[i] > 0.0:
			continue
		var delta := roster[i].position - roster[index].position
		var quality := facing.dot(delta.normalized()) if not facing.is_zero_approx() else -delta.length()
		if quality > best:
			choice = i
			best = quality
	return choice

func _eye_height(index: int) -> float:
	var animator := MOTION.from_rig(rigs[index]) as MOTION
	if animator != null and animator.experimental_skeleton != null:
		var skeleton := animator.experimental_skeleton
		var head := skeleton.find_bone("Head")
		if head >= 0:
			var neck := skeleton.to_global(skeleton.get_bone_global_pose(head).origin)
			return neck.y - roster[index].global_position.y + 0.24 * MOTION.head_scale() * MOTION.SKELETON_TO_WORLD
	return 1.38 + float(arm_looks[index].height) * 0.20

func _gravity() -> float:
	# A heavy ball (mecanicas_basquete.json "bola"), lighter in space.
	return MEC.ball_gravity() * (8.4 / GRAVITY if arena_kind == "space" else 1.0) * _chaos_gravity()

func _jump_gravity() -> float:
	return (9.5 if arena_kind == "space" else 17.0) * (chaos.jump_gravity_scale() if chaos != null else 1.0)

## The Lua card's share of gravity (1 outside the Caos).
func _chaos_gravity() -> float:
	return chaos.gravity_scale() if chaos != null else 1.0

## Points that end a match played to points (21 in the Caos).
func _goal() -> int:
	return CHAOS_RULES.goal(chaos != null, GOAL)

## The rim's inner radius (the Aro gigante card widens it).
func _rim_radius() -> float:
	return RIM_RADIUS * (chaos.rim_scale() if chaos != null else 1.0)

## Draws the rims and their nets at _rim_radius().
func _rim_radius_changed() -> void:
	var grow := _rim_radius() / RIM_RADIUS
	for rim in rim_meshes:
		rim.scale = Vector3(grow, 1.0, grow)
	for net in hoop_nets:
		net.scale = Vector3(grow, 1.0, grow)

const ARENA_MODELS := "res://game/basketball/models/"
var arena_model_cache: Dictionary = {}
var arena_model_bounds: Dictionary = {}

func _model_bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var pose := parent_transform * node.transform
	var bounds := AABB()
	if node is MeshInstance3D and node.mesh != null:
		bounds = pose * node.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var part := _model_bounds(child, pose)
			if part.has_volume():
				bounds = bounds.merge(part) if bounds.has_volume() else part
	return bounds

func _place_model(asset: String, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	if not arena_model_cache.has(asset):
		arena_model_cache[asset] = load(ARENA_MODELS + asset + ".glb")
	var scene: PackedScene = arena_model_cache[asset]
	if scene == null:
		return
	var model := scene.instantiate() as Node3D
	if not arena_model_bounds.has(asset):
		arena_model_bounds[asset] = _model_bounds(model, Transform3D.IDENTITY)
	var bounds: AABB = arena_model_bounds[asset]
	if not bounds.has_volume():
		model.free()
		return
	var mount := Node3D.new()
	mount.position = at
	mount.rotation.y = yaw
	mount.scale = size / bounds.size
	add_child(mount)
	var pivot := Node3D.new()
	pivot.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	mount.add_child(pivot)
	pivot.add_child(model)
	var tint := ART.LAVENDER if asset.begins_with("station/") or asset.begins_with("space/") else (
		ART.MINT if asset.begins_with("nature/") else Color("#d59aac"))
	for node in model.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var base := node.get_active_material(surface) as StandardMaterial3D
			if base == null:
				continue
			var colored := base.duplicate() as StandardMaterial3D
			colored.albedo_color = base.albedo_color.lerp(tint, 0.29)
			colored.roughness = 0.86
			colored.metallic_specular = 0.24
			node.set_surface_override_material(surface, colored)


func _arena_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4519
	_build_model_perimeter()
	for side in [-1.0, 1.0]:
		ART.sign(self, Vector3(0, 1.05, side * 13.2), PI if side > 0.0 else 0.0, 4.6, ART.CORAL, "RECANTO SPORTS")
	match arena_kind:
		"street":
			_build_city(rng)
		"jungle":
			_build_jungle(rng)
		"space":
			_build_station()

func _build_model_perimeter() -> void:
	var frame := Color("#354c55") if arena_kind == "jungle" else Color("#343956")
	var wire := Shader.new()
	wire.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 span = vec2(15.0, 2.5);
uniform vec4 wire_color : source_color = vec4(0.43, 0.56, 0.57, 1.0);
void fragment() {
	vec2 p = UV * span * 4.0;
	float line_a = abs(fract(p.x + p.y + 0.5) - 0.5);
	float line_b = abs(fract(p.x - p.y + 0.5) - 0.5);
	float line = min(line_a, line_b);
	ALBEDO = wire_color.rgb;
	ROUGHNESS = 0.72;
	ALPHA = 1.0 - smoothstep(0.035, 0.09, line);
	ALPHA_SCISSOR_THRESHOLD = 0.28;
}
"""
	for side in [-1.0, 1.0]:
		_fence_span(Vector3(side * 7.65, 0, 0), 25.5, 2.35, PI * 0.5, wire, frame)
		_fence_span(Vector3(0, 0, side * 12.75), 15.3, 5.4, 0.0, wire, frame)

func _fence_span(at: Vector3, width: float, height: float, yaw: float, wire: Shader, frame: Color) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	var panel := _mesh(quad, at + Vector3.UP * height * 0.5, frame)
	panel.rotation.y = yaw
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = wire
	material.set_shader_parameter("span", quad.size)
	material.set_shader_parameter("wire_color", frame.lightened(0.22))
	panel.material_override = material
	for y in [0.12, height]:
		var rail := _box(at + Vector3.UP * y, Vector3(width, 0.075, 0.075), frame)
		rail.rotation.y = yaw
	var along := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var count := ceili(width / 3.2)
	for i in range(count + 1):
		var post := at + along * lerpf(-width * 0.5, width * 0.5, float(i) / count)
		_place_model("station/wall-pillar", post, Vector3(0.13, height + 0.12, 0.13), yaw)

func _build_city(rng: RandomNumberGenerator) -> void:
	# Street court inside a Rio favela, after the key art (basquete.png):
	# stacked colorful houses, hills, wires and Christ the Redeemer on top.
	_box(Vector3(0, -0.24, 0), Vector3(150, 0.24, 150), Color("#6f6066"))
	for side in [-1.0, 1.0]:
		# Concrete alleys between the court fences and the houses. Their top sits
		# at y = 0, 3 cm above the dark court base (top at -0.03), and the end
		# alleys stop where the side alleys begin: no coplanar faces, no flicker.
		_box(Vector3(side * 12.6, -0.05, 0), Vector3(9.6, 0.1, 44), Color("#9c8f8a"))
		_box(Vector3(0, -0.05, side * 16.0), Vector3(15.6, 0.1, 6.5), Color("#9c8f8a"))
		for i in range(5):
			_place_model("roads/light-curved", Vector3(side * 10, 0, -15.0 + i * 7.5), Vector3(0.85, 3.6, 0.50), side * PI * 0.5)
	for at in [Vector3(-15.0, 0, -16.5), Vector3(15.0, 0, 16.5), Vector3(-15.5, 0, 15.0), Vector3(15.5, 0, -15.0)]:
		_tree(at, rng)
	FAVELA.build(self)

func _build_jungle(rng: RandomNumberGenerator) -> void:
	_box(Vector3(0, -0.35, 0), Vector3(92, 0.40, 92), Color("#355e60"))
	_build_jungle_canopy()
	for anchor in [Vector3(0.65, 6.3, -3.35), Vector3(-0.65, 6.3, 3.35)]:
		_grow_vine_tree(anchor)
		add_vine(anchor)

	for side in [-1.0, 1.0]:
		for i in range(8):
			var z := -17.5 + i * 5.0
			_tree(Vector3(side * rng.randf_range(12.5, 17.0), 0, z), rng)
			_place_model("nature/platform_grass", Vector3(side * 13.5, -0.85, z), Vector3(9.0, 0.85, 5.05))
			_place_model("nature/plant_flatTall", Vector3(side * 9.2, 0, z), Vector3(1.35, 1.35, 1.2), rng.randf_range(0, TAU))
			_place_model("nature/stone_largeA" if i % 2 == 0 else "nature/stone_largeD", Vector3(side * 11.2, 0, z + 1.5), Vector3(2.5, 1.2, 2.1), rng.randf_range(0, TAU))
			if i % 2 == 0:
				_place_model("nature/mushroom_redGroup", Vector3(side * 8.75, 0, z - 1.2), Vector3(0.9, 0.65, 0.8))
		for i in range(7):
			var z := -24.0 + i * 8.0
			_tree(Vector3(side * 23.0, 0, z), rng)
			_place_model("nature/plant_bushDetailed", Vector3(side * 17.0, 0, z), Vector3(3.2, 1.7, 2.6))
			_place_model("nature/stone_largeD", Vector3(z * 0.7, 0, side * 27.0), Vector3(5.0, 3.4, 4.5), rng.randf_range(0, TAU))
		_place_model("nature/bridge_center_wood", Vector3(0, -0.2, side * 19), Vector3(5, 1.4, 6))

func _build_station() -> void:
	var planet_mesh := SphereMesh.new()
	planet_mesh.radius = 13.0
	planet_mesh.height = 26.0
	var planet := _mesh(planet_mesh, Vector3(-51, 23, -74), Color("#a397e4"))
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 16
	ring_mesh.outer_radius = 20
	var ring := _mesh(ring_mesh, planet.position, Color("#edafc9"))
	ring.rotation_degrees = Vector3(20, 10, 24)
	ring.scale.y = 0.10
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place_model("space/platform_large", Vector3(0, -2.4, 0), Vector3(31, 2.2, 37))
	for side in [-1.0, 1.0]:
		for i in range(5):
			var z := -12.0 + 6.0 * i
			_place_model("station/floor-panel", Vector3(side * 11.5, -0.22, z), Vector3(6, 0.21, 6))
			_place_model("station/wall-window", Vector3(side * 14.5, 0, z), Vector3(5.75, 2.65, 0.5), side * PI * 0.5)
		_place_model("station/wall-door-wide", Vector3(0, 0, side * 17), Vector3(6, 3.2, 0.8), PI if side > 0 else 0.0)
	_place_model("space/hangar_roundGlass", Vector3(-11, 0, -24), Vector3(12, 6, 10))
	_place_model("space/hangar_largeA", Vector3(11, 0, 24), Vector3(14, 6, 10), PI)
	_place_model("space/satelliteDish_large", Vector3(11, 0, -23), Vector3(6, 8, 6))
	_place_model("space/craft_cargoA", Vector3(-12, 3.5, 24), Vector3(9, 3, 9), 0.5)
	for side in [-1.0, 1.0]:
		for i in range(4):
			_place_model("space/rock_crystalsLargeA", Vector3(side * (21 + i * 2.5), -4.0 - i, -22 + i * 15), Vector3(8, 5, 7), i * 0.7)

## A vine hanging from [param anchor]; returns its index. The Selva's two,
## and the Basquete Caos "Cipó da sorte".
func add_vine(anchor: Vector3) -> int:
	vine_anchors.append(anchor)
	vine_riders.append(-1)
	vine_swing_signs.append(0)
	vine_angles.append(Vector2.ZERO)
	vine_rates.append(Vector2.ZERO)
	var vine := CylinderMesh.new()
	vine.top_radius = 0.065
	vine.bottom_radius = 0.045
	vine.height = VINE_LENGTH
	var pendulum := _mesh(vine, anchor - Vector3.UP * VINE_LENGTH * 0.5, Color("#86a756"))
	# The rigid pendulum stays as the gameplay reference (grip point, LAN
	# sync); what players see is the bending rope that follows it.
	pendulum.visible = false
	vine_meshes.append(pendulum)
	var rope := VINE_ROPE.new()
	add_child(rope)
	rope.setup(anchor, VINE_LENGTH)
	vine_ropes.append(rope)
	return vine_anchors.size() - 1

func _grow_vine_tree(anchor: Vector3) -> void:
	var side := signf(anchor.z)
	var bark := Color("#5a454d")
	var roots := Vector3(side * 10.6, 0, anchor.z + side * 1.8)
	var fork := Vector3(side * 8.2, 6.9, anchor.z + side * 0.9)
	var elbow := Vector3(side * 4.2, 7.05, anchor.z)
	_branch(roots, fork, 0.98, bark)
	_branch(fork, elbow, 0.63, bark)
	_branch(elbow, anchor, 0.36, bark)
	_branch(anchor, anchor + Vector3(-side * 3.7, 1.6, -side * 2.4), 0.23, bark)
	_branch(elbow, elbow + Vector3(-side * 2.2, 2.1, side * 3.3), 0.24, bark)
	_branch(fork, fork + Vector3(side * 0.9, 3.1, -side * 2.4), 0.35, bark)
	_branch(anchor + Vector3.UP * 0.25, anchor + Vector3.DOWN * 0.10, 0.105, Color("#627c42"))

func _build_jungle_canopy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2907
	var leaves := SphereMesh.new()
	leaves.radius = 1.0
	leaves.height = 2.0
	leaves.radial_segments = 12
	leaves.rings = 7
	for row in range(7):
		for column in range(5):
			var x := -10.0 + column * 5.0
			var z := -15.0 + row * 5.0
			var at := Vector3(x + rng.randf_range(-0.45, 0.45), rng.randf_range(8.4, 9.4), z + rng.randf_range(-0.45, 0.45))
			var crown := _mesh(leaves, at, Color("#255b55").lerp(Color("#5a9f73"), rng.randf()))
			crown.scale = Vector3(rng.randf_range(3.65, 4.25), rng.randf_range(1.15, 1.8), rng.randf_range(3.65, 4.25))
			crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _branch(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var wood := CylinderMesh.new()
	wood.top_radius = radius * 0.55
	wood.bottom_radius = radius
	wood.height = from.distance_to(to)
	wood.radial_segments = 9
	var piece := _mesh(wood, (from + to) * 0.5, color)
	piece.quaternion = Quaternion(Vector3.UP, from.direction_to(to))
	(piece.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL

func _tree(at: Vector3, rng: RandomNumberGenerator) -> void:
	var crown := Color("#32795f") if arena_kind == "jungle" else Color("#476d63")
	ART.tree(self, at, rng.randf_range(4.3, 6.1), crown, rng.randi())

func _swing_vine(vine: int, dt: float, drive: Vector2) -> void:
	var angle := vine_angles[vine]
	var rate := vine_rates[vine]
	var heading := drive.normalized()
	var stroke := smoothstep(-0.13, 0.10, rate.dot(heading))
	var room := 1.0 - smoothstep(0.05, 0.42, angle.dot(heading))
	# Pump in the input direction, then let gravity carry the return stroke.
	var pump := drive.limit_length() * VINE_THRUST * stroke * room
	var magnitude := angle.length()
	var restoring := angle.normalized() * (sin(magnitude) * VINE_RESTORE
		+ smoothstep(0.39, VINE_MAX_ANGLE, magnitude) * 1.75)
	var drag := 0.27 if vine_riders[vine] >= 0 else 0.56
	rate = (rate + (pump - restoring - rate * drag) * dt).limit_length(1.8)
	angle += rate * dt
	if angle.length_squared() > VINE_MAX_ANGLE * VINE_MAX_ANGLE:
		angle = angle.limit_length(VINE_MAX_ANGLE)
		var outward := angle.normalized()
		rate -= outward * maxf(rate.dot(outward), 0.0)
	vine_angles[vine] = angle
	vine_rates[vine] = rate
	var swing_angle := angle.length()
	var axis := angle.normalized()
	var up := Vector3(-axis.x * sin(swing_angle), cos(swing_angle), -axis.y * sin(swing_angle))
	_pose_vine(vine, Quaternion(Vector3.UP, up))


func _seat_vine_rider(vine: int, index: int, drive: Vector2, dt: float) -> void:
	var athlete := roster[index]
	if not drive.is_zero_approx():
		var yaw := atan2(-drive.x, -drive.y)
		athlete.rotation.y = lerp_angle(athlete.rotation.y, yaw, 1.0 - exp(-7.5 * dt))
	var forward := Vector2(-athlete.basis.z.x, -athlete.basis.z.z).normalized()
	var right := Vector2(-forward.y, forward.x)
	var angle := vine_angles[vine]
	athlete.rotation.x = lerpf(athlete.rotation.x, 0.18 + angle.dot(forward) * 0.47, 1.0 - exp(-12.0 * dt))
	athlete.rotation.z = lerpf(athlete.rotation.z, angle.dot(right) * 0.28, 1.0 - exp(-12.0 * dt))
	athlete.position = _vine_tip(vine) - athlete.basis * VINE_GRIP
	var travel := vine_rates[vine].dot(forward)
	if absf(travel) > 0.25:
		var stroke := 1 if travel > 0.0 else -1
		if vine_swing_signs[vine] != stroke:
			vine_swing_signs[vine] = stroke
			_play_vine_swing(0 if stroke > 0 else 1)


func _tick_vine(index: int, dt: float, grab: bool, jump_pressed: bool, drive: Vector3) -> bool:
	var vine := vine_riders.find(index)
	if vine >= 0:
		if not grab or jump_pressed or knock_time[index] > 0.0:
			var rate := vine_rates[vine]
			var momentum := Vector3(rate.x, 0, rate.y) * VINE_LENGTH
			if jump_pressed and not drive.is_zero_approx():
				var heading := drive.normalized()
				var swing_speed := momentum.dot(heading)
				momentum = heading * clampf(VINE_JUMP_DRIVE + swing_speed * 0.45, 7.6, 10.2) \
					+ (momentum - heading * swing_speed).limit_length(2.0)
			movement_velocity[index] = momentum.limit_length(10.2)
			last_vine[index] = vine
			_release_vine(index)
			return false
		var input := Vector2(drive.x, drive.z)
		_swing_vine(vine, dt, input)
		_seat_vine_rider(vine, index, input, dt)
		return true
	if roster[index].position.y <= 0.05:
		last_vine.erase(index)
	if grab and not jump_pressed and roster[index].position.y > 0.25 and knock_time[index] <= 0.0:
		var nearest := -1
		var reach := 1.35
		for candidate in vine_riders.size():
			if vine_riders[candidate] >= 0 or int(last_vine.get(index, -1)) == candidate:
				continue
			var grip := _vine_tip(candidate)
			var distance := grip.distance_to(roster[index].to_global(VINE_GRIP))
			if distance < reach:
				nearest = candidate
				reach = distance
		if nearest >= 0:
			vine_riders[nearest] = index
			var momentum: Vector3 = movement_velocity[index]
			var incoming := Vector2(momentum.x, momentum.z) / VINE_LENGTH
			vine_rates[nearest] = vine_rates[nearest].lerp(incoming, 0.50).limit_length(1.8)
			_seat_vine_rider(nearest, index, Vector2(drive.x, drive.z), dt)
			return true
	return false

func _vine_takeoff_speed(index: int) -> float:
	var actor := roster[index]
	var velocity: Vector3 = movement_velocity[index]
	var source := int(last_vine.get(index, -1))
	for candidate in vine_riders.size():
		if candidate == source or vine_riders[candidate] >= 0:
			continue
		var gap := _vine_tip(candidate) - actor.position - actor.basis * VINE_GRIP
		var horizontal := Vector3(gap.x, 0.0, gap.z)
		var approach := velocity.dot(horizontal.normalized())
		if approach < 4.0 or velocity.normalized().dot(horizontal.normalized()) < 0.85:
			continue
		var travel := clampf(horizontal.length() / approach, 0.28, 0.78)
		var grip_delta := gap.y
		return clampf(grip_delta / travel + 0.5 * _jump_gravity() * travel, 3.0, 6.6)
	return VINE_JUMP_SPEED


func _vine_local_drive() -> Vector3:
	if pause_menu.is_open():
		return Vector3.ZERO
	var keys := KEYS.move("basquete")
	return Vector3(keys.x, 0, keys.y).rotated(Vector3.UP, view_yaw)

func _tick_jump(dt: float, jumping: bool) -> void:
	var was_riding := _riding_vine(0)
	if _tick_vine(0, dt, not pause_menu.is_open() and KEYS.held("basquete", "cipo"), jumping and not jump_held, _vine_local_drive()):
		jump_height = roster[0].position.y
		jump_held = jumping
		return
	if was_riding:
		jump_speed = _vine_takeoff_speed(0) if jumping and not jump_held else 5.0
	# Charged jump: holding the key charges it (the bar beside the rim),
	# letting go jumps, higher the longer it was held (mecanicas_1p.gd);
	# Cancelar drops the charge.
	var grounded: bool = jump_height <= 0.0 and knock_time[0] <= 0.0 and boost_support[0] <= 0.0 and not was_riding
	if jumping and not jump_held and grounded:
		jump_charge = 0.0
		jump_charge_cancelled = false
	if jump_charge >= 0.0:
		if not pause_menu.is_open() and KEYS.held("basquete", "cancelar"):
			jump_charge_cancelled = true
		if not grounded or jump_charge_cancelled:
			jump_charge = -1.0
		elif jumping:
			jump_charge += dt
		else:
			var held := jump_charge
			jump_charge = -1.0
			if _spend_energy(0, 0.12):
				jump_speed = _charged_takeoff(0, held)
	jump_held = jumping
	jump_height = maxf(0.0, jump_height + jump_speed * dt - 0.5 * _jump_gravity() * dt * dt)
	jump_speed = jump_speed - _jump_gravity() * dt if jump_height > 0.0 else 0.0
	roster[0].position.y = jump_height

func _award_basket() -> void:
	if basket_display_left > 0.0 or flight_kind == "scored":
		return
	owner_index = -1
	steal_attempts.clear()
	catch_attempts.clear()
	_basket_sound(SCORE_AUDIO)
	var was_dunk := dunk_actor >= 0
	_feel.trigger(0.24 if was_dunk else (0.14 if shot_value >= 3 else 0.08),
		0.14 if was_dunk else (0.07 if shot_value >= 3 else 0.03),
		0.055 if was_dunk else 0.0,
		Haptics.Kind.HEAVY if was_dunk else Haptics.Kind.GOAL,
		1.0, session != null)
	score[shot_team] += shot_value
	message = "Cesta de %d pontos!" % shot_value
	if chaos != null:
		chaos.on_basket(shot_team, shot_value, shot_shooter)
	_attributes_on_basket(shot_team)
	basket_display_left = BASKET_DISPLAY_TIME
	ball_velocity = Vector3(ball_velocity.x * 0.28, clampf(ball_velocity.y * 0.26, -2.0, -0.8), ball_velocity.z * 0.28)
	flight_kind = "scored"
	_update_view()
	_update_hud()

var view_hands: Array[MeshInstance3D] = []
var view_feet: Array[Node3D] = []
var view_shoes: Array[Node3D] = []
var view_action_weight := 0.0
var view_feet_weight := 0.0
var view_dunk_weight := 0.0
var view_arm_weight := 0.0
const VIEW_RELEASE_TIME := 0.36
var view_release_start := PackedVector3Array()
var view_arms: Array[ATHLETE_ARM] = []
var view_fp_arms: Array[FP_VIEW_ARM] = []
var release_motion: float = 0.0
var release_style: String = ""
const CHARGE_BOLT := preload("res://game/ui/recanto/charge_bolt.gd")
## First-person mechanics (dribble in view, charged jump, the shot's power
## window, the aimed poke) and their meters beside the rim.
const MEC := preload("res://game/basketball/mecanicas_1p.gd")
const ARC_METER := preload("res://game/ui/recanto/medidor_arco.gd")
var shot_arc: ARC_METER
var jump_bar: ARC_METER
## Seconds the local player has held the jump (-1 when not charging).
var jump_charge := -1.0
var jump_charge_cancelled := false
## How much the local view draws the dribble in front of the eyes (0..1).
var view_dribble_weight := 0.0
## The drawn ball's spin (rad/s, world axis): backspin in a shot or a pass,
## rolling on the floor (mecanicas_1p.gd spin).
var ball_spin := Vector3.ZERO
## The streak behind a shot (yellow) or a pass (cream) in flight.
var ball_trail: CPUParticles3D
var ball_trail_paint: StandardMaterial3D
## How much the local view shows the defensive stance (0..1).
var view_defense_weight := 0.0
## A first-person shot leaves from the set point; the drawn ball slides from
## where it was held onto the real path over SHOT_RELEASE_EASE seconds.
const SHOT_RELEASE_EASE := 0.14
var shot_release_from := Vector3.ZERO
var shot_release_left := 0.0
var charge_meter: CHARGE_BOLT
var result_card: PanelContainer
var result_score: Label
## Box of the match messages (feedback); hidden while there is none.
var message_box: Control
## Command card of the bottom-left corner and its F1 sheet (painel_comandos.gd).
var painel: PainelComandos
var pause_menu: PauseMenu
const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PAUSE_SCENE = preload("res://game/ui/pause_menu.tscn")

const MODEL_HANDS := [preload("res://game/avatar/model_hand_right.res"), preload("res://game/avatar/model_hand_left.res")]
## First-person shoes, index 0 = screen left. The meshes are named in the
## model's mirrored convention (like MODEL_HANDS and the skeleton's bones), so
## the "right" mesh is the athlete's left shoe; swapped, both toes pointed in.
const MODEL_SHOES := [preload("res://game/avatar/model_shoe_right.res"), preload("res://game/avatar/model_shoe_left.res")]
# Each sculpted MODEL_HANDS mesh has its own local origin somewhere inside the
# palm, not at the wrist opening. These offsets were measured directly from
# the mesh geometry (the centroid of the narrow wrist-cap cross-section closest
# to the mesh's local -Y extent) so that cap lands exactly on the forearm's
# wrist joint (ATHLETE_ARM.WRIST ahead of the hand node along local Y) instead
# of floating away from it and leaving a visible gap/stub.
const MODEL_HAND_WRIST_OFFSET := [
	Vector3(0.0096, -0.0049, 0.0068), # model_hand_right.res
	Vector3(-0.0116, -0.0056, 0.0053), # model_hand_left.res
]

func _add_view_model_part(parent: Node3D, mesh: Mesh, local_offset := Vector3.ZERO, material: Material = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = local_offset
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _build_view_hands() -> void:
	var appearance: Dictionary = lan_looks[local_slot].avatar
	var cleaned_look: Dictionary = AVATAR_LOOK.clean(appearance)
	var tint: Color = cleaned_look.skin
	var wrist_item: String = cleaned_look.equipped.get("pulsos", "")
	var wrist_part := ""
	var wrist_colors: Array = []
	if not wrist_item.is_empty():
		var item_def: Dictionary = AVATAR_LOOK.CATALOG.get(wrist_item, {})
		wrist_part = String(item_def.get("part", wrist_item))
		wrist_colors = item_def.get("colors", [Color("#30354b")])
	var animator := ATHLETE_MOTION.from_rig(rigs[local_slot])
	var use_new_model: bool = animator != null and animator.experimental_skeleton != null
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var mesh := _new_hand(camera, side, tint, 0.11, true)
		for part in mesh.find_children("*", "MeshInstance3D", true, false):
			part.hide()
		view_hands.append(mesh)
		var arm := ATHLETE_ARM.new(camera, mesh, AVATAR_LOOK.shirt_color(arm_looks[local_slot]), true)
		# Hide rigid arm pieces; the seamless 3-bone skinned FP_VIEW_ARM renders the full arm+hand.
		for part in [arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint, arm.wrist_joint]:
			part.hide()
		view_arms.append(arm)
		var fp_arm := FP_VIEW_ARM.new()
		fp_arm.name = "FPViewArm_%d" % i
		camera.add_child(fp_arm)
		fp_arm.setup(side, arm.wrist_offset, mesh.material_override, mesh, wrist_part, wrist_colors)
		view_fp_arms.append(fp_arm)
		arm.pose(mesh, Vector3(side * 0.29, -0.75, 0.13),
			Vector3(side * 0.35, -0.58, -0.65), Vector3(side * 0.36, -0.86, 0.25), 2.02)
		var wrist := mesh.position - mesh.basis.y * arm.wrist_offset
		fp_arm.update_pose(arm.shoulder_position, arm.elbow_joint.position, wrist, mesh.basis, true, 0.0, 0.0)
		var foot := Node3D.new()
		camera.add_child(foot)
		var shoe := Node3D.new()
		foot.add_child(shoe)
		view_shoes.append(shoe)
		if use_new_model:
			var shoe_material := ShaderMaterial.new()
			shoe_material.shader = preload("res://game/avatar/athlete_palette.gdshader")
			var original_shoe := MODEL_SHOES[i].surface_get_material(0) as StandardMaterial3D
			if original_shoe != null:
				shoe_material.set_shader_parameter("atlas", original_shoe.albedo_texture)
			shoe_material.set_shader_parameter("shoe_tone", AVATAR_LOOK.shoe_color(arm_looks[local_slot]))
			shoe_material.set_shader_parameter("recolor_shoe_only", true)
			_add_view_model_part(shoe, MODEL_SHOES[i], Vector3.ZERO, shoe_material)
			(shoe.get_child(0) as Node3D).rotation.y = PI
		else:
			_view_foot_piece(foot, Vector3(0, 0.12, 0.052), Vector3(0.046, 0.155, 0.047), tint)
			_view_foot_piece(foot, Vector3(0, 0.041, 0.04), Vector3(0.055, 0.070, 0.054), Color("#fff3da"))
			var shoe_color := AVATAR_LOOK.shirt_color(arm_looks[local_slot])
			_view_foot_piece(shoe, Vector3(0, -0.015, 0.037), Vector3(0.068, 0.070, 0.073), shoe_color.darkened(0.20))
			_view_foot_piece(shoe, Vector3(0, -0.028, -0.058), Vector3(0.078, 0.061, 0.130), shoe_color)
			_view_foot_piece(shoe, Vector3(0, -0.038, -0.134), Vector3(0.071, 0.046, 0.057), shoe_color.lightened(0.14))
			_view_foot_piece(shoe, Vector3(0, -0.076, -0.047), Vector3(0.083, 0.022, 0.148), Color("#fff3da"))
			_view_foot_piece(shoe, Vector3(0, -0.090, -0.047), Vector3(0.081, 0.012, 0.144), Color("#2a2d41"))
			_view_foot_piece(shoe, Vector3(0, 0.019, -0.042), Vector3(0.043, 0.022, 0.061), shoe_color.darkened(0.25))
			for lace in range(4):
				_view_foot_piece(shoe, Vector3(0, 0.039 - float(lace) * 0.004, -0.019 - float(lace) * 0.020),
					Vector3(0.042 - float(lace) * 0.002, 0.006, 0.006), Color("#fff3da"))
		foot.hide()
		view_feet.append(foot)

func _view_foot_piece(parent: Node3D, at: Vector3, radii: Vector3, tint: Color) -> void:
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 16
	shape.rings = 8
	var piece := _mesh(shape, Vector3.ZERO, tint)
	piece.reparent(parent, false)
	piece.position = at
	piece.scale = radii
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _update_view_feet(hanging: bool, finishing: bool, vine_flight: bool, recovering: bool, dt: float) -> void:
	var show_feet := (hanging or vine_flight) and not recovering
	view_feet_weight = lerpf(view_feet_weight, 1.0 if show_feet else 0.0,
		1.0 - exp(-(28.0 if recovering else 12.0) * dt))
	var vertical := jump_speed if local_slot == 0 else float(air_speed[local_slot])
	if session != null and not session.hosting and local_slot < net_motion.size():
		vertical = float(net_motion[local_slot].y)
	var dunk_phase := clampf(1.0 - dunk_left / DUNK_REACH_TIME, 0.0, 1.0)
	var tuck := 0.72 if hanging else smoothstep(-4.0, 4.0, vertical)
	if finishing:
		tuck = lerpf(0.76, 0.16, smoothstep(0.44, 1.0, dunk_phase))
	var swing := Vector3.ZERO
	if hanging:
		var rate := vine_rates[vine_riders.find(local_slot)]
		swing = Vector3(rate.x, 0, rate.y).rotated(Vector3.UP, -camera_yaw).limit_length()
	for i in view_feet.size():
		var foot := view_feet[i]
		foot.visible = not developer_third_person and view_feet_weight > 0.08
		if not foot.visible:
			continue
		var side := -1.0 if i == 0 else 1.0
		var stagger := side * (0.065 + tuck * 0.10)
		var stride := stagger + swing.x * side * 0.045
		foot.position = Vector3(side * (0.15 + tuck * 0.022) - swing.x * 0.09,
			lerpf(-1.37, -0.90 + tuck * 0.16 + stride * 0.58, view_feet_weight),
			lerpf(-0.40, -0.77 - tuck * 0.27 + swing.z * 0.13 + stride, view_feet_weight))
		var pitch := lerpf(0.22, 0.78, tuck) + stride * 0.28 + swing.z * 0.10
		foot.rotation = Vector3(pitch, -side * 0.10, side * 0.09)

func _new_hand(parent: Node3D, side: float, tint: Color, radius: float, first_person := false) -> ATHLETE_HAND:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = tint
	skin.roughness = 0.76
	var hand := ATHLETE_HAND.new()
	parent.add_child(hand)
	hand.setup(side, radius, skin)
	if first_person:
		# The player's own hands, seen up close: natural matte skin with a subtle rim
		# so fingers and knuckles read crisply while keeping the exact body skin tone.
		skin.roughness = 0.62
		skin.rim_enabled = true
		skin.rim = 0.14
		skin.rim_tint = 0.25
		for part in hand.find_children("*", "MeshInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return hand

func _held_position() -> Vector3:
	if _riding_vine(local_slot) or (last_vine.has(local_slot) and _air_carry(local_slot) and shot_charge < 0.0 and pass_charge < 0.0):
		return roster[local_slot].to_global(VINE_CARRY)
	if developer_third_person:
		var guard_side := _guard_side(local_slot, preferred_hand)
		var offset := Vector3(preferred_hand * 0.24, BALL_HOLD.y, BALL_HOLD.z)
		if protecting:
			offset = GRIP.center(guard_side, Vector3.FORWARD)
		elif shot_charge >= 0.0:
			var lift := smoothstep(0.0, 0.36, shot_charge)
			offset = _shot_ball(preferred_hand, lift)
		elif pass_charge >= 0.0:
			offset = Vector3(0.04, BALL_PASS_Y, lerpf(-0.36, -0.44, clampf(pass_charge / 0.35, 0.0, 1.0)))
		elif _air_carry(local_slot):
			offset = Vector3(preferred_hand * 0.24, BALL_HOLD.y, BALL_HOLD.z)
		elif owner_index == local_slot:
			# The third-person dribble moves the ball itself (_step_dribble).
			return ball.position
		return roster[local_slot].position + offset.rotated(Vector3.UP, roster[local_slot].rotation.y)
	if protecting:
		return camera.to_global(Vector3(_guard_side(local_slot, preferred_hand) * 0.40, -0.65, -0.55))
	if shot_charge >= 0.0:
		# Both hands on the ball near the middle of the view, rising from the
		# chest to the set point (mecanicas_1p.gd view_shot).
		var lift := smoothstep(0.0, 0.36, shot_charge)
		return camera.to_global(MEC.view_shot(lift, preferred_hand))
	if pass_charge >= 0.0:
		return camera.to_global(Vector3(0.0, -0.37, lerpf(-0.59, -0.76, smoothstep(0.0, 0.35, pass_charge))))
	if _air_carry(local_slot):
		return roster[local_slot].position + Vector3(preferred_hand * 0.26, 1.10, -0.36).rotated(Vector3.UP, view_yaw)
	return roster[local_slot].position + _dribble_offset(local_slot).rotated(Vector3.UP, view_yaw)

func _start_view_release(kind: String) -> void:
	release_style = kind
	release_motion = VIEW_RELEASE_TIME
	view_release_start.clear()
	for hand in view_hands:
		view_release_start.append(hand.position)

func _rebound_in_flight() -> bool:
	if session != null and not session.hosting:
		return net_rebound
	return owner_index < 0 and flight_kind in ["shot", "loose"] and ball_velocity.y < 0.0 and ball.position.y > 0.75

func _airborne_rebound(index: int) -> bool:
	return _rebound_in_flight() and roster[index].position.y > 0.12

func _receive_surface(side: float, rebound: bool) -> Vector3:
	return Vector3(side * 0.52, -0.80, 0.30).normalized() if rebound else _chest_pass_surface(side)

func _receive_weight(index: int) -> float:
	if owner_index >= 0 or opening_tip or index == pass_thrower or _ball_in_basket():
		return 0.0
	var rebound := _airborne_rebound(index)
	if index != pass_target and not catch_attempts.has(index) and not rebound:
		return 0.0
	var actor := roster[index]
	# LAN interpolation trails the snapshot and can hide the entire anticipation on a fast pass.
	var incoming := to_global(net_ball) if session != null and not session.hosting else ball.global_position
	var center := actor.to_local(incoming)
	var toward := (actor.global_position + Vector3.UP * clampf(center.y, 0.65, 1.35)) - incoming
	if rebound:
		return (1.0 - smoothstep(0.42, 1.15, Vector2(center.x, center.z).length())) * smoothstep(0.65, 1.2, center.y) * (1.0 - smoothstep(1.65, 2.1, center.y))
	if ball_velocity.dot(toward) <= 0.0:
		return 0.0
	return smoothstep(0.08, 0.36, -center.z) * (1.0 - smoothstep(0.65, 2.35, toward.length()))

func _begin_receive_carry() -> void:
	receive_carry_from = ball_visual.global_position
	receive_carry_left = RECEIVE_CARRY_TIME

func _update_receive_carry(dt: float) -> void:
	if owner_index < 0:
		receive_carry_left = 0.0
	var blend := smoothstep(0.0, RECEIVE_CARRY_TIME, receive_carry_left)
	ball_visual.global_position = ball.global_position.lerp(receive_carry_from, blend)
	receive_carry_left = maxf(receive_carry_left - dt, 0.0)

## The streak behind a ball in flight: small glowing beads left in the world
## where the ball passed, fading out (mecanicas_1p.gd trail_time).
func _build_ball_trail() -> void:
	ball_trail = CPUParticles3D.new()
	ball_trail.local_coords = false
	ball_trail.emitting = false
	ball_trail.amount = 48
	ball_trail.lifetime = MEC.trail_time()
	ball_trail.direction = Vector3.ZERO
	ball_trail.spread = 0.0
	ball_trail.gravity = Vector3.ZERO
	ball_trail.initial_velocity_min = 0.0
	ball_trail.initial_velocity_max = 0.0
	var bead := SphereMesh.new()
	bead.radius = BALL_RADIUS * 0.36
	bead.height = BALL_RADIUS * 0.72
	bead.radial_segments = 8
	bead.rings = 4
	ball_trail.mesh = bead
	ball_trail_paint = StandardMaterial3D.new()
	ball_trail_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball_trail_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball_trail_paint.vertex_color_use_as_albedo = true
	ball_trail.material_override = ball_trail_paint
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.5))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	ball_trail.color_ramp = fade
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.15))
	ball_trail.scale_amount_curve = shrink
	add_child(ball_trail)

## The ball as it looks in flight, on every screen: it spins (backspin in a
## shot or pass, rolling on the floor) and leaves a streak.
func _update_ball_look(dt: float) -> void:
	var host_side: bool = session == null or session.hosting
	var kind: String = flight_kind if host_side else court_release_kind
	var loose := owner_index < 0 and not _ball_in_basket()
	var velocity := ball_velocity
	var on_floor := ball.position.y <= BALL_RADIUS + 0.03
	var target := Vector3.ZERO
	if loose and on_floor:
		target = MEC.spin(velocity, "roll", BALL_RADIUS)
	elif loose and kind in ["shot", "pass"]:
		target = MEC.spin(velocity, kind, BALL_RADIUS)
	elif loose:
		target = ball_spin * 0.98
	ball_spin = ball_spin.lerp(target, 1.0 - exp(-14.0 * dt))
	var turn := ball_spin.length() * dt
	if turn > 0.0001:
		ball_visual.global_basis = (Basis(ball_spin.normalized(), turn) * ball_visual.global_basis).orthonormalized()
	# The streak trails a little behind the ball. Close by and flying straight
	# away from the eyes (the player's own shot) it would sit between the eyes
	# and the ball, covering it: it waits until the ball is farther off.
	var clear := true
	if camera != null:
		var to_ball := ball_visual.global_position - camera.global_position
		var away := velocity.normalized().dot(to_ball.normalized()) if velocity.length() > 0.1 and to_ball.length() > 0.01 else 0.0
		# Never right at the eyes (the ball easing out of the hands after a shot).
		clear = to_ball.length() > 1.2 and (to_ball.length() > 3.0 or away < 0.6)
	var streak := loose and kind in ["shot", "pass"] and not on_floor and clear and velocity.length() >= MEC.trail_min_speed()
	ball_trail.emitting = streak
	ball_trail.global_position = ball_visual.global_position - velocity.normalized() * BALL_RADIUS * 1.6
	ball_trail.color = VISUAL.YELLOW if kind == "shot" else VISUAL.CREAM

func _animate_hands(dt: float) -> void:
	_update_ball_look(dt)
	_update_receive_carry(dt)
	if shot_release_left > 0.0:
		ball_visual.global_position = ball.global_position.lerp(shot_release_from, smoothstep(0.0, SHOT_RELEASE_EASE, shot_release_left))
		shot_release_left = maxf(0.0, shot_release_left - dt)
	release_motion = maxf(release_motion - dt, 0.0)
	var holding := owner_index == local_slot
	var dribbling := holding and not protecting and shot_charge < 0.0 and pass_charge < 0.0 and not _air_carry(local_slot) and not _riding_vine(local_slot)
	var downward_look := smoothstep(0.16, 0.62, -camera.rotation.x)
	# First person: the dribble is drawn in front of the eyes, low on the
	# hand's side (it would sit below the view at the hip), the hand pushing
	# it; others see the real dribble (mecanicas_1p.gd view_dribble). Looking
	# down, the real one is in view and takes over.
	var draw_dribble := dribbling and not developer_third_person
	view_dribble_weight = lerpf(view_dribble_weight, (1.0 - downward_look) if draw_dribble else 0.0, 1.0 - exp(-MEC.view_ease() * dt))
	if view_dribble_weight > 0.001 and holding:
		var drawn := camera.to_global(MEC.view_dribble(_dribble(), clampf(visible_hand / DRIBBLE_WIDTH, -1.0, 1.0)))
		ball_visual.global_position = ball_visual.global_position.lerp(drawn, view_dribble_weight)
	var velocity: Vector3 = movement_velocity[local_slot]
	if session != null and not session.hosting and local_slot < net_motion.size():
		velocity = net_motion[local_slot]
	var running := smoothstep(WALK_SPEED + 0.15, RUN_SPEED - 0.45, Vector2(velocity.x, velocity.z).length())
	var reaching := opening_tip and roster[local_slot].position.y > 0.12
	var finishing := dunk_actor == local_slot and (dunk_left > 0.0 or (court_release_kind == "dunk" and court_release_left > 0.0))
	var releasing := release_motion > 0.0 and release_style in ["shot", "pass"]
	var receiving := _receive_weight(local_slot)
	var rebound := _airborne_rebound(local_slot)
	var resting_arms := not holding and not _riding_vine(local_slot) and not finishing and not reaching and not releasing and receiving <= 0.0
	# Defensive stance: holding Proteger/marcar without the ball opens both
	# arms wide in front of the eyes (mecanicas_1p.gd view_defense).
	var stance := resting_arms and bool(lan_input().get("guard", false)) and not developer_third_person
	view_defense_weight = lerpf(view_defense_weight, 1.0 if stance else 0.0, 1.0 - exp(-MEC.defense_ease() * dt))
	for i in range(view_hands.size()):
		var side := -1.0 if i == 0 else 1.0
		var step := sin(gait_phase[local_slot] * TAU + i * PI)
		var pace := clampf(movement_velocity[local_slot].length() * 0.12, 0.0, 0.7)
		var target := Vector3(side * 0.33, -0.60 + step * pace * 0.045, -0.62 + step * pace * 0.10)
		var bend := Vector3(side * 0.18, -0.91, -0.12)
		var wrist := Vector3.ZERO
		var grip_axis := Vector3.ZERO
		var palm_normal := Vector3(-side, 0, 0)
		var fingers := Vector2(0.24, 0.42)
		var shoulder_glide := Vector3.ZERO
		var bend_strength := 0.85
		if _riding_vine(local_slot):
			if side > 0.0 or owner_index != local_slot:
				target = camera.to_local(_vine_hand_target(local_slot)) + Vector3(side * 0.045, 0, 0)
				bend = Vector3(side * 0.83, -0.18, 0.45)
				palm_normal = target.direction_to(camera.to_local(_vine_hand_target(local_slot)))
				fingers = Vector2(0.95, 0.16)
			else:
				target = camera.to_local(ball.global_position) + Vector3(0.09, -0.28, 0.02)
				palm_normal = target.direction_to(camera.to_local(ball.global_position))
				fingers = Vector2(0.44, 0.62)
		elif dunk_actor == local_slot and (dunk_left > 0.0 or (court_release_kind == "dunk" and court_release_left > 0.0)):
			var phase := clampf(1.0 - dunk_left / DUNK_REACH_TIME, 0.0, 1.0)
			var extension := smoothstep(0.10, 0.72, phase)
			var roll := smoothstep(0.56, 1.0, phase)
			var recover := 0.0 if dunk_left > 0.0 else smoothstep(0.0, 0.62, 1.0 - court_release_left / 0.64)
			var hold := 1.0 - recover
			if side < 0.0:
				var rim := _hoop(shot_team)
				var front := Vector3(0, 0, -signf(rim.z))
				var ball_contact := ball.global_position if dunk_left > 0.0 else to_global(rim + Vector3.UP * (0.32 - 0.18 * recover) + front * recover * 0.30)
				var grip := camera.to_local(ball_contact)
				var surface := Vector3(-0.57, lerpf(-0.78, 0.73, roll), 0.49).normalized()
				var reach := grip + surface * (BALL_RADIUS + 0.045)
				target = target.lerp(reach, hold)
				palm_normal = -surface
				grip_axis = Vector3.UP.lerp(Vector3(0.28, -0.50, -0.82), roll).normalized()
				fingers = Vector2(lerpf(0.52, 0.08, roll), 0.76)
				bend = bend.lerp(Vector3(-0.96, -0.52, 0.25), hold)
				shoulder_glide = Vector3(-0.10, 0.24, -0.27) * extension * hold
				bend_strength = 1.8
			else:
				var counterbalance := Vector3(lerpf(0.37, 0.57, extension), lerpf(-0.20, -0.52, roll), -0.61)
				target = target.lerp(counterbalance, hold)
				bend = bend.lerp(Vector3(0.77, -0.57, -0.12), hold)
				fingers = Vector2(0.16, 0.68)
			if i < view_release_start.size():
				target = view_release_start[i].lerp(target, smoothstep(0.0, 0.24, phase))
		elif owner_index == local_slot:
			var held := camera.to_local(ball.position)
			if protecting:
				var guard_side := _guard_side(local_slot, preferred_hand)
				var surface_normal := GRIP.normal(side, guard_side, Vector3.FORWARD)
				target = held + surface_normal * (BALL_RADIUS + 0.11)
				grip_axis = GRIP.palm_axis(surface_normal)
				palm_normal = -surface_normal
				fingers = Vector2(0.46, 0.68)
				bend = Vector3(side * 0.42, -0.74, 0.12)
			elif shot_charge >= 0.0 or pass_charge >= 0.0:
				if shot_charge >= 0.0:
					var shooting_hand := side == preferred_hand
					var surface := Vector3(side * 0.27, -0.76, 0.72) if shooting_hand else Vector3(side * 0.94, 0.08, -0.41)
					surface = surface.normalized()
					target = held + surface * (BALL_RADIUS + 0.045)
					palm_normal = -surface
					var finger_direction := Vector3.UP + Vector3.FORWARD * (0.23 if shooting_hand else 0.12)
					grip_axis = (finger_direction - surface * surface.dot(finger_direction)).normalized()
					bend = Vector3(side * 0.36, -0.88, 0.12) if shooting_hand else Vector3(side * 0.76, -0.59, 0.14)
					shoulder_glide = Vector3(side * 0.03, 0.04, -0.17)
					fingers = Vector2(0.28 if shooting_hand else 0.21, 0.74)
				else:
					var surface := _chest_pass_surface(side)
					target = held + surface * (BALL_RADIUS + 0.045)
					bend = Vector3(side * 0.66, -0.55, 0.10)
					palm_normal = -surface
					grip_axis = Vector3.UP.slide(surface).normalized()
					fingers = Vector2(0.38, 0.72)
			elif last_vine.has(local_slot) and _air_carry(local_slot):
				if side < 0.0:
					target = held + Vector3(0.09, -0.28, 0.02)
					palm_normal = target.direction_to(held)
					fingers = Vector2(0.44, 0.62)
				else:
					target = Vector3(0.46, -0.20, -0.60)
					fingers = Vector2(0.19, 0.69)
			elif _air_carry(local_slot):
				target = held + Vector3(side * 0.29, -0.08, 0.02)
				bend = Vector3(side * 0.34, -0.82, 0.08)
				palm_normal = target.direction_to(held)
				fingers = Vector2(0.44, 0.65)
			elif (i == 1) == (_dribble_side() > 0.0):
				var bounce := _dribble()
				var push := smoothstep(0.95, 0.45, bounce)
				var ball_cam := camera.to_local(ball_visual.global_position)
				var view_from_body := camera.global_basis.inverse() * roster[local_slot].global_basis
				# Smooth C1 monotonic curve: rides the ball 1-to-1 near the top (0.68..1.0),
				# actively pushes it downward, and smoothly poises around 0.56 while the
				# ball bounces off the floor — fluid rhythm with zero stalls or clipping.
				var wait_floor := 0.56 + 0.14 * bounce
				var h_smax := clampf(0.5 + 0.5 * (wait_floor - bounce) / 0.12, 0.0, 1.0)
				var follow_bounce := lerpf(bounce, wait_floor, h_smax) + 0.12 * h_smax * (1.0 - h_smax)
				var body_surface := (view_from_body * Vector3(side * 0.08, 1.0, 0.24)).normalized()
				var view_surface := Vector3(side * 0.10, 0.96, 0.24).normalized()
				var surface := body_surface.slerp(view_surface, view_dribble_weight).normalized()
				# Tilt the wrist smoothly forward-down as the hand pushes the ball.
				var wrist_flick := Vector3(0.0, -0.22 * push * view_dribble_weight, 0.0)
				palm_normal = (-surface + wrist_flick).normalized()
				var body_fwd := camera.global_basis.inverse() * (-roster[local_slot].global_basis.z)
				var view_fwd := Vector3(-side * 0.08, -0.28 * push, -1.0).normalized()
				var finger_hint := body_fwd.lerp(view_fwd, view_dribble_weight)
				grip_axis = finger_hint.slide(palm_normal).normalized()
				# Blend cleanly between the world-space dribble height (when looking down)
				# and the camera-space dribble arc (when looking ahead).
				var hand_side := clampf(visible_hand / DRIBBLE_WIDTH, -1.0, 1.0)
				var view_ball_follow := MEC.view_dribble(follow_bounce, hand_side)
				var world_ball_follow := ball_cam + (view_from_body * Vector3.UP) * maxf(0.0, (follow_bounce - bounce) * (DRIBBLE_APEX - BALL_RADIUS))
				var follow_center := world_ball_follow.lerp(view_ball_follow, view_dribble_weight)
				target = follow_center + surface * (BALL_RADIUS + 0.042)
				bend = view_from_body * _dribble_elbow(side, follow_bounce)
				shoulder_glide = view_from_body * Vector3(side * (0.045 + bounce * 0.05), -push * 0.06, -push * 0.14)
				if view_dribble_weight > 0.001:
					# Generous smooth shoulder advance keeps the entire dribble arc inside
					# natural arm reach without sudden reach-clamping pops.
					var view_glide := Vector3(side * 0.04, 0.14 - push * 0.04, -0.26)
					shoulder_glide = shoulder_glide.lerp(view_glide, view_dribble_weight)
				bend_strength = 1.45
				fingers = Vector2(lerpf(0.14, 0.30, smoothstep(0.56, 0.96, bounce)), 0.72)
			else:
				var actor := roster[local_slot]
				var view_from_body := camera.global_basis.inverse() * actor.global_basis
				var support := camera.to_local(actor.to_global(_dribble_support(local_slot, side)))
				target = Vector3(side * 0.36, -0.85, -0.50).lerp(support, downward_look)
				bend = view_from_body * Vector3(side * 0.78, -0.51, 0.18)
				grip_axis = view_from_body * _dribble_support_axis(side)
				palm_normal = view_from_body * Vector3(-side * 0.12, -0.97, 0.0)
				fingers = Vector2(0.21, 0.66)
				if view_dribble_weight > 0.001:
					# The free arm guards out to its side, palm toward the defense
					# (the shoulder comes forward so the hand reaches into view).
					target = target.lerp(MEC.view_guard(side), view_dribble_weight)
					shoulder_glide = shoulder_glide.lerp(Vector3(side * 0.02, 0.14, -0.24), view_dribble_weight)
					bend = bend.lerp(Vector3(side * 0.80, -0.45, 0.20), view_dribble_weight)
					grip_axis = grip_axis.lerp(Vector3(side * 0.15, 1.0, -0.35).normalized(), view_dribble_weight).normalized()
					palm_normal = palm_normal.lerp(Vector3(side * 0.30, 0.0, -1.0).normalized(), view_dribble_weight).normalized()
					fingers = fingers.lerp(Vector2(0.14, 0.70), view_dribble_weight)
		elif steal_attempts.has(local_slot) and side == _steal_side(local_slot):
			var phase := 1.0 - float(steal_attempts[local_slot]) / SWIPE_TIME
			var ball_local := camera.to_local(ball.position)
			if _raised_block(local_slot):
				target = camera.to_local(roster[local_slot].to_global(_block_hand(side, phase)))
				grip_axis = camera.global_basis.inverse() * Vector3.UP
				shoulder_glide = Vector3(side * 0.05, 0.18, -0.19)
			else:
				target = _swipe_camera_hand(phase, ball_local, side)
				var strike := smoothstep(0.22, 0.52, phase) * (1.0 - smoothstep(0.57, 1.0, phase))
				shoulder_glide = Vector3(side * 0.04, 0.16, -0.23) * strike
			palm_normal = target.direction_to(ball_local)
			fingers = Vector2(0.12, 0.80)
			bend = Vector3(side * lerpf(0.48, 0.34, smoothstep(0.18, 0.72, phase)), -0.76, 0.12)
			wrist = Vector3(0.0, -0.10, -0.04) * smoothstep(0.36, 0.68, phase)
		elif opening_tip and roster[local_slot].position.y > 0.12:
			var reach := camera.to_local(ball.position).limit_length(0.84)
			target = reach + Vector3(side * 0.17, -0.08, 0.0)
			palm_normal = target.direction_to(reach)
			fingers = Vector2(0.13, 0.85)
		elif receiving > 0.0:
			var lead := lerpf(0.035, 0.012, receiving) if rebound else 0.025
			var center := camera.to_local(ball.global_position + ball_velocity * lead)
			var surface := _receive_surface(side, rebound)
			if rebound:
				surface = camera.global_basis.inverse() * (roster[local_slot].global_basis * surface)
			var palm_clearance := 0.025 if rebound else 0.045
			target = target.lerp(center + surface * (BALL_RADIUS + palm_clearance), receiving)
			palm_normal = -surface
			grip_axis = Vector3.UP.slide(surface).normalized()
			fingers = Vector2(0.12, 0.82)
		elif release_motion > 0.0 and release_style in ["shot", "pass"] and i < view_release_start.size():
			var phase := 1.0 - release_motion / VIEW_RELEASE_TIME
			var push := smoothstep(0.0, 0.28, phase)
			var recover := smoothstep(0.48, 1.0, phase)
			var is_shot := release_style == "shot"
			var follow := Vector3(side * 0.26, -0.26, -0.96)
			if is_shot and side == preferred_hand:
				follow = Vector3(side * 0.28, 0.06, -0.84)
			elif is_shot:
				# The guide hand opens away from the ball as the shooting arm extends.
				follow = view_release_start[i] + Vector3(side * 0.15, -0.10, 0.12)
				recover = smoothstep(0.28, 0.80, phase)
			target = view_release_start[i].lerp(follow, push).lerp(target, recover)
			var elbow_drive := Vector3(side * lerpf(0.68, 0.28, push), lerpf(-0.38, -0.74, push), lerpf(0.24, -0.14, push))
			bend = bend.lerp(elbow_drive, 1.0 - recover)
			shoulder_glide = Vector3(side * 0.03, (0.07 if is_shot else 0.04), -0.11) * push * (1.0 - recover)
			if is_shot and side == preferred_hand:
				# Classic gooseneck shot follow-through: wrist flicks forward and down smoothly.
				palm_normal = Vector3(0.0, 0.45, -0.89).normalized().slerp(Vector3(0.0, -0.86, -0.51).normalized(), push)
				grip_axis = Vector3(0.0, 0.88, -0.46).normalized().slerp(Vector3(0.0, -0.58, -0.81).normalized(), push).slide(palm_normal).normalized()
				fingers = Vector2(lerpf(0.26, 0.18, push), lerpf(0.72, 0.52, push))
			elif is_shot:
				# Guide hand stays calm and vertical, fingers softly open.
				palm_normal = Vector3(-side * 0.92, 0.05, -0.38).normalized()
				grip_axis = Vector3.UP.slide(palm_normal).normalized()
				fingers = Vector2(lerpf(0.20, 0.14, push), 0.62)
			else:
				# Chest pass follow-through: arms extend forward and wrists pronate outward.
				palm_normal = Vector3(-side * 0.55, 0.0, -0.83).normalized().slerp(Vector3(side * 0.72, -0.32, -0.61).normalized(), push)
				grip_axis = Vector3.UP.slerp(Vector3(side * 0.18, 0.16, -0.97).normalized(), push).slide(palm_normal).normalized()
				fingers = Vector2(lerpf(0.34, 0.10, push), lerpf(0.70, 0.62, push))
		var swiping := steal_attempts.has(local_slot) and side == _steal_side(local_slot)
		if view_defense_weight > 0.001 and resting_arms and not swiping:
			# Both arms forward and wide, open palms toward the ball carrier.
			target = target.lerp(MEC.view_defense(side), view_defense_weight)
			bend = bend.lerp(Vector3(side * 0.56, -0.62, 0.12), view_defense_weight)
			grip_axis = grip_axis.lerp(Vector3(side * 0.18, 1.0, -0.24).normalized(), view_defense_weight).normalized()
			palm_normal = palm_normal.lerp(Vector3(side * 0.18, 0.10, -1.0).normalized(), view_defense_weight).normalized()
			fingers = fingers.lerp(Vector2(0.16, 0.66), view_defense_weight)
			shoulder_glide = shoulder_glide.lerp(Vector3(side * 0.04, 0.15, -0.20), view_defense_weight)
		var hand := view_hands[i] as ATHLETE_HAND
		if i < view_fp_arms.size():
			view_fp_arms[i].pose_fingers(fingers.x, fingers.y, dt)
		else:
			hand.pose_fingers(fingers.x, fingers.y)
		var response := 42.0 if steal_attempts.has(local_slot) and side == _steal_side(local_slot) else 26.0
		var shoulder := Vector3(side * lerpf(0.29, 0.35, view_arm_weight),
			lerpf(-0.75, -0.61, view_arm_weight), lerpf(0.13, -0.12, view_arm_weight))
		var relaxed := resting_arms and (not steal_attempts.has(local_slot) or side != _steal_side(local_slot)) \
			and view_defense_weight < 0.3
		if relaxed:
			var swing := step * running
			target = Vector3(side * 0.35, -0.65 + swing * 0.13, -0.60 - swing * 0.11)
			shoulder = Vector3(side * 0.25, -0.42, 0.02)
			grip_axis = Vector3(-side * 0.11, -0.72 + swing * 0.18, -0.69).normalized()
			bend = Vector3(side * 0.28, -0.72, 0.16)
		var tracking := 32.0 if relaxed or receiving > 0.0 else (response if grip_axis == Vector3.ZERO else (36.0 if release_motion > 0.0 else 48.0))
		var goal := view_arms[i].track(target, dt, tracking)
		var arm_size := 1.20 + float(arm_looks[local_slot].height) * 0.13
		if dribbling and not developer_third_person:
			var ball_cam := camera.to_local(ball_visual.global_position)
			var eff_axis := grip_axis if grip_axis != Vector3.ZERO else hand.basis.y
			goal = MEC.keep_hand_outside_ball(goal, eff_axis, palm_normal, ball_cam, BALL_RADIUS, 0.038, view_arms[i].wrist_offset)
			if grip_axis != Vector3.ZERO:
				var wrist_goal := goal - grip_axis * view_arms[i].wrist_offset
				var max_reach := (ATHLETE_ARM.UPPER + ATHLETE_ARM.LOWER) * arm_size * 0.94
				var reach_offset := wrist_goal - shoulder - shoulder_glide
				if reach_offset.length() > max_reach:
					shoulder_glide += reach_offset - reach_offset.limit_length(max_reach)
		if i == 0 and dunk_actor == local_slot and grip_axis != Vector3.ZERO and (dunk_left > 0.0 or court_release_kind == "dunk" and court_release_left > 0.0):
			# Keep the wrist in reach during the push by advancing the viewmodel shoulder.
			var wrist_goal := goal - grip_axis * view_arms[i].wrist_offset
			var reach_offset := wrist_goal - shoulder - shoulder_glide
			shoulder_glide += reach_offset - reach_offset.limit_length(0.82)
		var arm := view_arms[i]
		arm.pose(hand, shoulder, goal, bend, arm_size, dt, wrist, Vector3.FORWARD, shoulder_glide, grip_axis, palm_normal, bend_strength)
		var active_dribble_hand := (i == 1) == (_dribble_side() > 0.0)
		var holding_vine := _riding_vine(local_slot) and i == 1
		var show_relaxed := downward_look > 0.10 or running > 0.05
		var show_arm := not developer_third_person and (holding_vine or (not holding and (not relaxed or show_relaxed)))
		# With the ball (dribbling, holding it up to shoot or pass) the forearm
		# still shows, joining the hand to the edge of the view; the upper arm
		# stays out of sight.
		var holding_forearm := not developer_third_person and holding and not holding_vine and not relaxed \
			and (not dribbling or active_dribble_hand or view_dribble_weight > 0.4)
		hand.visible = not developer_third_person and (not relaxed or show_relaxed) \
			and (not dribbling or active_dribble_hand or downward_look > 0.03 or view_dribble_weight > 0.4)
		if i < view_fp_arms.size():
			for part in [arm.upper, arm.sleeve, arm.elbow_joint, arm.forearm, arm.wrist_joint]:
				part.hide()
			var short_forearm := 0.0
			if show_arm and relaxed:
				short_forearm = lerpf(0.16, 0.24, running)
			elif not developer_third_person and dribbling and downward_look > 0.03 and not holding_forearm:
				short_forearm = 0.06 + downward_look * 0.06
			var show_fp_forearm := (show_arm and not relaxed) or holding_forearm or short_forearm > 0.0
			var fp_arm := view_fp_arms[i]
			fp_arm.set_visible_parts(hand.visible, show_fp_forearm)
			var wrist_pos := hand.position - hand.basis.y * arm.wrist_offset
			fp_arm.update_pose(arm.shoulder_position, arm.elbow_joint.position, wrist_pos, hand.basis, show_fp_forearm, short_forearm, dt)
		else:
			arm.upper.visible = show_arm and not relaxed
			arm.sleeve.visible = show_arm and not relaxed and not hand.has_node("ImportedPalm")
			arm.elbow_joint.visible = (show_arm and not relaxed) or holding_forearm
			arm.forearm.visible = (show_arm and not relaxed) or holding_forearm
			if show_arm and relaxed:
				arm.show_wrist_segment(hand, lerpf(0.12, 0.20, running))
			if not developer_third_person and dribbling and downward_look > 0.03:
				arm.show_wrist_segment(hand, downward_look * 0.045)
			arm.wrist_joint.visible = hand.visible and (arm.forearm.visible or not hand.has_node("ImportedPalm"))
			if hand.has_node("ImportedPalm"):
				arm.wrist_joint.scale = Vector3(0.76, 0.78, 0.76)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3 and developer_camera_enabled:
		_set_developer_third_person(not developer_third_person)
		get_viewport().set_input_as_handled()
		return
	if KEYS.is_pause(event) and not presenting and not finished:
		pause_menu.set_open(true)
		get_viewport().set_input_as_handled()
		return
	if pause_menu.is_open():
		return
	if developer_third_person and event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Zoom of the F3 developer camera: wheel up comes closer, down moves away.
		var factor := 1.0 / DEV_ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else DEV_ZOOM_STEP
		developer_orbit_distance = clampf(developer_orbit_distance * factor, DEV_ZOOM_MIN, DEV_ZOOM_MAX)
		get_viewport().set_input_as_handled()
		return
	if KEYS.pressed("basquete", "pesinho", event):
		if session == null or session.hosting:
			_request_boost_support(local_slot)
		return
	if KEYS.pressed("basquete", "crossover", event):
		preferred_hand *= -1.0
		if owner_index == local_slot and not _air_carry(local_slot):
			crossover_left[local_slot] = 0.24
		return
	if shooting_practice and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		_recall_practice_ball()
		get_viewport().set_input_as_handled()
		return
	if shooting_practice and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		practice_lob_queued = true
		message = "Ponte aérea preparada · Pule perto da cesta"
		get_viewport().set_input_as_handled()
		return
	if KEYS.pressed("basquete", "roubar", event) and owner_index < 0:
		if session != null and not session.hosting:
			session.request_catch()
		else:
			request_catch(local_slot)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look_sensitivity: float = 0.0025 * GameConfig.basketball_mouse_sensitivity
		var look_x: float = event.relative.x * look_sensitivity * (-1.0 if GameConfig.invert_cam_x else 1.0)
		var look_y: float = event.relative.y * look_sensitivity * (-1.0 if GameConfig.invert_cam_y else 1.0)
		if developer_third_person:
			# Orbit independentemente da direção do atleta: permite observar frente,
			# costas e laterais sem girar o personagem junto com a câmera.
			developer_orbit_yaw -= look_x
			developer_orbit_pitch = clampf(developer_orbit_pitch - look_y, -0.72, 0.72)
		else:
			view_yaw -= look_x
			view_pitch = clampf(view_pitch - look_y, -LOOK_LIMIT, LOOK_LIMIT)

## Gamepad camera: the right stick turns and tilts the view, as the mouse
## does (sensitivity and inverted axes from the settings).
func _pad_look(delta: float) -> void:
	if pause_menu != null and pause_menu.is_open():
		return
	var look := KEYS.stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if look == Vector2.ZERO:
		return
	var speed: float = 2.6 * GameConfig.basketball_mouse_sensitivity * delta
	var look_x: float = look.x * speed * (-1.0 if GameConfig.invert_cam_x else 1.0)
	var look_y: float = look.y * speed * 0.7 * (-1.0 if GameConfig.invert_cam_y else 1.0)
	if developer_third_person:
		developer_orbit_yaw -= look_x
		developer_orbit_pitch = clampf(developer_orbit_pitch - look_y, -0.72, 0.72)
	else:
		view_yaw -= look_x
		view_pitch = clampf(view_pitch - look_y, -LOOK_LIMIT, LOOK_LIMIT)

func _update_view(dt := 1.0 / 60.0) -> void:
	var blend := 1.0 if not camera_initialized else 1.0 - exp(-32.0 * dt)
	camera_initialized = true
	camera_pitch = lerpf(camera_pitch, view_pitch, blend)
	camera_yaw = lerp_angle(camera_yaw, view_yaw, blend)
	var fall := sin(clampf(knock_time[local_slot] / 1.25, 0.0, 1.0) * PI)
	var hanging := _riding_vine(local_slot)
	var finishing := dunk_actor == local_slot and dunk_left > 0.0
	var recovering := dunk_actor == local_slot and court_release_kind == "dunk" and not finishing \
		and (court_release_left > 0.0 or basket_display_left > 0.0)
	var airborne := roster[local_slot].position.y > 0.32
	var showing_arms := (owner_index == local_slot and (shot_charge >= 0.0 or pass_charge >= 0.0)) \
		or (release_motion > 0.0 and release_style in ["shot", "pass"]) or finishing
	view_arm_weight = lerpf(view_arm_weight, 1.0 if showing_arms else 0.0, 1.0 - exp(-17.0 * dt))
	view_action_weight = lerpf(view_action_weight, 1.0 if hanging or finishing or airborne else 0.0, 1.0 - exp(-12.0 * dt))
	if developer_third_person:
		var focus := roster[local_slot].position + Vector3.UP * 1.16
		var distance := developer_orbit_distance
		var orbit := Vector3(0.0, -sin(developer_orbit_pitch) * distance, cos(developer_orbit_pitch) * distance).rotated(Vector3.UP, developer_orbit_yaw)
		camera.position = focus + orbit
		camera.look_at(focus, Vector3.UP)
		camera.fov = 74.0
	else:
		var look_down := (0.11 if hanging or finishing else 0.05) * view_action_weight
		var move_vel: Vector3 = movement_velocity[local_slot]
		if session != null and not session.hosting and local_slot < net_motion.size():
			move_vel = net_motion[local_slot]
		var flat_speed := Vector2(move_vel.x, move_vel.z).length()
		var walk_sway := smoothstep(0.35, 2.4, flat_speed) * (0.0 if airborne or hanging or finishing or shot_charge >= 0.0 or pass_charge >= 0.0 else 1.0)
		var step_angle := gait_phase[local_slot] * TAU
		var sway_roll := sin(step_angle) * 0.011 * walk_sway
		var sway_side := Vector3.RIGHT.rotated(Vector3.UP, camera_yaw) * (sin(step_angle) * 0.022 * walk_sway)
		camera.rotation = Vector3(clampf(camera_pitch - look_down, -LOOK_LIMIT, LOOK_LIMIT), camera_yaw, fall * 0.32 + sway_roll)
		camera.position = roster[local_slot].position + sway_side + Vector3.UP * (_eye_height(local_slot) - fall * 0.40)
		camera.fov = 88.0 + maxf(8.0 * view_action_weight, 5.0 * view_arm_weight)
		var framing := 1.0 if finishing else (smoothstep(0.36, 0.64, court_release_left) if recovering else 0.0)
		view_dunk_weight = lerpf(view_dunk_weight, framing, 1.0 - exp(-24.0 * dt))
		if view_dunk_weight > 0.001:
			var rim := _hoop(shot_team)
			var front := Vector3(0, 0, -signf(rim.z))
			var action := ball.global_position.lerp(to_global(rim + Vector3.UP * 0.20), 0.44) if finishing else to_global(rim + Vector3.UP * 0.12)
			var eye := to_global(rim + front * 1.24 + Vector3(0.24, 0.13, 0.0))
			camera.position = camera.position.lerp(to_local(eye), view_dunk_weight * 0.87)
			var aim_basis := Basis.looking_at(action - camera.global_position, Vector3.UP)
			camera.global_basis = camera.global_basis.slerp(aim_basis, view_dunk_weight).orthonormalized()
			camera.fov = lerpf(camera.fov, 94.0, view_dunk_weight)
	var vine_flight := airborne and last_vine.has(local_slot)
	_update_view_feet(hanging, finishing, vine_flight, recovering, dt)
	tip_circle.visible = opening_tip
	_feel.apply_shake(camera, dt)

func _set_developer_third_person(enabled: bool) -> void:
	developer_third_person = enabled
	if enabled:
		developer_orbit_yaw = view_yaw
		developer_orbit_pitch = view_pitch
	if local_slot < roster.size():
		roster[local_slot].visible = enabled
	for hand in view_hands:
		hand.visible = not enabled
	for fp_arm in view_fp_arms:
		fp_arm.visible = not enabled
	for arm in view_arms:
		for part in [arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint, arm.wrist_joint]:
			if is_instance_valid(part):
				part.visible = not enabled and view_fp_arms.is_empty()
		if is_instance_valid(arm.shoulder_cover):
			arm.shoulder_cover.visible = not enabled and view_fp_arms.is_empty()
	if developer_camera_label != null:
		developer_camera_label.visible = enabled
	_update_view()

func _ready() -> void:
	developer_camera_enabled = OS.has_feature("editor") or "--third-person-dev" in OS.get_cmdline_user_args()
	if match_settings.is_empty():
		match_settings = GameConfig.get_meta("basketball_settings", {})
	team_size = clampi(int(match_settings.get("size", 2)), 1, 3)
	shooting_practice = session == null and bool(match_settings.get("practice", false))
	match_seconds = float(match_settings.get("duration", 0))
	timed_match = match_seconds > 0.0 and not shooting_practice
	var player_count := 1 if shooting_practice else team_size * 2
	local_slot = session.local_slot if session != null else 0
	if _team(local_slot) == 1:
		view_yaw = PI
	for list in [cooldown, knock_time, air_speed, airtime, movement_velocity]:
		list.resize(player_count)
	stamina.resize(player_count)
	crossover_left.resize(player_count)
	crossover_left.fill(0.0)
	stamina.fill(1.0)
	boost_support.resize(player_count)
	boost_support.fill(0.0)
	boosted_jump.resize(player_count)
	boosted_jump.fill(false)
	gait_phase.resize(player_count)
	gait_phase.fill(0.0)
	for i in player_count:
		cooldown[i] = 0.0
		knock_time[i] = 0.0
		air_speed[i] = 0.0
		airtime[i] = 0.0
		movement_velocity[i] = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_box(Vector3(0, -0.13, 0), Vector3(33, 0.20, 40), ART.NIGHT)
	_box(Vector3(0, -0.025, 0), Vector3(14, 0.05, 24), Color("#544477") if arena_kind == "space" else (Color("#a36f57") if arena_kind == "jungle" else Color("#ca6e5f")))
	ART.light_court(self, arena_kind)
	var boards := {
		"street": Color("#d77a67"), "jungle": Color("#ad785d"), "space": Color("#5e4c85"),
	}
	for i in range(22):
		_box(Vector3(0, 0.001, -11.5 + i * 1.08), Vector3(13.97, 0.005, 0.54), boards[arena_kind])
	_paint_court()
	for team in range(2):
		var rim := _hoop(team)
		_build_hoop(rim, signf(rim.z))
	_arena_details()
	for i in player_count:
		var athlete := Node3D.new()
		add_child(athlete)
		roster.append(athlete)
		var frame := Node3D.new()
		frame.name = "Corpo"
		athlete.add_child(frame)
		body_frames.append(frame)
		var rig := ModelRig.new()
		frame.add_child(rig)
		var color := VISUAL.CORAL if _team(i) == 0 else VISUAL.MINT
		var appearance := AVATAR_LOOK.bot_look(i, color)
		# A friend bot picked by name wears its own face and hair (volleyball/catalog.gd).
		var picked: Array = match_settings.get("bots", [])
		if i < picked.size() and FRIEND_BOTS.is_friend(String(picked[i])):
			appearance = FRIEND_BOTS.CATALOG.bot_look(String(picked[i]), color)
		var shared_looks: Array = match_settings.get("looks", [])
		var player_look: Dictionary = {}
		if i < shared_looks.size() and shared_looks[i] is Dictionary:
			player_look = shared_looks[i]
		elif i == local_slot:
			player_look = profile_look()
		elif session != null and session.hosting:
			player_look = session.peer_looks.get(session.seats.find_key(i), {})
		if player_look.get("avatar") is Dictionary:
			appearance = player_look.avatar
		lan_looks.append({"avatar": appearance})
		var skin_tint: Color = AVATAR_LOOK.clean(appearance).skin
		if AVATAR_LOOK.attach(rig, appearance, true) == null:
			var capsule := CapsuleMesh.new()
			capsule.radius = 0.31
			capsule.height = 1.75
			var avatar := _mesh(capsule, Vector3.UP * 0.875, color)
			avatar.reparent(frame, false)
		rigs.append(rig)
		var look := AVATAR_LOOK.clean(appearance)
		arm_looks.append(look)
		var arms: Array[ATHLETE_ARM] = []
		var palms: Array[MeshInstance3D] = []
		for j in range(2):
			var piece := _new_hand(frame, -1.0 if j == 0 else 1.0, skin_tint, 0.068)
			piece.position = Vector3(-0.35 if j == 0 else 0.35, 1.02, -0.13)
			AVATAR_LOOK.add_wristwear(piece, appearance)
			palms.append(piece)
			var arm := ATHLETE_ARM.new(frame, piece, AVATAR_LOOK.shirt_color(look).lightened(0.12))
			arm.model_motion = preload("res://game/avatar/athlete_motion.gd").from_rig(rig)
			arm.wrist_offset = 0.046
			arm.cover_shoulder(frame)
			arms.append(arm)
		court_hands.append(palms)
		court_arms.append(arms)
		var label := Label3D.new()
		var names: Array = match_settings.get("bots", [])
		var chosen := String(names[i]) if i < names.size() else ""
		label.text = "VOCÊ" if i == local_slot else (chosen if chosen not in ["", "Automático", "Você"] else "Bot %d" % (i + 1))
		label.position.y = 2.05
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = color.lightened(0.35)
		athlete.add_child(label)
		lan_labels.append(label)
	_build_athlete_attrs()
	var sphere := SphereMesh.new()
	sphere.radius = 0.23
	sphere.height = 0.46
	ball = Node3D.new()
	add_child(ball)
	ball_visual = MeshInstance3D.new()
	ball_visual.mesh = sphere
	ball_visual.material_override = preload("res://game/ui/recanto/sports_props.gd").basketball_material()
	ball.add_child(ball_visual)
	_build_ball_trail()
	possession_marker = _ring(Vector3.ZERO, 0.58, VISUAL.YELLOW)
	possession_marker.hide()
	tip_circle = _ring(Vector3(0, 0.045, 0), 1.24, VISUAL.YELLOW)
	camera = Camera3D.new()
	add_child(camera)
	camera.fov = 88.0
	camera.near = 0.06
	camera.current = true
	roster[local_slot].hide()
	_build_view_hands()
	_update_court_hands(1.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	_build_scoreboard(layer)
	_build_match_overlays(layer)
	if developer_camera_enabled:
		developer_camera_label = VISUAL.label("CÂMERA DEV · 3ª PESSOA · F3", 15, VISUAL.YELLOW, VISUAL.DISPLAY)
		layer.add_child(developer_camera_label)
		developer_camera_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		developer_camera_label.offset_left = 18
		developer_camera_label.offset_top = 18
		developer_camera_label.offset_right = 300
		developer_camera_label.offset_bottom = 44
		developer_camera_label.hide()
	_build_pause_menu()
	if CHAOS_RULES.enabled(match_settings):
		# On the LAN the host decides it all and a guest mirrors it (fase 3).
		chaos = CHAOS_GAME.new()
		chaos.name = "Caos"
		chaos.mirror = session != null and not session.hosting
		add_child(chaos)
		chaos.setup(self)
		painel.set_tabs(_command_tabs())
	_reset_play(0)
	if shooting_practice:
		roster[0].position = Vector3(0, 0, -4.8)
		message = "Treino de arremesso · R para chamar a bola"
		_update_view()
		_update_hud()
		return
	roster[0].position = Vector3(0, 0, 3.3)
	roster[team_size].position = Vector3(0, 0, -3.3)
	owner_index = -1
	opening_tip = true
	possession_guard = 0.0
	ball.position = TIP_ORIGIN
	ball_velocity = Vector3.ZERO
	tip_hold = 0.8
	flight_time = 0.0
	message = "BOLA AO ALTO  ·  Corra para o círculo central."
	_update_view()
	_present_match.call_deferred()

# --- Athlete card (game/core/atributos_atleta.gd) ------------------------------

## One card in play per slot: people use their profile card (the look's ficha,
## height and build); a friend bot chosen by name its own card, the same in
## every sport (game/core/bots_amigos.gd); other bots their body and a style
## by slot.
func _build_athlete_attrs() -> void:
	athlete_attrs.clear()
	var chosen_bots: Array = match_settings.get("bots", [])
	for i in roster.size():
		var look: Dictionary = AVATAR_LOOK.clean(lan_looks[i].avatar) if i < lan_looks.size() else {}
		var card: Dictionary = look.get("ficha", {})
		var height := float(look.get("height", 0.0))
		var build := float(look.get("weight", 0.0))
		if not _human_slot(i) and i != local_slot:
			var chosen := String(chosen_bots[i]) if i < chosen_bots.size() else ""
			if FRIEND_BOTS.is_friend(chosen):
				card = FRIEND_BOTS.card(chosen)
				height = float(FRIEND_BOTS.body(chosen).height)
				build = float(FRIEND_BOTS.body(chosen).weight)
			else:
				card = {"estilo": BOT_STYLES[(i * 2 + 1) % BOT_STYLES.size()]}
		var live := ATTR.live(ATTR.compute(height, build, card), card)
		live.triggered.connect(_on_attribute_trigger.bind(i))
		athlete_attrs.append(live)

## Multiplier of an attribute of slot [param index] now (1.0 without a card).
func _attr(index: int, stat: String, context := "") -> float:
	return athlete_attrs[index].mult(stat, context) if index >= 0 and index < athlete_attrs.size() else 1.0

## Per physics frame on the simulating machine: timers, fatigue, the decisive
## minute and the name tag glow of EM CHAMAS / VIRADA.
func _tick_attributes(dt: float) -> void:
	var decisive := (timed_match and match_seconds <= 60.0) or (not timed_match and maxi(score[0], score[1]) >= _goal() - 2)
	for i in athlete_attrs.size():
		var live = athlete_attrs[i]
		live.tick(dt)
		live.set_stamina(float(stamina[i]))
		live.set_decisive(decisive and not opening_tip)
		if i < lan_labels.size():
			var base_tint: Color = (VISUAL.CORAL if _team(i) == 0 else VISUAL.MINT).lightened(0.35)
			lan_labels[i].modulate = VISUAL.YELLOW if live.on_fire() else (VISUAL.CREAM if live.comeback() else base_tint)

## A basket: the shooter scores; the rest of the team won the point, the
## other team lost it.
func _attributes_on_basket(team: int) -> void:
	for i in athlete_attrs.size():
		if _team(i) != team:
			athlete_attrs[i].team_lost_point()
		elif i == shot_shooter:
			athlete_attrs[i].scored()
		else:
			athlete_attrs[i].team_won_point()

func _on_attribute_trigger(kind: String, index: int) -> void:
	var words := {"chamas": ["EM CHAMAS!", VISUAL.CORAL], "virada": ["VIRADA!", VISUAL.MINT], "decisivo": ["DECISIVO!", VISUAL.YELLOW]}
	var entry: Array = words.get(kind, [kind.to_upper(), VISUAL.CREAM])
	var pop := Label3D.new()
	pop.text = String(entry[0])
	pop.font = VISUAL.DISPLAY
	pop.font_size = 96
	pop.outline_size = 22
	pop.modulate = entry[1]
	pop.outline_modulate = VISUAL.NIGHT
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.position = Vector3.UP * 2.5
	roster[index].add_child(pop)
	var rise := pop.create_tween()
	rise.tween_property(pop, "position:y", 3.2, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.parallel().tween_property(pop, "modulate:a", 0.0, 0.5).set_delay(1.1)
	rise.tween_callback(pop.queue_free)
	if index == local_slot:
		var specialty: String = {"chamas": "mao_quente", "virada": "resiliente", "decisivo": "decisivo"}.get(kind, kind)
		message = "%s  ·  %s" % [String(entry[0]).trim_suffix("!"), ATTR.specialty_name(specialty).to_upper()]

## Pre-match presentation (game/ui/recanto/versus_intro.gd). The host keeps
## the simulation on hold until it ends; LAN guests only show it.
func _present_match() -> void:
	if DisplayServer.get_name() == "headless":
		return
	presenting = true
	await get_tree().process_frame
	var lan_names: Dictionary = session.player_names if session != null else {}
	var bots: Array = match_settings.get("bots", [])
	var teams := [{"label": "CASA", "color": VISUAL.CORAL, "athletes": []},
		{"label": "VISITANTE", "color": VISUAL.MINT, "athletes": []}]
	for i in roster.size():
		var look: Dictionary = lan_looks[i].avatar if i < lan_looks.size() else {}
		var live = athlete_attrs[i] if i < athlete_attrs.size() else null
		var athlete := {"look": look, "tag": "CPU", "info": "",
			"stats": live.base if live != null else {},
			"style": ATTR.style_name(String(live.ficha.get("estilo", ""))) if live != null else ""}
		if i == local_slot:
			athlete.tag = "VOCÊ"
			athlete.name = VERSUS.player_name()
			athlete.info = "NV %d" % int(PROGRESS.snapshot().level)
		elif lan_names.has(i):
			athlete.tag = "LAN"
			athlete.name = String(lan_names[i])
		else:
			var chosen := String(bots[i]) if i < bots.size() else ""
			athlete.name = chosen if chosen not in ["", "Automático", "Você"] else "Bot %d" % (i + 1)
		teams[_team(i)].athletes.append(athlete)
	var venue: String = {"street": "Quadra Urbana", "jungle": "Selva", "space": "Espaço"}.get(arena_kind, "Quadra")
	var details := ["%dx%d" % [team_size, team_size], venue + (" · Caos" if chaos != null else ""),
		"%d min" % roundi(match_seconds / 60.0) if timed_match else "%d pontos" % _goal()]
	if session != null:
		details.append("LAN")
	var intro := VERSUS.play(self, {"sport": "basquete", "details": details, "teams": teams,
		"skippable": session == null})
	await intro.finished
	presenting = false

func _build_pause_menu() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	pause_menu = PAUSE_SCENE.instantiate() as PauseMenu
	pause_menu.sports_style = true
	pause_menu.pauses_tree = session == null
	pause_menu.leave_override = func():
		GameConfig.set_meta("basketball_return", "")
		GameConfig.goto_scene("res://game/ui/menu.tscn")
	overlay.add_child(pause_menu)
	pause_menu.set_teams_available(false)
	pause_menu.set_controls_text(_controls_text())
	# The on-screen hints are rebuilt every frame; only this text needs a refresh.
	pause_menu.set_key_sport("basquete", func(): pause_menu.set_controls_text(_controls_text()))
	# Keyboard ↔ gamepad: the pause text follows the device in use.
	var prompts := get_node_or_null("/root/InputPrompts")
	if prompts != null:
		prompts.device_changed.connect(func(_kind: int): pause_menu.set_controls_text(_controls_text()))
	pause_menu.opened.connect(func():
		shot_charge = -1.0
		pass_charge = -1.0
		protecting = false)
	painel = PainelComandos.make(self, "basquete")
	painel.accent = VISUAL.CORAL
	painel.blocked = func(): return pause_menu.is_open() or presenting or finished
	painel.set_tabs(_command_tabs())

## Tabs of the F1 sheet (painel_comandos.gd), by situation as on court.
func _command_tabs() -> Array:
	var general := [["mover", "Mover"], ["mira", "Olhar e mirar"], ["correr", "Correr"], ["pular", "Segure: pular mais alto"], ["esc", "Pausa e controles"]]
	if arena_kind == "jungle":
		general.append(["cipo", "Segure no ar: cipó"])
	var tabs := [
		{"title": "Geral", "color": VISUAL.YELLOW, "items": general},
		{"title": "Com bola", "color": VISUAL.MINT, "items": [["arremessar", "Segure: arremessar"], ["passar", "Passe / enterrada no ar"],
			["crossover", "Crossover"], ["proteger", "Proteger a bola"], ["cancelar", "Cancelar arremesso"], ["pular", "Pular"]]},
		{"title": "Sem bola", "color": VISUAL.CORAL, "items": [["roubar", "Pegar / roubar / toco"], ["proteger", "Marcar"],
			["pesinho", "Pesinho"], ["pular", "Pular / toco"], ["correr", "Correr"]]},
	]
	if chaos != null:
		tabs.append({"title": "Caos", "color": VISUAL.LAVENDER, "items": [["especial1", "Com bola: Enterrada Meteoro · sem: Toco Ímã"],
			["especial2", "Com bola: Teleguiado · sem: Roubo Relâmpago"]]})
	return tabs

## "Como jogar" text of the pause menu, with the player's keys.
func _controls_text() -> String:
	return KEYS.fill("basquete", "{mover}: mover  •  {correr}: correr  •  {pular}: pular\n{proteger}: proteger ou marcar na defesa  •  {roubar}: pegar, receber, roubar ou dar toco  •  {cancelar}: cancelar arremesso  ·  {crossover}: crossover  ·  {pesinho}: pesinho (aliado pula perto)\n{arremessar}: arremessar  •  {passar}: passar ou enterrar no ar perto do aro\nNa Selva, segure {cipo} no ar para pegar o cipó e use {mover} para balançar.")

var lan_labels: Array[Label3D] = []

func set_lan_names(names: Dictionary) -> void:
	var bots: Array = match_settings.get("bots", [])
	for i in lan_labels.size():
		var bot := String(bots[i]) if i < bots.size() else ""
		if bot.is_empty() or bot == "Automático" or bot == "Você":
			bot = "Bot %d" % (i + 1)
		lan_labels[i].text = "%s · %d" % [names[i], i + 1] if names.has(i) else "%s · Bot" % bot

func _render_lan(dt: float) -> void:
	if not net_poses.is_empty():
		var blend := 1.0 - exp(-23.0 * dt)
		for vine in mini(vine_meshes.size(), net_vine_transforms.size()):
			var incoming: Transform3D = net_vine_transforms[vine]
			_pose_vine(vine, vine_meshes[vine].quaternion.slerp(incoming.basis.get_rotation_quaternion(), blend))
		for i in roster.size():
			var actor := roster[i]
			var velocity: Vector3 = net_motion[i]
			actor.position = actor.position.lerp(net_poses[i], blend)
			actor.rotation = Vector3(lerp_angle(actor.rotation.x, net_turns[i].x, blend),
				lerp_angle(actor.rotation.y, net_turns[i].y, blend),
				lerp_angle(actor.rotation.z, net_turns[i].z, blend))
			var vine := vine_riders.find(i)
			if vine >= 0:
				actor.position = _vine_tip(vine) - actor.basis * VINE_GRIP
			_pose_athlete(i, velocity, dt)
		ball.position = ball.position.lerp(net_ball, blend)
	notice_left = maxf(0.0, notice_left - dt)
	steal_notice.visible = notice_left > 0.0
	var input := lan_input()
	var holding := owner_index == local_slot and not finished
	if bool(input.get("cancel_shot", false)):
		shot_cancelled = true
	if not bool(input.shoot):
		shot_cancelled = false
	protecting = holding and input.guard
	shot_charge = maxf(shot_charge, 0.0) + dt if holding and input.shoot and not protecting and not shot_cancelled else -1.0
	pass_charge = maxf(pass_charge, 0.0) + dt if holding and input.pass and not protecting else -1.0
	# The host charges the guest's jump; the guest draws the same bar.
	var grounded: bool = local_slot < roster.size() and roster[local_slot].position.y <= 0.02 and not _riding_vine(local_slot)
	if bool(input.get("cancel_shot", false)):
		jump_charge_cancelled = true
	if not bool(input.get("jump", false)):
		jump_charge_cancelled = false
	jump_charge = maxf(jump_charge, 0.0) + dt if bool(input.get("jump", false)) and grounded and not jump_charge_cancelled else -1.0
	_update_view(dt)
	_animate_hands(dt)
	_update_court_hands(dt)
	_update_hud()

func _process(delta: float) -> void:
	_pad_look(delta)
	for vine in vine_ropes.size():
		vine_ropes[vine].step(delta, _vine_tip(vine), vine_riders[vine] >= 0)
	if ball == null:
		return
	var reacting := basket_display_left > 0.0
	if not reacting and not net_reacting:
		return
	if reacting and not net_reacting:
		var travel := Vector2(ball_velocity.x, ball_velocity.z)
		net_swing_direction = travel.normalized() if travel.length_squared() > 0.01 else Vector2.RIGHT
	net_reacting = reacting
	var rim := _hoop(shot_team)
	for net in hoop_nets:
		var material := net.material_override as ShaderMaterial
		var active := reacting and net.position.is_equal_approx(rim)
		material.set_shader_parameter("reaction_time", maxf(0.0, BASKET_DISPLAY_TIME - basket_display_left) if active else -1.0)
		if active:
			material.set_shader_parameter("ball_offset", ball.global_position - net.global_position)
			material.set_shader_parameter("swing_direction", net_swing_direction)

func _physics_process(dt: float) -> void:
	shot_energy_notice_left = maxf(0.0, shot_energy_notice_left - dt)
	shot_energy_notice.visible = shot_energy_notice_left > 0.0
	if session != null and not session.hosting:
		_render_lan(dt)
		return
	if presenting:
		_update_view(dt)
		return
	if _feel.step_hitstop(dt, session != null) <= 0.0:
		_feel.apply_shake(camera, dt)
		return
	_tick_attributes(dt)
	for vine in vine_riders.size():
		if vine_riders[vine] < 0:
			_swing_vine(vine, dt, Vector2.ZERO)
	if timed_match and not opening_tip and not finished:
		match_seconds = maxf(0.0, match_seconds - dt)
	if basket_display_left > 0.0:
		basket_display_left = maxf(0.0, basket_display_left - dt)
		var depth := HOOP_Y - ball.position.y
		if depth < NET_DEPTH:
			var pull := (_hoop(shot_team) - ball.position) * 10.0
			ball_velocity.x = lerpf(ball_velocity.x, pull.x, minf(dt * 4.0, 1.0))
			ball_velocity.z = lerpf(ball_velocity.z, pull.z, minf(dt * 4.0, 1.0))
			ball_velocity.y = move_toward(ball_velocity.y, -1.35, dt * 4.0)
		else:
			ball_velocity.y -= _gravity() * dt
		ball.position += ball_velocity * dt
		_bounce_perimeter()
		if ball.position.y < BALL_RADIUS:
			ball.position.y = BALL_RADIUS
			ball_velocity.y = absf(ball_velocity.y) * 0.38
			ball_velocity.x *= 0.55
			ball_velocity.z *= 0.55
		_settle_dunk_landing(dt)
		_update_view(dt)
		_animate_hands(dt)
		_update_court_hands(dt)
		if basket_display_left <= 0.0:
			finished = not shooting_practice and ((timed_match and match_seconds <= 0.0 and score[0] != score[1]) or (not timed_match and score[shot_team] >= _goal()))
			if shooting_practice:
				_recall_practice_ball()
			elif not finished:
				_reset_play(1 - shot_team)
		_update_hud()
		return
	if finished:
		# The end screen (fim_de_partida.gd) waits for the player's choice.
		result_left = maxf(0.0, result_left - dt)
		_update_hud()
		return
	if not opening_tip and not shooting_practice:
		clock = maxf(0.0, clock - dt)
	var match_expired: bool = timed_match and not opening_tip and match_seconds <= 0.0 and score[0] != score[1]
	var possession_expired: bool = not opening_tip and not shooting_practice and clock <= 0.0
	var clock_expired := match_expired or possession_expired
	if clock_expired and (owner_index >= 0 or (ball.position.y <= BALL_GROUND_CONTACT and dunk_left <= 0.0)):
		_resolve_expired_clock(match_expired)
		return
	if not clock_expired and _ball_lodged(dt):
		_reset_play(1 - shot_team)
		message = "Bola presa! Posse da defesa"
		_update_hud()
		return
	elapsed += dt
	possession_guard = maxf(0.0, possession_guard - dt)
	notice_left = maxf(0.0, notice_left - dt)
	steal_notice.visible = notice_left > 0.0
	decision -= dt
	for i in roster.size():
		crossover_left[i] = maxf(0.0, crossover_left[i] - dt)
		boost_support[i] = maxf(0.0, boost_support[i] - dt)
		cooldown[i] = maxf(0.0, cooldown[i] - dt)
		knock_time[i] = maxf(0.0, knock_time[i] - dt)
	var controls_active := not pause_menu.is_open()
	protecting = controls_active and owner_index == 0 and KEYS.held("basquete", "proteger")
	var movement := KEYS.move("basquete")
	if not controls_active:
		movement = Vector2.ZERO
	var marking := controls_active and _marking(0, KEYS.held("basquete", "proteger"))
	_move(0, Vector3(movement.x, 0, movement.y).rotated(Vector3.UP, view_yaw), dt, _run_speed(0, dt, KEYS.held("basquete", "correr") and not movement.is_zero_approx(), protecting or marking))
	if not opening_tip and not _riding_vine(0):
		roster[0].rotation.y = view_yaw
	rigs[0].rotation.y = PI
	var jumping := controls_active and KEYS.held("basquete", "pular")
	var prior_heights: Array = roster.map(func(actor: Node3D): return actor.position.y)
	_tick_jump(dt, jumping)
	if controls_active and practice_lob_queued:
		_try_practice_lob()
	_update_view(dt)
	if controls_active and not opening_tip and not clock_expired and not (chaos != null and chaos.busy(local_slot)):
		_player_actions(dt)
	_bots(dt)
	if chaos != null and not clock_expired:
		chaos.tick(dt)
	_resolve_vertical_contacts(prior_heights)
	_separate_athletes()
	for i in roster.size():
		var velocity: Vector3 = movement_velocity[i]
		velocity.y = jump_speed if i == 0 else float(air_speed[i])
		_pose_athlete(i, velocity, dt)
	_sync_body_guards()
	for index in catch_attempts.keys():
		catch_attempts[index] -= dt
		if catch_attempts[index] <= 0.0:
			catch_attempts.erase(index)
	_step_ball(dt, clock_expired)
	if basket_display_left > 0.0:
		return
	if clock_expired:
		if ball.position.y <= BALL_GROUND_CONTACT and dunk_left <= 0.0:
			_resolve_expired_clock(match_expired)
			return
	else:
		_tick_steal_attempts(dt)
	_animate_hands(dt)
	_update_court_hands(dt)
	_update_hud()


## True once the loose ball has stayed out of reach and still (see
## LODGED_HEIGHT) for LODGED_TIME seconds.
func _ball_lodged(dt: float) -> bool:
	var stuck := owner_index < 0 and not opening_tip and not (chaos != null and chaos.holds_ball()) and not shooting_practice and basket_display_left <= 0.0 \
		and flight_kind not in ["scored", "dunk_reach"] and ball.position.y > LODGED_HEIGHT \
		and ball_velocity.length() < LODGED_SPEED
	lodged_left = lodged_left - dt if stuck else LODGED_TIME
	if lodged_left > 0.0:
		return false
	lodged_left = LODGED_TIME
	return true

var _hoop_obs_cache: Array = []

func _hoop_obstacles() -> Array:
	if not _hoop_obs_cache.is_empty():
		return _hoop_obs_cache
	for side in [-1.0, 1.0]:
		for piece in HOOP_SUPPORT:
			var c: Vector3 = piece[0]
			var sz: Vector3 = piece[1]
			c.z *= side
			_hoop_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, c), sz * 0.5, "poste_cesta"))
		_hoop_obs_cache.append(COLLIDER.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.44, side * BOARD_Z)), BOARD_SIZE * 0.5, "tabela"))
	return _hoop_obs_cache

func _separate_athletes() -> void:
	if roster.size() < 2:
		return
	var entries: Array = []
	for i in roster.size():
		var w := 0.0 if _riding_vine(i) else 1.0
		entries.append({"pos": roster[i].position, "radius": 0.36, "height": 1.65, "weight": w})
	if ATHLETE_PHYSICS.separate_3d(entries, 2):
		for i in roster.size():
			var p: Vector3 = entries[i].pos
			p.x = clampf(p.x, -HALF.x + 0.45, HALF.x - 0.45)
			p.z = clampf(p.z, -HALF.y + 0.45, HALF.y - 0.45)
			roster[i].position = p

func _sync_body_guards() -> void:
	var hoops := _hoop_obstacles()
	for i in roster.size():
		var g := BODY_GUARD.of(roster[i])
		if g == null:
			continue
		if not g.has_meta("hoops_set"):
			g.set_obstacles("cestas", hoops)
			g.set_push_root(roster[i], 0.02)
			g.set_meta("hoops_set", true)
	ATHLETE_PHYSICS.sync_peer_guards(roster, 2.2)

func _resolve_expired_clock(match_expired: bool) -> void:
	if match_expired:
		finished = true
	else:
		_reset_play(1 - shot_team)
		message = "Tempo de posse esgotado"
	_update_hud()


func _settle_dunk_landing(dt: float) -> void:
	if dunk_actor < 0 or release_actor != dunk_actor or court_release_kind != "dunk":
		return
	var actor := roster[dunk_actor]
	if actor.position.y <= 0.0:
		_pose_athlete(dunk_actor, Vector3.ZERO, dt)
		return
	var speed := jump_speed if dunk_actor == 0 else float(air_speed[dunk_actor])
	speed = minf(speed, -1.8) - _jump_gravity() * dt
	actor.position.y = maxf(0.0, actor.position.y + speed * dt)
	speed = speed if actor.position.y > 0.0 else 0.0
	if dunk_actor == 0:
		jump_height = actor.position.y
		jump_speed = speed
	else:
		air_speed[dunk_actor] = speed
	_pose_athlete(dunk_actor, Vector3.UP * speed, dt)

func _player_actions(dt: float) -> void:
	var shoot := KEYS.held("basquete", "arremessar")
	if KEYS.held("basquete", "cancelar"):
		shot_cancelled = true
		shot_charge = -1.0
	if not shoot:
		shot_cancelled = false
	var pass_down := KEYS.held("basquete", "passar")
	var steal := KEYS.held("basquete", "roubar")
	var aim := -camera.basis.z
	if developer_third_person:
		# F3 camera orbits freely, so shots and passes follow the athlete's
		# facing (and the first-person pitch), not the orbit camera.
		aim = Basis.from_euler(Vector3(view_pitch, view_yaw, 0.0)) * Vector3.FORWARD
	if knock_time[0] > 0.0:
		return
	if owner_index == 0:
		if protecting:
			shot_charge = -1.0
			pass_charge = -1.0
		elif shoot and not shot_held and not shot_cancelled:
			if _can_dunk(0):
				_shoot(0, DUNK_RELEASE, aim)
			else:
				shot_charge = 0.0
		if owner_index == 0 and pass_down and not pass_held and not protecting:
			if _can_dunk(0):
				_shoot(0, DUNK_RELEASE, aim)
			else:
				pass_charge = 0.0
				_basket_sound(CHARGE_AUDIO, -2.0)
		if shot_charge >= 0.0:
			shot_charge += dt
			if not shoot and shot_held:
				_shoot(0, shot_charge, aim)
		if owner_index == 0 and pass_charge >= 0.0:
			pass_charge += dt
			if not pass_down and pass_held:
				_release_pass_or_dunk(0, pass_charge, aim)
	elif steal and not steal_held:
		if owner_index < 0:
			request_catch(0)
		else:
			release_motion = 0.28
			release_style = "steal"
			_request_steal(0)
	shot_held = shoot
	pass_held = pass_down
	steal_held = steal

func _bots(dt: float) -> void:
	for i in range(1, roster.size()):
		if session != null and session.seats.values().has(i):
			if chaos != null and chaos.busy(i):
				# A special moves this guest (the host's chaos does).
				continue
			if session.inputs.has(i):
				_remote_tick(i, session.inputs[i], dt)
			continue
		if airtime[i] > 0.0:
			airtime[i] = maxf(0.0, airtime[i] - dt)
			air_speed[i] -= _jump_gravity() * dt
			roster[i].position.y = maxf(0.0, roster[i].position.y + air_speed[i] * dt)
		else:
			roster[i].position.y = 0.0
		if chaos != null and chaos.busy(i):
			continue

		var tactics := bot_tactics.get(i) as BOT_TACTICS
		if tactics == null:
			tactics = BOT_TACTICS.new()
			tactics.configure(self, i)
			add_child(tactics)
			bot_tactics[i] = tactics
		tactics.plan(dt)
		_steer_bot(i, tactics.target, tactics.facing, tactics.speed, dt, tactics.chase)
		if knock_time[i] > 0.0:
			continue
		match tactics.action:
			&"jump":
				if airtime[i] <= 0.0 and roster[i].position.y <= 0.04 and _spend_energy(i, 0.10):
					airtime[i] = 1.12
					air_speed[i] = (7.1 if opening_tip else 6.8) * sqrt(_attr(i, "alcance"))
			&"steal":
				_request_steal(i)
			&"shoot":
				# Only facing the rim, hips square: until then the bot stops and
				# turns to it (tactics.facing), never shooting over its shoulder.
				if not _bot_faces(i, _hoop(_team(i)), float(BOT_ROLES.tuning().get("arremesso_alinhamento_max", 0.45))):
					continue
				decision = 0.55
				var rim := _hoop(_team(i))
				var charge := DUNK_RELEASE if _can_dunk(i) else randf_range(0.37, 0.65)
				_shoot(i, charge, rim + Vector3(randf_range(-0.33, 0.33), 0, 0))
			&"pass":
				# Only facing the receiver, hips square: until then the bot stops
				# and turns to them (tactics.facing).
				if tactics.pass_to < 0 or not _bot_faces(i, roster[tactics.pass_to].position, float(BOT_ROLES.tuning().get("passe_alinhamento_max", 0.3))):
					continue
				decision = 0.55
				_pass(i, tactics.pass_to, randf_range(0.22, 0.49))


## Moves bot [param index] toward [param target], easing in on arrival and
## giving way to the bodies around it; [param chase] (running onto the ball)
## keeps full speed to the ball and gives way less.
## True when bot [param index] faces [param point] within [param limit]
## radians and its hips are square to that facing (the body, head and arms
## pointing where the ball will go).
func _bot_faces(index: int, point: Vector3, limit: float) -> bool:
	var ahead := -roster[index].global_basis.z
	var to_point := point - roster[index].position
	return BOT_ROLES.faces(Vector2(ahead.x, ahead.z), body_frames[index].rotation.y, Vector2(to_point.x, to_point.z), limit)

func _steer_bot(index: int, target: Vector3, facing: Vector3, speed: float, dt: float, chase := false) -> void:
	var at := roster[index].position
	var goal := target - at
	goal.y = 0.0
	var distance := goal.length()
	var direction := goal.normalized() * (1.0 if chase and distance > 0.05 else smoothstep(0.22, 1.25, distance))
	var give := float(BOT_ROLES.tuning().get("perseguir_afastar", 0.3)) if chase else 1.0
	for other in roster.size():
		if other == index or absf(at.y - roster[other].position.y) >= BODY_HEIGHT:
			continue
		var offset := at - roster[other].position
		offset.y = 0.0
		var gap := offset.length()
		if gap <= 0.01:
			direction += Vector3.LEFT if index < other else Vector3.RIGHT
		elif gap < 1.25:
			direction += offset / gap * (1.25 - gap) * 1.20 * give
	var old_yaw := roster[index].rotation.y
	_move(index, direction.limit_length(), dt, speed)
	if _bot_defending(index):
		facing = ball.position - roster[index].position
	facing.y = 0.0
	var desired_yaw := roster[index].rotation.y
	if facing.length_squared() > 0.09:
		desired_yaw = atan2(-facing.x, -facing.z)
	roster[index].rotation.y = lerp_angle(old_yaw, desired_yaw, 1.0 - exp(-11.0 * dt))

func request_catch(index: int) -> void:
	if _ball_in_basket():
		return
	if not finished and basket_display_left <= 0.0 and flight_kind not in ["scored", "dunk_reach"] and owner_index < 0 and knock_time[index] <= 0.0:
		catch_attempts[index] = 0.30

func _spend_energy(index: int, cost: float) -> bool:
	if stamina[index] < cost:
		if index == 0:
			message = "Sem estamina · pare ou caminhe para recuperar"
		return false
	stamina[index] -= cost * _stamina_cost(index)
	return true

func _request_boost_support(index: int) -> void:
	if roster.size() < 2 or opening_tip or finished:
		return
	var helper := index
	if owner_index == index:
		helper = -1
		var nearest := 2.25
		for mate in roster.size():
			if mate == index or _team(mate) != _team(index) or _human_slot(mate):
				continue
			var distance := _flat_distance(roster[index].position, roster[mate].position)
			if distance < nearest and not _air_carry(mate) and knock_time[mate] <= 0.0:
				helper = mate
				nearest = distance
	if helper < 0 or owner_index == helper or _air_carry(helper) or knock_time[helper] > 0.0 or boost_support[helper] > 0.0:
		return
	if _spend_energy(helper, 0.12):
		boost_support[helper] = SUPPORT_TIME
		movement_velocity[helper] = Vector3.ZERO
		message = "Pesinho pronto · pule perto do aliado"

## Takeoff speed of a person's jump held [param seconds]: the charge scales
## the jump, except a teammate's boost, which sets its own height.
func _charged_takeoff(index: int, seconds: float) -> float:
	var takeoff := _jump_with_support(index)
	return takeoff if boosted_jump[index] else takeoff * MEC.jump_factor(seconds)

func _jump_with_support(index: int) -> float:
	boosted_jump[index] = false
	# Alcance raises the jump: height grows with the multiplier (speed with its root).
	var takeoff := 7.1 * sqrt(_attr(index, "alcance"))
	if owner_index != index:
		return takeoff
	for mate in roster.size():
		if mate == index or _team(mate) != _team(index) or boost_support[mate] <= 0.0:
			continue
		if _flat_distance(roster[index].position, roster[mate].position) <= 1.45:
			boost_support[mate] = 0.36
			boosted_jump[index] = true
			message = "Impulso do aliado! Mire para enterrar."
			return sqrt(2.0 * _jump_gravity() * 2.85)
	return takeoff

func _run_speed(index: int, dt: float, wants_run: bool, guarding: bool) -> float:
	var running: bool = wants_run and not guarding and not _riding_vine(index) and knock_time[index] <= 0.0
	# Velocidade (and fatigue, Arranque) scales every pace; fôlego the drain.
	var pace := _attr(index, "velocidade")
	if running and stamina[index] > 0.07:
		stamina[index] = maxf(0.0, stamina[index] - dt * 0.43 * _stamina_cost(index))
		return RUN_SPEED * pace
	return (2.65 if guarding else WALK_SPEED) * pace

## Multiplier of the stamina slot [param index] spends (fôlego, Pulmão de aço).
func _stamina_cost(index: int) -> float:
	return athlete_attrs[index].stamina_cost() if index >= 0 and index < athlete_attrs.size() else 1.0

func _move(index: int, direction: Vector3, dt: float, speed: float) -> void:
	if knock_time[index] > 0.0 or _riding_vine(index) or boost_support[index] > 0.0:
		movement_velocity[index] = Vector3.ZERO
		roster[index].rotation.z = lerpf(roster[index].rotation.z, 1.12 if knock_time[index] > 0.0 and index != 0 else 0.0, 1.0 - exp(-11.0 * dt))
		return
	roster[index].rotation.z = lerpf(roster[index].rotation.z, 0.0, 1.0 - exp(-10.0 * dt))
	roster[index].rotation.x = lerpf(roster[index].rotation.x, 0.0, 1.0 - exp(-10.0 * dt))
	direction.y = 0.0
	var previous: Vector3 = movement_velocity[index]
	var vine_flight := last_vine.has(index) and roster[index].position.y > 0.05
	var desired := direction.limit_length() * speed
	if chaos != null:
		desired *= chaos.speed_scale(index)
	if vine_flight:
		desired = previous if direction.is_zero_approx() else direction.normalized() * maxf(previous.length(), speed)
	var next := previous.lerp(desired, 1.0 - exp(-0.9 * dt)) if vine_flight else LOCOMOTION.velocity(previous, desired, dt, chaos.braking_scale() if chaos != null else 1.0)
	movement_velocity[index] = next
	var athlete := roster[index]
	var start := athlete.position
	for axis in [0, 2]:
		var candidate := athlete.position
		var limit := HALF.x if axis == 0 else HALF.y
		candidate[axis] = clampf(candidate[axis] + next[axis] * dt, -limit + 0.35, limit - 0.35)
		if axis == 2 and dunk_actor == index and dunk_left > 0.0:
			var rim := _hoop(shot_team)
			var rim_side := signf(rim.z)
			candidate.z = rim_side * minf(candidate.z * rim_side, absf(rim.z) - 0.78)
		for other in roster:
			if other == athlete or absf(candidate.y - other.position.y) >= BODY_HEIGHT:
				continue
			if _flat_distance(candidate, other.position) < minf(BODY_WIDTH, _flat_distance(athlete.position, other.position)):
				candidate[axis] = athlete.position[axis]
				break
		if chaos != null and candidate.y < 0.6 and chaos.blocked(candidate) and not chaos.blocked(athlete.position):
			candidate[axis] = athlete.position[axis]
		athlete.position = candidate
	var actual := (athlete.position - start) / maxf(dt, 0.001)
	movement_velocity[index] = actual
	if athlete.position.y <= 0.04 and speed < RUN_SPEED and actual.length_squared() < 20.0:
		stamina[index] = minf(1.0, stamina[index] + dt * 0.18)
	if actual.length_squared() > 0.01:
		athlete.rotation.y = atan2(-actual.x, -actual.z)
		rigs[index].rotation.y = PI

func _resolve_vertical_contacts(prior_heights: Array) -> void:
	for i in roster.size():
		for j in range(i + 1, roster.size()):
			if _flat_distance(roster[i].position, roster[j].position) >= BODY_WIDTH:
				continue
			var lower := i if prior_heights[i] <= prior_heights[j] else j
			var upper := j if lower == i else i
			if roster[upper].position.y - roster[lower].position.y >= BODY_HEIGHT:
				continue
			var lower_rise := roster[lower].position.y - float(prior_heights[lower])
			if lower_rise > 0.0:
				roster[lower].position.y = float(prior_heights[lower])
				_stop_vertical_motion(lower)
			if roster[upper].position.y - roster[lower].position.y < BODY_HEIGHT:
				roster[upper].position.y = roster[lower].position.y + BODY_HEIGHT
				_stop_vertical_motion(upper)

func _stop_vertical_motion(index: int) -> void:
	if index == 0:
		jump_height = roster[0].position.y
		jump_speed = 0.0
	else:
		air_speed[index] = 0.0

func _pose_athlete(index: int, velocity: Vector3, dt: float) -> void:
	var rig := rigs[index]
	_turn_body(index, velocity, dt)
	var speed := Vector2(velocity.x, velocity.z).length()
	var grounded: bool = roster[index].position.y <= 0.04
	if not locomotion_states.has(index):
		locomotion_states[index] = LOCOMOTION.new()
	var locomotion: LOCOMOTION = locomotion_states[index]
	locomotion.update(dt, speed, grounded, velocity.y, _bot_in_stance(index) or _defending(index))
	var weight := 1.0 - exp(-16.0 * dt)
	var air_pitch := clampf(-velocity.y * 0.016, -0.14, 0.14)
	var rebound_reach := _receive_weight(index) if not grounded and _airborne_rebound(index) else 0.0
	var lean_to_ball := Vector3.ZERO
	if rebound_reach > 0.0:
		var horizontal := ball.global_position - roster[index].global_position
		var local := Basis(Vector3.UP, rig.global_rotation.y).inverse() * Vector3(horizontal.x, 0.0, horizontal.z)
		lean_to_ball = local.limit_length(0.55) * rebound_reach * 0.52
		air_pitch = lerpf(air_pitch, lean_to_ball.z, rebound_reach)
	rig.rotation.x = lerpf(rig.rotation.x, 0.0 if grounded else air_pitch, weight)
	var tuning := DRIBBLE_PATH.tuning()
	var gait := gaits.get(index) as GAIT
	if gait == null:
		gait = GAIT.new()
		gaits[index] = gait
	gait.defensive = _bot_in_stance(index) or _defending(index) or _is_guarding(index)
	var corner := _transitions(index, gait, velocity, grounded, dt)
	var swipe_lean := -_steal_side(index) * 0.045 if steal_attempts.has(index) else 0.0
	# Leaning into a curve or a cut (the rig is turned half a turn: + tilts
	# the athlete to its right, so a left turn takes a negative tilt).
	var limit := float(tuning.get("inclinacao_curva_max", 0.16))
	var corner_lean := -clampf(corner * float(tuning.get("inclinacao_curva", 0.012)), -limit, limit) if grounded else 0.0
	rig.rotation.z = lerpf(rig.rotation.z, swipe_lean + corner_lean - lean_to_ball.x, weight)
	var supporting := boost_support[index] > 0.0
	# Braking and stepping into the stance keep a quick rhythm (a standing
	# cycle would take most of a second to place the feet).
	var pace := maxf(gait.brake * float(brake_speeds.get(index, 0.0)), float(tuning.get("parada_ritmo", 2.65)) if float(settle_times.get(index, 0.0)) > 0.0 else 0.0)
	gait.advance(tuning, dt, maxf(speed, pace))
	gait_phase[index] = gait.phase
	var animator := MOTION.from_rig(rig) as MOTION
	if animator == null:
		return
	var clip := "idle"
	var phase := -1.0
	if supporting:
		clip = "sit"
		phase = 0.56
	elif release_actor == index and court_release_left > 0.0:
		if court_release_kind == "dunk":
			clip = "idle" if grounded else "spike"
			phase = 0.0 if grounded else clampf(1.0 - court_release_left / 0.64, 0.0, 1.0)
		elif court_release_kind == "shot" and grounded:
			# Jump shot: straight legs, toes down, in a small hop (lift below).
			# The jump_rise clip tucks the knees back, unlike a real shooter.
			clip = "idle"
			phase = 0.0
		else:
			# Volleyball set/receive clips fold the shoulders into the head during
			# a basketball release. The procedural basketball hands carry the action.
			clip = "idle"
	elif steal_attempts.has(index):
		# Keep the torso composed; the ball tap is authored by the arm IK path.
		clip = "idle"
	elif _riding_vine(index):
		clip = "idle"
		phase = 0.0
	elif not grounded:
		if rebound_reach > 0.0:
			# Keep the chest tall so the reach starts from the shoulders at the apex.
			clip = "idle"
			phase = 0.0
		else:
			clip = "jump_rise" if velocity.y >= 0.0 else "jump_fall"
	elif _charging_shot(index) or (_is_guarding(index) and speed <= 0.18):
		# Keep the torso composed; apply the triple-threat body pose procedurally.
		# Guarding the ball on the move steps (a slide sideways) instead.
		clip = "idle"
		phase = 0.0
	elif speed > 0.18:
		clip = "sprint" if speed >= 4.8 else "jog"
	var moving := clip in ["sprint", "jog"]
	_turn_hips(index, velocity, dt, moving and grounded and _third_person_dribble(index) \
		and not gait.defensive and not (owner_index == index and ball_gathered))
	# The head follows the body (the way it moves); at most a glance back to
	# the play (cabeca_olhar_jogo_max, radians).
	var glance := float(tuning.get("cabeca_olhar_jogo_max", 0.0))
	animator.hip_look = clampf(-body_frames[index].rotation.y, -glance, glance)
	var run_intensity := locomotion.run
	var stride := Vector2(gait_phase[index], run_intensity) if moving else Vector2(-1.0, 0.0)
	var pivoting := not moving and grounded and float(turn_rates.get(index, 0.0)) > PIVOT_FROM
	_drive_stride(index, animator, gait, grounded and _shot_release(index) < 0.0, moving or pivoting, velocity, dt)
	if grounded:
		animator.gait_bounce -= locomotion.landing
	animator.lean = float(lean_now.get(index, 0.0)) + locomotion.landing * 0.45
	# Keep the source clip subtle; the synced procedural stride drives the actual run.
	var animation_pace := lerpf(0.86, 1.18, run_intensity) if moving else 1.0
	var avatar_motion := rig.global_basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
	var stride_direction := Vector2(avatar_motion.x, avatar_motion.z).normalized()
	var hop := _shot_release(index)
	animator.head_tilt = SHOT_HEAD_TILT * _shot_lift(index) if _charging_shot(index) \
		else (SHOT_HEAD_TILT * 0.8 if hop >= 0.0 else 0.0)
	if basket_display_left > 0.0 and grounded and not moving:
		clip = "nice1" if _team(index) == shot_team else "idle"
		phase = -1.0
	# Natural human stride: pelvis turns, drops and shifts laterally over each
	# supporting foot while the shoulders counter-rotate and the torso leans into the run.
	animator.trunk_twist_scale = GAIT_TRUNK_TWIST
	animator.pelvis_swing = GAIT_PELVIS_SWING
	animator.pelvis_roll = GAIT_PELVIS_ROLL
	animator.hip_shift = GAIT_HIP_SHIFT
	animator.trunk_roll = GAIT_TRUNK_ROLL
	animator.trunk_bob = GAIT_TRUNK_BOB
	animator.run_lean_extra = GAIT_RUN_LEAN
	animator.arm_swing_scale = GAIT_ARM_SWING
	animator.walk_blend = 1.0 - smoothstep(1.2, 2.5, speed) if moving else 0.0
	animator.ease_wrists = true
	animator.continuous_forearm_twist = true
	animator.forearm_twist_step = deg_to_rad(540.0) * maxf(dt, 0.001)
	animator.animate(clip, dt, animation_pace, basket_display_left > 0.0, phase, grounded and hop < 0.0, stride, moving, stride_direction)
	var shooting := _charging_shot(index) or hop >= 0.0
	if grounded and not moving and not shooting:
		animator.alive = 1.0
		# Eyes on the ball: the head follows it (the rig faces the other way, so
		# the athlete's -z is the avatar's +z).
		var to_ball := roster[index].to_local(ball.position)
		if owner_index != index and Vector2(to_ball.x, to_ball.z).length() > 0.5:
			animator.head_turn = clampf(atan2(-to_ball.x, -to_ball.z), -HEAD_TURN_MAX, HEAD_TURN_MAX) * -1.0
	if grounded and index == local_slot and jump_charge >= 0.0 and not _charging_shot(index):
		# Counter-movement crouch anticipation while charging a jump.
		var load_frac := clampf(jump_charge / 0.45, 0.0, 1.0)
		animator.apply_basketball_stance(1.0, 0.0, lerpf(1.15, 2.35, load_frac), 0.06, 0.9)
	elif grounded and _charging_shot(index):
		# Shot dip: knees bend at the start, then extend as the ball rises to
		# the set point; the shooting-side foot slightly ahead.
		var shooting_hand := preferred_hand if index == local_slot else float(remote_controls.get(index, {}).get("hand", 1.0))
		animator.apply_basketball_stance(1.0, signf(shooting_hand) if shooting_hand != 0.0 else 1.0, lerpf(2.2, 0.8, _shot_lift(index)))
	elif grounded and not moving and locomotion.landing > 0.001:
		# With no travelling stride, bend the planted legs to absorb the landing.
		animator.apply_basketball_stance(1.0, 0.0, 0.8 + locomotion.landing * 16.0)
	elif grounded and not moving and _is_guarding(index):
		var controls: Dictionary = remote_controls.get(index, {})
		var dominant := preferred_hand if index == local_slot else float(controls.get("hand", 1.0))
		animator.apply_basketball_stance(1.0, _guard_side(index, dominant))
	elif grounded and not moving and owner_index == index and not ball_gathered:
		# Dribbling in place: low, with the foot opposite the ball forward, so the
		# ball bounces beside the back foot, not into the front one. The rig is
		# turned half a turn under the athlete, so the stance's lead side is the
		# mirror of the athlete's: the ball's own side here leads the other foot.
		animator.dribble_bob = 1.0 - _dribble_level(index)
		animator.apply_basketball_stance(0.9, signf(visible_hand) if visible_hand != 0.0 else 1.0, 1.4)
	elif grounded and not moving and _defending(index):
		# Defensive stance: feet well wider than the shoulders, square to the ball,
		# knees bent and hips low, the trunk upright (not bent over).
		animator.apply_basketball_stance(1.0, 0.0, 2.4, DEFENSE_STANCE_WIDTH, 0.4)
	elif grounded and not moving and not supporting and not _riding_vine(index):
		# Off the ball: an athletic ready stance (soft knees, a foot a little
		# ahead), never the straight-legged stand of the source clips.
		animator.apply_basketball_stance(0.8, 1.0 if index % 2 == 0 else -1.0, 0.75)
	if hop >= 0.0 and grounded:
		# Visual hop of the jump shot; the gameplay body stays on the floor.
		rig.position.y = SHOT_HOP * sin(hop * PI)
	else:
		rig.position.y = lerpf(rig.position.y, 0.0, weight)

	if grounded and index == dunk_actor and court_release_kind == "dunk" and basket_display_left > 0.0 and dunk_landing_age < 0.24:
		_support_dunk_landing(index, animator)
		dunk_landing_age += dt

func _support_dunk_landing(index: int, motion: MOTION) -> void:
	var skeleton := motion.experimental_skeleton
	if skeleton == null:
		return
	var feet := {}
	for side in [-1.0, 1.0]:
		if not motion.pose_ankles.has(side):
			continue
		var bone := skeleton.find_bone("Foot.R" if side > 0.0 else "Foot.L")
		if bone < 0:
			continue
		var ankle: Vector3 = motion.pose_ankles[side]
		var rest := skeleton.to_global(skeleton.get_bone_global_rest(bone).origin)
		if not dunk_landing_anchors.has(side):
			dunk_landing_anchors[side] = Vector2(ankle.x, ankle.z)
		var anchor: Vector2 = dunk_landing_anchors[side]
		var current := Vector2(ankle.x, ankle.z)
		var support := 1.0 - smoothstep(0.15, 0.24, dunk_landing_age)
		# Keep the foot where it touched down while the torso settles.
		# Give the authored stance back as the recovery ends.
		var horizontal := current.lerp(anchor, support)
		ankle = Vector3(horizontal.x, lerpf(ankle.y, rest.y, support), horizontal.y)
		feet[side] = {"ankle": ankle, "pitch": 0.0}
	var body_basis := body_frames[index].global_basis
	motion.gait_feet = feet
	motion.gait_knees = -body_basis.z.normalized()
	motion.gait_right = body_basis.x.normalized()
	motion.gait_knees_out = 0.0
	motion.gait_weight = 1.0
	motion._apply_gait_legs()
	motion._sync_leg_supports()
	motion.gait_weight = 0.0

## Turns athlete [param index]'s drawn body (hips, trunk, arms, ball) toward
## where it moves when [param allowed] and faster than a slide; otherwise back
## to the facing. See hip_turns.
func _turn_hips(index: int, velocity: Vector3, dt: float, allowed: bool) -> void:
	var tuning := DRIBBLE_PATH.tuning()
	var speed := Vector2(velocity.x, velocity.z).length()
	var wanted := 0.0
	if allowed and speed > 0.3:
		var local := Vector3(velocity.x, 0.0, velocity.z).rotated(Vector3.UP, -roster[index].rotation.y)
		var angle := atan2(-local.x, -local.z)
		var was := float(hip_turns.get(index, 0.0))
		if absf(angle) > HIP_BACK_HOLD and absf(was) > PI * 0.5 and signf(angle) != signf(was):
			angle = signf(was) * (TAU - absf(angle))
		wanted = angle * smoothstep(float(tuning.get("quadril_virar_de", 2.75)), float(tuning.get("quadril_virar_ate", 3.25)), speed)
	var frame := body_frames[index]
	# Squaring up to shoot is quick (quadril_endireitar_arremesso); other turns
	# ease at HIP_TURN_RATE. Plain lerp (not lerp_angle): the turn goes the way
	# it was set, never the short way round through the facing's back.
	var rate := float(tuning.get("quadril_endireitar_arremesso", 30.0)) if _charging_shot(index) or _shot_release(index) >= 0.0 else HIP_TURN_RATE
	frame.rotation.y = lerpf(frame.rotation.y, wanted, 1.0 - exp(-rate * dt))
	hip_turns[index] = frame.rotation.y

## The drawn body of athlete [param index] turns a little behind the facing
## (the rig carries the lag), and the trunk leans into starts and back against
## stops. Only the look: the game's facing and position are unchanged.
func _turn_body(index: int, velocity: Vector3, dt: float) -> void:
	var yaw := roster[index].rotation.y
	var turned := wrapf(yaw - float(body_yaws.get(index, yaw)), -PI, PI)
	body_yaws[index] = yaw
	var lag := clampf(wrapf(float(body_lags.get(index, 0.0)) - turned, -PI, PI), -MAX_BODY_LAG, MAX_BODY_LAG)
	lag *= exp(-dt / BODY_TURN_EASE)
	body_lags[index] = lag
	turn_rates[index] = lerpf(float(turn_rates.get(index, 0.0)), absf(turned) / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	rigs[index].rotation.y = PI + lag
	var ahead := -body_frames[index].global_basis.z
	var forward_speed := Vector3(velocity.x, 0.0, velocity.z).dot(Vector3(ahead.x, 0.0, ahead.z).normalized())
	var accel := (forward_speed - float(forward_speeds.get(index, forward_speed))) / maxf(dt, 0.001)
	forward_speeds[index] = forward_speed
	var wanted := clampf(accel * ACCEL_LEAN, LEAN_LIMIT.x, LEAN_LIMIT.y)
	lean_now[index] = lerpf(float(lean_now.get(index, 0.0)), wanted, 1.0 - exp(-6.0 * dt))

## Hands the court stride (planted feet, swing arcs, bounce) to athlete
## [param index]'s motion when [param stepping]; otherwise lets the feet go,
## so they plant afresh when the athlete moves again.
func _drive_stride(index: int, animator: MOTION, gait: GAIT, on_floor: bool, stepping: bool, velocity: Vector3, dt: float) -> void:
	var tuning := DRIBBLE_PATH.tuning()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	# Moving, or turning on the spot: then the feet step around with the body;
	# braking, they finish the stop.
	var pivot := smoothstep(PIVOT_FROM * 0.8, PIVOT_FULL, float(turn_rates.get(index, 0.0)))
	var wanted := maxf(maxf(GAIT.weight(tuning, flat.length()), pivot) if stepping else 0.0, gait.brake)
	# Coming to a stop, the feet step into the stance's places first; the steps
	# fade out only once both are down there (or after STOP_STEPS_MAX).
	gait.rest_feet = animator.pose_ankles
	# (Turning on the spot keeps its own pivot steps: the stance's places turn
	# with the body there.)
	var stopping := pivot <= 0.0
	gait.settle = (1.0 - smoothstep(0.3, 1.2, flat.length())) * (1.0 - gait.brake) if stopping else 0.0
	var settling := float(settle_times.get(index, 0.0))
	settling = settling + dt if stopping and wanted < 1.0 and not gait.settled and float(gait_shares.get(index, 0.0)) > 0.0 else 0.0
	settle_times[index] = settling
	if settling > 0.0 and settling < STOP_STEPS_MAX:
		wanted = 1.0
	# Easing: steps come in fast and fade out over the last of a stop.
	var was := float(gait_shares.get(index, 0.0))
	var rate := float(tuning.get("passada_entrar", 30.0)) if wanted > was else float(tuning.get("passada_sair", 10.0))
	var share := lerpf(was, wanted, 1.0 - exp(-rate * dt)) if on_floor else 0.0
	if share < 0.02 and wanted <= 0.0:
		share = 0.0
	gait_shares[index] = share
	if share <= 0.0 or animator.experimental_skeleton == null:
		gait.release()
		animator.gait_weight = 0.0
		animator.gait_slide = 0.0
		return
	var actor := roster[index]
	if not ankle_heights.has(index):
		var skeleton := animator.experimental_skeleton
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Foot.R")).origin
		ankle_heights[index] = (skeleton.global_transform * rest).y - actor.global_position.y
	# The drawn body (it lags the facing a little while turning).
	var basis := body_frames[index].global_basis.orthonormalized() * Basis(Vector3.UP, float(body_lags.get(index, 0.0)))
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var forward := Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
	var feet := gait.feet(tuning, actor.global_position, right, flat, float(ankle_heights[index]))
	animator.gait_bounce = float(feet.bounce)
	feet.erase("bounce")
	animator.gait_feet = feet
	# Knees point the way the athlete faces, a little outward.
	animator.gait_knees = forward
	animator.gait_right = right
	# Sliding, the knees stay out over the toes.
	# Sliding or backpedalling: the low defensive carriage.
	animator.gait_slide = maxf(gait.slide_weight, gait.backpedal_weight)
	if locomotion_states.has(index):
		# Blend the low torso when entering or leaving defense, including forwards.
		animator.gait_slide = maxf(animator.gait_slide, locomotion_states[index].defense * 0.65)
	animator.gait_knees_out = gait.slide_weight * 0.6
	animator.gait_weight = share

## Reads athlete [param index]'s change of velocity this frame and sets the
## stride's transitions (gait.gd brake, start, cut): a hard stop from speed
## plants a braking step, a start from standing steps off at once with longer
## first steps, a sharp change of direction at speed plants the outside foot.
## Returns the sideways acceleration of curving (m/s², + = turning left) for
## the lean into the turn.
func _transitions(index: int, gait: GAIT, velocity: Vector3, grounded: bool, dt: float) -> float:
	var tuning := DRIBBLE_PATH.tuning()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var speed := flat.length()
	var before: Vector3 = last_flat_velocities.get(index, flat)
	last_flat_velocities[index] = flat
	var speed_before := before.length()
	var step := maxf(dt, 0.001)
	if grounded and speed_before > float(tuning.get("frenagem_de", 1.8)) \
			and (speed_before - speed) / step > float(tuning.get("frenagem_desaceleracao", 8.0)) and speed < speed_before * 0.85:
		if gait.brake < 0.5:
			brake_speeds[index] = speed_before
			gait.brake_dir = before / speed_before
		gait.brake = 1.0
	else:
		gait.brake = maxf(0.0, gait.brake - dt / float(tuning.get("frenagem_tempo", 0.3)))
	# Match the planted braking foot to the body's remaining stopping distance.
	gait.brake_reach = speed * speed / (2.0 * LOCOMOTION.BRAKING)
	if speed_before < 0.3 and speed >= 0.3 and float(gait_shares.get(index, 0.0)) < 0.1:
		# Off at once: one foot is already pushing, the other steps.
		gait.start = 1.0
		gait.phase = GAIT.stance_share(tuning, speed)
	else:
		gait.start = maxf(0.0, gait.start - dt / float(tuning.get("arranque_tempo", 0.35)))
	var corner := 0.0
	if speed > 0.5 and speed_before > 0.5:
		var rate := wrapf(atan2(-flat.x, -flat.z) - atan2(-before.x, -before.z), -PI, PI) / step
		corner = speed * rate
		if grounded and speed > float(tuning.get("corte_de", 2.0)) and absf(rate) > float(tuning.get("corte_giro", 5.0)):
			gait.cut = signf(rate)
	gait.cut = move_toward(gait.cut, 0.0, dt / float(tuning.get("corte_tempo", 0.25)))
	return corner

## On the ground, not on the ball and the other team has it: the athlete
## takes a defensive stance (body) and spreads the arms (hands).
func _bot_defending(index: int) -> bool:
	if _human_slot(index) or opening_tip or finished or knock_time[index] > 0.0 \
			or roster[index].position.y > 0.1 or _riding_vine(index):
		return false
	if owner_index >= 0:
		return _team(owner_index) != _team(index)
	return flight_kind in ["pass", "shot", "dunk_reach"] and shot_team != _team(index)

## A defending bot close to the play (marking the ball handler or near the
## ball, BOT_ROLES.defensive_stance): only then it crouches with arms wide.
func _bot_in_stance(index: int) -> bool:
	if not _bot_defending(index):
		return false
	var marker := owner_index >= 0 and int(bot_roles.get("marca%d" % _team(index), -1)) == index
	return BOT_ROLES.defensive_stance(BOT_ROLES.tuning(), marker, _flat_distance(roster[index].position, ball.position))

func _defending(index: int) -> bool:
	if _bot_defending(index):
		return _bot_in_stance(index) and not steal_attempts.has(index)
	return owner_index >= 0 and _team(owner_index) != _team(index) and roster[index].position.y < 0.1 \
		and Vector2(movement_velocity[index].x, movement_velocity[index].z).length() < 3.0 \
		and not steal_attempts.has(index) and not _riding_vine(index)

## Holding the guard key (Q) without the ball while the other team has it:
## athlete [param index] marks in a defensive stance, at the guard's speed, so
## it slides sideways and backpedals instead of running (_defending poses it).
func _marking(index: int, guard_held: bool) -> bool:
	return guard_held and owner_index >= 0 and owner_index != index and _team(owner_index) != _team(index)

func _is_guarding(index: int) -> bool:
	if index == local_slot:
		return protecting
	return bool(remote_controls.get(index, {}).get("guard", false))

func _guard_side(index: int, fallback: float) -> float:
	var side := -1.0 if fallback < 0.0 else 1.0
	if index < 0 or index >= roster.size():
		return side
	var nearest_distance := 2.6
	var nearest_offset := Vector3.ZERO
	for other_index in roster.size():
		if _team(other_index) == _team(index):
			continue
		var distance := _flat_distance(roster[index].position, roster[other_index].position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_offset = roster[index].to_local(roster[other_index].position)
	if absf(nearest_offset.x) > 0.14:
		side = -signf(nearest_offset.x)
	return side


func _can_dunk(index: int) -> bool:
	var aerial := aerial_finish == index
	var assisted := boosted_jump[index] or aerial or last_vine.has(index)
	var rim := _hoop(_team(index))
	var feet := roster[index].position
	var court_clearance := (rim.z - feet.z) * signf(rim.z)
	return assisted and not _riding_vine(index) and roster[index].position.y > (0.75 if aerial else 1.30) \
		and court_clearance >= 0.78 and _flat_distance(feet, rim) < (2.35 if aerial else 1.8)

func _show_shot_energy_notice() -> void:
	shot_energy_notice_left = 1.65
	shot_energy_notice.show()


func _shoot(index: int, duration: float, aim: Vector3) -> void:
	if not _spend_energy(index, SHOT_ENERGY):
		if _human_slot(index):
			shot_energy_denials[index] = int(shot_energy_denials.get(index, 0)) + 1
		if index == local_slot:
			_show_shot_energy_notice()
			shot_charge = -1.0
			pass_charge = -1.0
		return
	var rim := _hoop(_team(index))
	var from := _held_position() if index == local_slot else ball.position
	var distance := _flat_distance(from, rim)
	var dunk := _can_dunk(index)
	# Força widens the dunk timing window.
	if dunk and not last_vine.has(index) and aerial_finish != index and absf(duration - DUNK_RELEASE) > DUNK_TOLERANCE * _attr(index, "forca"):
		var miss_target := rim + Vector3(0.66 if duration > DUNK_RELEASE else -0.66, 0.0, 0.22)
		shot_shooter = index
		shot_team = _team(index)
		shot_value = 2
		_begin_flight(from, miss_target, 0.42, "loose")
		message = "Enterrada cedo demais" if duration < DUNK_RELEASE else "Enterrada tarde demais"
		return
	var target := aim
	if not _human_slot(index) and not dunk:
		var bot_motion: Vector3 = movement_velocity[index]
		var nearest := INF
		for other in roster.size():
			if _team(other) != _team(index):
				nearest = minf(nearest, _flat_distance(roster[other].position, roster[index].position))
		# Técnica tightens the bot's aim (standardized spread scale).
		var spread := BOT_ROLES.shot_spread(BOT_ROLES.tuning(), distance, Vector2(bot_motion.x, bot_motion.z).length(), nearest) * ATTR.spread_scale(_attr(index, "tecnica"))
		var angle := randf_range(0.0, TAU)
		var miss := sqrt(randf()) * spread
		target += Vector3(cos(angle), 0.0, sin(angle)) * miss
		# Força sets how far the bot can comfortably launch the ball.
		var bot_forca := _attr(index, "forca", "saque" if _is_three_point(roster[index].position, rim) else "")
		var bot_max_range := 11.5 * ATTR.power_scale(bot_forca, 1.35)
		if distance > bot_max_range:
			var short_by := clampf((distance - bot_max_range) * 0.45, 0.0, 2.2)
			var to_rim := Vector3(rim.x - from.x, 0.0, rim.z - from.z).normalized()
			target -= to_rim * short_by
	if dunk:
		shot_shooter = index
		shot_team = _team(index)
		shot_value = chaos.dunk_value(index, 2) if chaos != null else 2
		dunk_actor = index
		dunk_landing_anchors.clear()
		dunk_landing_age = 0.0
		dunk_from = from
		_launch_ball(from, Vector3.ZERO, "dunk_reach")
		dunk_left = DUNK_REACH_TIME
		court_release_kind = "dunk"
		court_release_left = 0.64
		message = "Enterrada!"
		return
	shot_shooter = index
	shot_team = _team(index)
	shot_value = 3 if _is_three_point(roster[index].position, rim) else 2
	if chaos != null:
		shot_value = chaos.shot_value(index, shot_value)
	var force := clampf(duration / SHOT_FULL_CHARGE, 0.0, 1.0)
	var base_flight := clampf(1.04 + distance * 0.050, 1.08, 2.15)
	var duration_flight := 0.40 if dunk else base_flight * lerpf(1.17, 0.80, force)
	if _human_slot(index) and not dunk:
		# The ball heads where the crosshair points; let go inside the arc
		# meter's green band, it flies with the power that reaches the rim as
		# aimed (mecanicas_1p.gd shot_zone).
		if index == local_slot and not developer_third_person:
			# The view draws the ball low (clear of the crosshair); it leaves
			# from the set point over the forehead, where everyone else sees
			# it, and the drawing slides onto its path (_animate_hands).
			shot_release_from = ball_visual.global_position
			shot_release_left = SHOT_RELEASE_EASE
			from = _shot_release_point(index)
		aim = _aim_through_crosshair(index, from, aim, rim)
		var zone := _shot_zone(index, from, aim, rim)
		var held := MEC.snap_power(clampf(duration / SHOT_FULL_CHARGE, 0.0, 1.0), zone) * SHOT_FULL_CHARGE
		_launch_ball(from, _human_shot_velocity(index, from, aim, held, rim), "shot")
	else:
		_begin_flight(from, target, duration_flight, "shot")
	message = "Arremesso de %d pontos" % shot_value

## Launch velocity of a person's jump shot from [param from] along
## [param aim], held [param duration] seconds, at [param rim]: força (Canhão
## on threes) scales launch speed and max reachable distance, técnica pulls
## a shot aimed at the rim toward the ideal arc and controls execution
## precision (low técnica adds real angular and power scatter on release),
## the run carries into it and, in the air, the rise shakes it ([param steady]
## leaves random scatter and air shake out: the arc meter asks this with it).
func _human_shot_velocity(index: int, from: Vector3, aim: Vector3, duration: float, rim: Vector3, steady := false) -> Vector3:
	var force := clampf(duration / SHOT_FULL_CHARGE, 0.0, 1.0)
	var distance := _flat_distance(from, rim)
	var is_three := _is_three_point(roster[index].position, rim)
	var forca_mult := _attr(index, "forca", "saque" if is_three else "")
	var tec_mult := _attr(index, "tecnica")
	var launch_speed := MEC.shot_launch_speed(force, forca_mult)
	var lift := MEC.shot_lift(force)
	if _air_carry(index):
		lift *= 0.78
	var arc_direction := (aim.normalized() + Vector3.UP * lift).normalized()
	var momentum: Vector3 = movement_velocity[index]
	var supported := smoothstep(0.12, 0.34, duration)
	var toward := rim - from
	var flat_direction := Vector3(arc_direction.x, 0, arc_direction.z).normalized()
	if flat_direction.dot(Vector3(toward.x, 0, toward.z).normalized()) > 0.985 and not _air_carry(index):
		var t := clampf(distance / maxf(launch_speed * Vector2(arc_direction.x, arc_direction.z).length(), 1.0), 0.3, 2.0)
		var ideal := (toward + Vector3.UP * (0.5 * _gravity() * t * t)).normalized()
		# Técnica pulls the shot toward the ideal arc (0.15 at the base);
		# on threes Força (Canhão) helps too.
		var assist := 0.15 + (tec_mult - 1.0) * 2.0
		if is_three:
			assist += (forca_mult - 1.0) * 1.0
		arc_direction = arc_direction.slerp(ideal, clampf(assist, 0.0, 0.5))
	var carry := lerpf(0.30, 0.04, supported)
	if _air_carry(index):
		if not steady:
			var rise := jump_speed if index == 0 else float(air_speed[index])
			var lateral := arc_direction.cross(Vector3.UP).normalized()
			var wobble := sin(elapsed * 13.0 + index) * lerpf(0.028, 0.075, clampf(absf(rise) / 6.0, 0.0, 1.0)) * ATTR.spread_scale(tec_mult)
			arc_direction = (arc_direction + lateral * wobble).normalized()
		carry = maxf(carry, 0.20)
	if not steady:
		var disp := MEC.shot_dispersion(tec_mult, distance)
		var angle_err := float(disp.angle)
		var speed_err := float(disp.speed)
		if angle_err > 0.0001:
			var side_axis := arc_direction.cross(Vector3.UP)
			if side_axis.length_squared() < 0.0001:
				side_axis = Vector3.RIGHT
			else:
				side_axis = side_axis.normalized()
			arc_direction = arc_direction.rotated(Vector3.UP, randf_range(-angle_err, angle_err))
			arc_direction = arc_direction.rotated(side_axis, randf_range(-angle_err * 0.65, angle_err * 0.65)).normalized()
		if speed_err > 0.0001:
			launch_speed *= 1.0 + randf_range(-speed_err, speed_err)
	# Under a lower gravity (Lua) the same path flies slower: v ∝ sqrt(g).
	return (arc_direction * launch_speed + momentum * carry) * sqrt(_chaos_gravity())

func _release_pass_or_dunk(index: int, charge: float, aim: Vector3) -> void:
	if _can_dunk(index):
		_shoot(index, DUNK_RELEASE, aim)
	else:
		_manual_pass(index, charge, aim)


func _manual_pass(index: int, charge: float, direction: Vector3) -> void:
	var aim := direction.normalized()
	var flat_aim := Vector3(aim.x, 0.0, aim.z).normalized()
	var mate := _pass_partner(index, flat_aim)
	if mate < 0 or flat_aim.dot(Vector3(
			roster[mate].position.x - roster[index].position.x, 0.0,
			roster[mate].position.z - roster[index].position.z).normalized()) < 0.55:
		if index == local_slot:
			pass_charge = -1.0
		message = "Mire na direção de um companheiro para passar."
		return
	if not _spend_energy(index, PASS_ENERGY):
		if index == 0:
			shot_charge = -1.0
			pass_charge = -1.0
		return
	var from := _held_position() if index == local_slot else ball.position
	pass_target = mate
	pass_thrower = index
	aerial_target = -1
	pass_window = 1.05
	# Quick and flat (mecanicas_1p.gd pass_speed): força speeds it up,
	# low técnica adds slight placement inaccuracy on long passes.
	var speed := MEC.pass_speed(charge, _attr(index, "forca"))
	var pass_deficit := ATTR.skill_deficit(_attr(index, "tecnica"))
	var offset := roster[mate].position + Vector3.UP * 1.2 - from
	if roster[mate].position.y > 0.35 and not _riding_vine(mate) and aim.dot(offset.normalized()) > 0.82:
		var travel := clampf(offset.length() / speed, 0.18, 0.62)
		var rising := jump_speed if mate == 0 else float(air_speed[mate])
		var predicted_y := roster[mate].position.y + rising * travel - 0.5 * _jump_gravity() * travel * travel
		if predicted_y > 0.25:
			var target := roster[mate].position + Vector3(movement_velocity[mate].x, 0, movement_velocity[mate].z) * travel
			target.y = predicted_y + 1.32
			if pass_deficit > 0.0:
				var pass_err := pass_deficit * offset.length() * 0.06
				target += Vector3(randf_range(-pass_err, pass_err), randf_range(-pass_err * 0.5, pass_err * 0.5), randf_range(-pass_err, pass_err))
			aerial_target = mate
			_basket_sound(PASS_AUDIO)
			_begin_flight(from, target, travel, "pass")
			message = "Ponte aérea!"
			return
	var distance := _flat_distance(from, roster[mate].position)
	var ground_travel := clampf(distance / speed, 0.12, 0.90)
	var receiver_motion: Vector3 = movement_velocity[mate]
	var ground_target := roster[mate].position + Vector3(receiver_motion.x, 0, receiver_motion.z) * ground_travel
	var aimed_height := from.y + aim.y * distance / maxf(Vector2(aim.x, aim.z).length(), 0.1)
	ground_target.y = clampf(aimed_height, roster[mate].position.y + 0.88, roster[mate].position.y + 1.75)
	if pass_deficit > 0.0:
		var pass_err := pass_deficit * distance * 0.08
		ground_target += Vector3(randf_range(-pass_err, pass_err), randf_range(-pass_err * 0.35, pass_err * 0.35), randf_range(-pass_err, pass_err))
	_basket_sound(PASS_AUDIO)
	_begin_flight(from, ground_target, ground_travel, "pass")
	message = "Passe"

func _pass(index: int, mate: int, duration: float, force_lob := false) -> void:
	if not _spend_energy(index, PASS_ENERGY):
		if index == 0:
			shot_charge = -1.0
			pass_charge = -1.0
		return
	_basket_sound(PASS_AUDIO)
	var precision := absf(duration - 0.35)
	var receiver := roster[mate]
	var pass_speed := (18.0 if duration > 0.53 else 12.0) * _attr(index, "forca")
	var from := _held_position() if index == local_slot else ball.position
	var airborne := receiver.position.y > 0.30 and not _riding_vine(mate)
	var velocity: Vector3 = movement_velocity[mate]
	var travel := clampf(from.distance_to(receiver.position + Vector3.UP * 1.18) / pass_speed, 0.25, 0.76)
	for _iteration in range(3):
		var intercept := receiver.position + velocity * travel + Vector3.UP * 1.18
		travel = clampf(from.distance_to(intercept) / pass_speed, 0.25, 0.76)
	var target := receiver.position + velocity * travel
	target.x = clampf(target.x, -HALF.x + 0.25, HALF.x - 0.25)
	target.z = clampf(target.z, -HALF.y + 0.25, HALF.y - 0.25)
	target.y += 1.18
	var rising := jump_speed if mate == 0 else float(air_speed[mate])
	var predicted_y := receiver.position.y + rising * travel - 0.5 * _jump_gravity() * travel * travel
	var lob := airborne and predicted_y > 0.25
	if lob:
		target.y = predicted_y + 1.32
	elif force_lob:
		target.y = 1.42
	target.x += clampf(duration - 0.35, -0.30, 0.30) * 0.45 * ATTR.spread_scale(_attr(index, "tecnica"))
	if chaos != null:
		# The Bola pesada falls short on a long pass.
		target = chaos.pass_target(from, target)
	pass_target = mate
	pass_thrower = index
	aerial_target = mate if lob else -1
	pass_window = 1.23 if precision < 0.10 else 1.0
	_begin_flight(from, target, travel, "pass")
	if lob and mate >= 0:
		message = "Passe aéreo!"
		return
	message = "Passe sem alvo" if mate < 0 else ("Passe no tempo" if precision < 0.10 else "Passe")

func _update_court_hands(dt: float) -> void:
	court_release_left = maxf(0.0, court_release_left - dt)
	for i in roster.size():
		var receiving := _receive_weight(i)
		var rebound := _airborne_rebound(i)
		var carry := smoothstep(0.0, RECEIVE_CARRY_TIME, receive_carry_left) if owner_index == i else 0.0
		var shot_animator := MOTION.from_rig(rigs[i]) as MOTION
		if shot_animator != null:
			# Only the dribble may stretch the arms (a little); the shot reaches
			# with the model's own arm, elbow bent at the set point.
			var charging_shot := _charging_shot(i)
			var releasing := _shot_release(i) >= 0.0
			var dribbling := owner_index == i and not ball_gathered and not _riding_vine(i) and not (last_vine.has(i) and _air_carry(i))
			shot_animator.stretch_limit = SHOT_STRETCH if charging_shot or releasing else (DRIBBLE_STRETCH if dribbling else 1.0)
			# A lower fold keeps the elbow bent under the ball should the shot
			# stretch again (SHOT_STRETCH > 1).
			shot_animator.stretch_fold = 0.82 if charging_shot else 0.98
			shot_animator.forearm_roll = false
		for j in range(2):
			var hand := court_hands[i][j] as ATHLETE_HAND
			var side := -1.0 if j == 0 else 1.0
			var target := Vector3(side * 0.29, 0.51, -0.045)
			var bend := Vector3(side * 0.34, -0.84, 0.10)
			var wrist := Vector3.ZERO
			var grip_axis := Vector3.ZERO
			var palm_normal := Vector3(-side, 0, 0)
			var hanging := _riding_vine(i)
			# True when the hand must land on an object (ball, vine, rim): no body remap.
			var contact := false
			# True when the palm wraps the held ball (measured hand frame, curled fingers).
			var wrap_ball := false
			# Finger and thumb curl while wrap_ball (radians, see athlete_motion.hand_wrap).
			var wrap_curl := Vector2(SHOT_FINGER_WRAP, SHOT_THUMB_WRAP)
			var gripping := hanging and (side > 0.0 or owner_index != i)
			var vine_carry := owner_index == i and (hanging or (last_vine.has(i) and _air_carry(i)))
			hand.pose_fingers(0.95 if gripping else (0.42 if owner_index == i else 0.24), 0.16 if gripping else 0.55)
			if gripping:
				target = body_frames[i].to_local(_vine_hand_target(i)) + Vector3(side * 0.045, 0, 0)
				contact = true
				grip_axis = Vector3.UP
				palm_normal = Vector3(-side, 0, 0)
				bend = Vector3(side * 0.82, -0.20, -0.55)
			elif vine_carry and side < 0.0:
				contact = true
				target = body_frames[i].to_local(ball.global_position) + Vector3(0.09, -0.26, -0.06)
				palm_normal = target.direction_to(body_frames[i].to_local(ball.global_position))
			elif vine_carry:
				target = Vector3(0.42, 1.25, -0.36)
			elif boost_support[i] > 0.0:
				target = Vector3(side * 0.23, 0.80, -0.38)
			elif steal_attempts.has(i) and side == _steal_side(i):
				var phase := 1.0 - float(steal_attempts[i]) / SWIPE_TIME
				if _raised_block(i):
					target = _block_hand(side, phase)
					grip_axis = Vector3.UP
				else:
					target = _swipe_hand(i, phase)
				palm_normal = target.direction_to(body_frames[i].to_local(ball.global_position))
				hand.pose_fingers(0.12, 0.80)
				bend = Vector3(side * lerpf(0.48, 0.34, smoothstep(0.18, 0.72, phase)), -0.76, 0.12)
				wrist = Vector3(0.0, -0.10, -0.04) * smoothstep(0.36, 0.68, phase)
			elif receiving > 0.0:
				var lead := lerpf(0.035, 0.012, receiving) if rebound else 0.025
				var center := body_frames[i].to_local(ball.global_position + ball_velocity * lead)
				var surface := _receive_surface(side, rebound)
				palm_normal = -surface
				grip_axis = Vector3.UP.slide(surface).normalized()
				var to_palm := shot_animator.palm_offset(_rig_hand_side(side), grip_axis, palm_normal) if shot_animator != null else Vector3.ZERO
				var reach := center + surface * (BALL_RADIUS + PALM_GAP) - to_palm + grip_axis * 0.04
				target = target.lerp(reach, receiving)
				bend = Vector3(side * 0.48, -0.78, 0.12)
				contact = true
				wrap_ball = true
				wrap_curl = Vector2(0.12, 0.20)
				hand.pose_fingers(0.12, 0.82)
			elif owner_index == i and ball_gathered:
				contact = true
				var held := body_frames[i].to_local(ball.position)
				var controls: Dictionary = remote_controls.get(i, {})
				var dominant := signf(preferred_hand) if i == local_slot else signf(float(controls.get("hand", 1.0)))
				var charging_shot := shot_charge >= 0.0 if i == local_slot else controls.has("charge")
				var charging_pass := pass_charge >= 0.0 if i == local_slot else controls.has("pass_charge")
				if _is_guarding(i):
					var guard_side := _guard_side(i, dominant)
					var surface_normal := GRIP.normal(side, guard_side, Vector3.FORWARD)
					target = held + surface_normal * (BALL_RADIUS + 0.068)
					grip_axis = GRIP.palm_axis(surface_normal)
					palm_normal = -surface_normal
					hand.pose_fingers(0.46, 0.68)
					bend = Vector3(side * 0.42, -0.74, 0.12)
				elif charging_shot:
					var lift := _shot_lift(i)
					# Where the palm meets the ball (outward normal of the ball there)
					# and where the fingers should point, before laying them on the ball.
					var surface: Vector3
					var reach: Vector3
					if side == dominant:
						# Shooting hand: on the lower back of the ball at the chest in
						# the dip (the chest is right behind the ball), then under it at
						# the set point with the wrist cocked back (palm up, fingers
						# toward the shooter) and the elbow under the ball, pointing at
						# the basket.
						surface = Vector3(side * 0.35, -0.55, 0.75).normalized().slerp(Vector3(0.0, -1.0, 0.42).normalized(), lift)
						reach = Vector3.UP.lerp(Vector3(0.0, 0.35, 0.94), lift).normalized()
						bend = Vector3(side * 0.20, -0.85, -0.15).lerp(Vector3(side * 0.08, -0.80, -0.60), lift)
					else:
						# Guide hand flat on the inner side of the ball (toward the head),
						# fingers up, a little ahead of the ball's middle so the hand stays
						# in front of the forehead, not in it.
						surface = Vector3(-dominant * 0.55, -0.70, 0.45).normalized()
						reach = Vector3.UP
						bend = Vector3(side * 0.55, -0.75, 0.05)
					# The palm faces the ball's center and the fingers lie along its
					# surface; the wrist goes where the middle of the palm touches it.
					palm_normal = -surface
					grip_axis = (reach - surface * reach.dot(surface)).normalized()
					var contact_point := held + surface * (BALL_RADIUS + PALM_GAP)
					var mover := MOTION.from_rig(rigs[i]) as MOTION
					var to_palm := mover.palm_offset(_rig_hand_side(side), grip_axis, palm_normal) if mover != null else Vector3.ZERO
					# arm.pose aims the wrist at target - grip_axis * 0.04.
					target = contact_point - to_palm + grip_axis * 0.04
					wrap_ball = true
					hand.pose_fingers(0.30, 0.80)
				elif charging_pass:
					var surface := _chest_pass_surface(side)
					palm_normal = -surface
					grip_axis = Vector3.UP.slide(surface).normalized()
					var mover := MOTION.from_rig(rigs[i]) as MOTION
					var to_palm := mover.palm_offset(_rig_hand_side(side), grip_axis, palm_normal) if mover != null else Vector3.ZERO
					target = held + surface * (BALL_RADIUS + PALM_GAP) - to_palm + grip_axis * 0.04
					bend = Vector3(side * 0.48, -0.72, 0.12)
					wrap_ball = true
					wrap_curl = Vector2(0.29, 0.18)
					hand.pose_fingers(0.29, 0.72)
				else:
					target = held + Vector3(side * 0.27, -0.09, 0.07)
					palm_normal = target.direction_to(held)
					hand.pose_fingers(0.44, 0.65)
			elif owner_index == i and (j == 1) == (_dribble_side() > 0.0):
				contact = true
				var level := _dribble_level(i)
				bend = _dribble_elbow(side, level)
				# The palm, not the fingertips, rides the top of the ball: it faces the
				# ball's center from the top, a little toward the player, the fingers
				# lie forward along the ball and curl with its curve.
				var center := body_frames[i].to_local(ball.position)
				if receive_carry_left > 0.0:
					var drawn_center := body_frames[i].to_local(ball_visual.global_position)
					# The receiver can turn upcourt immediately. Keep its dribbling hand in reach.
					drawn_center.z = minf(drawn_center.z, -0.16)
					center = center.move_toward(drawn_center, 0.24)
				var surface := Vector3(side * 0.10, 1.0, 0.30).normalized().slerp(_chest_pass_surface(side), carry)
				palm_normal = -surface
				grip_axis = Vector3.FORWARD.lerp(Vector3.UP, carry).slide(surface).normalized()
				var dribble_gap := PALM_GAP + 0.008
				var on_ball := center + surface * (BALL_RADIUS + dribble_gap)
				var touch := smoothstep(0.30, 0.42, center.y)
				var above := body_frames[i].to_local(_dribble_palm(i, ball.position, side))
				if dribble_actor == i and not dribble_cycle.is_empty():
					# Real dribble: the hand rides the ball while it has it, follows it a
					# little down after the push, then rises to meet it at the catch.
					var flight: float = dribble_cycle.flight
					var release: float = dribble_cycle.release_height
					var catch: float = dribble_cycle.catch_height
					touch = 1.0 if DRIBBLE_PATH.in_hand(dribble_cycle, dribble_time) \
						else maxf(1.0 - smoothstep(0.0, 0.05, dribble_time), smoothstep(flight - 0.05, flight, dribble_time))
					var u := DRIBBLE_PATH.flight_progress(dribble_cycle, dribble_time)
					var wait := maxf(lerpf(release - 0.07, catch, smoothstep(0.25, 1.0, u)), center.y)
					var anchor := _dribble_anchor(i)
					above = Vector3(anchor.x, wait, anchor.z) + surface * (BALL_RADIUS + dribble_gap)
				var palm_at := above.lerp(on_ball, touch)
				var to_palm_center := palm_at - center
				var min_dribble_r := BALL_RADIUS + dribble_gap
				if to_palm_center.length() < min_dribble_r:
					palm_at = center + (to_palm_center.normalized() if to_palm_center.length_squared() > 0.0001 else surface) * min_dribble_r
				var mover := MOTION.from_rig(rigs[i]) as MOTION
				var to_palm := mover.palm_offset(_rig_hand_side(side), grip_axis, palm_normal) if mover != null else Vector3.ZERO
				# arm.pose aims the wrist at target - grip_axis * 0.04.
				target = palm_at - to_palm + grip_axis * 0.04
				wrap_ball = true
				wrap_curl = Vector2(lerpf(DRIBBLE_FINGER_WRAP * 0.5, DRIBBLE_FINGER_WRAP, touch), 0.12)
				hand.pose_fingers(lerpf(0.24, 0.08, level), 0.74)
			elif owner_index == i:
				target = _dribble_support(i, side)
				bend = Vector3(side * 0.78, -0.51, 0.18)
				grip_axis = _dribble_support_axis(side)
				palm_normal = Vector3(-side * 0.12, -0.97, 0.0)
				hand.pose_fingers(0.21, 0.66)
			elif dunk_actor == i and dunk_left > 0.0:
				if side < 0.0:
					var push := smoothstep(0.55, 1.0, 1.0 - dunk_left / DUNK_REACH_TIME)
					contact = true
					var center := body_frames[i].to_local(ball_visual.global_position)
					var surface := Vector3(-0.43, lerpf(-0.82, 0.70, push), 0.48).normalized()
					palm_normal = -surface
					grip_axis = Vector3.UP.lerp(Vector3(0.28, -0.50, -0.82), push).slide(surface).normalized()
					var offset := shot_animator.palm_offset(_rig_hand_side(side), grip_axis, palm_normal) if shot_animator != null else Vector3.ZERO
					target = center + surface * (BALL_RADIUS + PALM_GAP) - offset + grip_axis * 0.04
					wrap_ball = true
					wrap_curl = Vector2(lerpf(0.44, 0.14, push), 0.22)
					hand.pose_fingers(wrap_curl.x, 0.64)
				else:
					target = Vector3(0.46, 1.20, -0.13)
			elif release_actor == i and court_release_left > 0.0:
				# Arms stay up through the jump and come down only at the very end.
				var extension := smoothstep(0.0, 0.07, court_release_left)
				var shooting := court_release_kind in ["shot", "dunk"]
				if court_release_kind == "dunk":
					target = body_frames[i].to_local(_hoop(_team(i))) + Vector3(side * 0.17, -0.09, 0.0)
					contact = true
				var main_hand := side == signf(visible_hand)
				if court_release_kind == "shot":
					# The shooting hand, not the last dribble side, leads the follow-through.
					var shot_side := signf(preferred_hand) if i == local_slot else signf(float(remote_controls.get(i, {}).get("hand", 1.0)))
					main_hand = side == (shot_side if shot_side != 0.0 else 1.0)
				palm_normal = Vector3.FORWARD.lerp(Vector3.DOWN, extension if shooting and main_hand else 0.0)
				var follow_axis := Vector3.FORWARD + Vector3.UP * (0.65 - extension * 0.90)
				grip_axis = (follow_axis + Vector3.RIGHT * side * 0.24).slide(palm_normal.normalized()).normalized()
				hand.pose_fingers(0.13, 0.70)
				bend = bend.lerp(Vector3(side * 0.36, -0.72, 0.20), extension)
				wrist = Vector3(0, -0.12, -0.08) * extension if main_hand else Vector3.ZERO
				var follow := Vector3(side * (0.34 if shooting and main_hand else 0.28), 1.40 if shooting and main_hand else 1.16, -0.38 if shooting and main_hand else -0.30)
				if court_release_kind != "dunk":
					target = target.lerp(follow, extension)
				else:
					target = Vector3(side * 0.34, 0.63, -0.10).lerp(target, clampf(court_release_left / 0.64, 0.0, 1.0))
				if court_release_kind == "shot":
					# Follow-through: both arms reach up and forward, the shooting
					# wrist snaps down ("goose neck"), the guide hand stays up with
					# its fingers to the sky; then the arms come back down.
					contact = true
					# Arms straight, up and forward toward the basket, beside the
					# head: the shooting arm about 60° above the horizontal, the guide
					# arm a little wider and lower. The targets ride on the visual hop
					# (rig height), or the hands would stay at the chin mid-jump.
					var up := Vector3(side * 0.24, 1.17, -0.24) if main_hand else Vector3(side * 0.27, 1.16, -0.20)
					up.y += rigs[i].position.y
					target = Vector3(side * 0.29, 0.51, -0.045).lerp(up, extension)
					if main_hand:
						palm_normal = Vector3(0.0, -0.8, -0.6).normalized()
						grip_axis = Vector3(0.0, -0.55, -0.83).normalized()
					else:
						palm_normal = Vector3(-side, 0.0, 0.0)
						grip_axis = Vector3.UP
					bend = Vector3(side * 0.30, -0.60, -0.30)
					wrist = Vector3.ZERO
				elif court_release_kind == "pass":
					var phase := 1.0 - court_release_left / SHOT_RELEASE_TIME
					var push := smoothstep(0.0, 0.22, phase)
					var recover := smoothstep(0.34, 1.0, phase)
					contact = true
					var chest := Vector3(side * 0.20, BALL_PASS_Y, -0.36)
					target = chest.lerp(Vector3(side * 0.25, BALL_PASS_Y + 0.07, -0.59), push).lerp(
						Vector3(side * 0.29, 0.51, -0.045), recover)
					palm_normal = (-_chest_pass_surface(side)).slerp(Vector3.FORWARD, push)
					grip_axis = Vector3.UP.lerp(Vector3.FORWARD, push * 0.72).slide(palm_normal).normalized()
					bend = Vector3(side * 0.48, -0.72, 0.12)
					wrist = Vector3.ZERO
			elif opening_tip and roster[i].position.y > 0.12:
				contact = true
				var shoulder := Vector3(side * 0.29, 1.36, 0.0)
				var grip := body_frames[i].to_local(ball.position) + Vector3(side * 0.16, -0.08, 0.0)
				target = shoulder.move_toward(grip, 0.63)
				palm_normal = target.direction_to(body_frames[i].to_local(ball.global_position))
				hand.pose_fingers(0.13, 0.85)
			elif roster[i].position.y > 0.35:
				target.y = 1.48
				target.z = -0.35
			elif _defending(i):
				# Defensive stance: both arms open wide to the sides at about the
				# shoulders, a little ahead, hands open toward the ball: a wide
				# wall over the passing lanes.
				target = Vector3(side * DEFENSE_ARMS.x, DEFENSE_ARMS.y, DEFENSE_ARMS.z)
				bend = Vector3(side * 0.2, -0.5, 0.6)
				palm_normal = Vector3(0, 0, 1)
				hand.pose_fingers(0.08, 0.9)
			var hand_response := 38.0 if steal_attempts.has(i) else 15.0
			var look := arm_looks[i]
			var shoulder := ATHLETE_ARM.shoulder(body_frames[i], rigs[i], side, look.height, look.weight)
			var animator := MOTION.from_rig(rigs[i]) as MOTION
			var arm: ATHLETE_ARM = court_arms[i][j]
			if animator != null and (animator.stride.x >= 0.0 or animator.experimental_skeleton != null) and target.is_equal_approx(Vector3(side * 0.29, 0.51, -0.045)):
				if animator.experimental_skeleton != null and animator.stride.x >= 0.0:
					# Let AthleteMotion._pump_arm drive the full, fluid opposite-leg arm swing
					# (with clavicle rhythm, walk/run elbow blend, and smooth easing).
					var rig_side := arm._rig_side(hand.get_parent_node_3d(), shoulder)
					arm._follow_real_palm(hand, rig_side)
					for piece in [hand, arm.upper, arm.forearm, arm.sleeve, arm.elbow_joint, arm.wrist_joint, arm.shoulder_cover]:
						if piece != null:
							piece.hide()
					continue
				var ready := 1.0 if animator.stride.x < 0.0 and roster[i].position.y < 0.04 else 0.0
				arm.walk(hand, shoulder, side, animator.stride, Vector3.FORWARD, look.height, palm_normal, ready, 1.0)
				continue
			var shot_follow := _shot_release(i)
			# Keep the tracked ball grip as the starting point of the follow-through.
			var passing := release_actor == i and court_release_kind == "pass" and court_release_left > 0.0
			var tracking := 28.0 if shot_follow >= 0.0 or passing or receiving > 0.0 or carry > 0.0 else (hand_response if grip_axis == Vector3.ZERO else 1000.0)
			var goal := arm.track(target, dt, tracking)
			var arm_scale := 1.10 + float(look.height) * 0.13
			if _raised_block(i) and side == _steal_side(i):
				arm_scale = 1.48 + float(look.height) * 0.13
			elif gripping or (dunk_actor == i and dunk_left > 0.0):
				arm_scale = 1.38 + float(look.height) * 0.13
			elif owner_index == i and ball_gathered:
				arm_scale = 1.26 + float(look.height) * 0.13
			elif shot_follow >= 0.0:
				arm_scale += 0.16 * (1.0 - smoothstep(0.0, 0.45, shot_follow))
			if animator != null:
				# Only the guide hand turns its forearm (palm onto the side of the
				# ball); twisting the shooting forearm too wrings the skinned arm.
				var shot_hand := signf(preferred_hand) if i == local_slot else signf(float(remote_controls.get(i, {}).get("hand", 1.0)))
				animator.forearm_roll = (_charging_shot(i) or _shot_release(i) >= 0.0) and side != shot_hand
				animator.wrist_limit = 40.0 if animator.forearm_roll else 32.0
				animator.measured_palm = wrap_ball
				if wrap_ball:
					# With the measured palm both forearms turn the palm onto the ball.
					animator.forearm_roll = true
					# The palm needs a freer wrist to lie on the ball.
					animator.wrist_limit = SHOT_WRIST_LIMIT
					animator.hand_wrap[_rig_hand_side(side)] = wrap_curl
			arm.pose(hand, shoulder, goal, bend, arm_scale, dt, wrist, Vector3.FORWARD,
				ATHLETE_ARM.sport_glide(shoulder, goal, side, Vector3.FORWARD), grip_axis, palm_normal, 0.50, contact)


func _dribble_elbow(side: float, bounce: float) -> Vector3:
	var rebound := smoothstep(0.18, 0.86, bounce)
	var swing := sin(fposmod(elapsed / 0.47 + 0.5, 1.0) * TAU)
	# Keep a modest outward/backward lean even when the ball sits low and still
	# (e.g. holding it before a dribble), so the elbow still bends instead of
	# looking straight. The lateral/forward floor is kept close to the original
	# tuning so the forearm does not swing in front of and clip through the ball.
	return Vector3(side * lerpf(0.46, 0.96, rebound), lerpf(-0.85, -0.44, rebound),
		lerpf(-0.28, 0.42, rebound) + swing * 0.18)

func _dribble_support(index: int, side: float) -> Vector3:
	var stride := sin(gait_phase[index] * TAU) * side
	var pace := clampf(movement_velocity[index].length() / RUN_SPEED, 0.0, 1.0)
	# The off arm guards the ball bent at the elbow, the forearm across in front
	# of the body at chest height (an arm bar), not reaching straight out.
	return Vector3(side * 0.22, 0.74 + _dribble_level(index) * 0.03 + stride * pace * 0.03,
		-0.20 + stride * pace * 0.05)


func _dribble_support_axis(side: float) -> Vector3:
	return Vector3(-side * 0.30, -0.36, -0.88).normalized()


func _dribble_palm_normal(side: float, bounce: float) -> Vector3:
	return Vector3(-side * 0.20, -1.0, lerpf(-0.16, 0.05, bounce)).normalized()

func _dribble_palm(actor: int, at: Vector3, side: float) -> Vector3:
	var body := body_frames[actor]
	var contact := body.to_local(at)
	var bounce := smoothstep(0.45, 0.88, contact.y)
	# The hand presses the top of the ball, then recovers above the bounce.
	var palm := Vector3(lerpf(side * 0.28, contact.x + side * 0.015, bounce),
		maxf(0.65, contact.y + BALL_RADIUS + 0.032), lerpf(contact.z + 0.10, contact.z + 0.015, bounce))
	return body.to_global(palm)

func _steal_side(index: int) -> float:
	var ball_local := roster[index].to_local(ball.position)
	if absf(ball_local.x) > 0.08:
		return signf(ball_local.x)
	if index == local_slot:
		return signf(preferred_hand) if preferred_hand != 0.0 else 1.0
	var controls: Dictionary = remote_controls.get(index, {})
	return signf(float(controls.get("hand", 1.0)))

func _swipe_hand(index: int, phase: float) -> Vector3:
	var side := _steal_side(index)
	var actor := roster[index]
	var ball_local := actor.to_local(ball.position)
	# A low dribble is reached by lowering the body and sweeping down, rather
	# than measuring every attempt from the old, tall avatar's shoulder.
	var shoulder := Vector3(side * 0.20, clampf(ball_local.y + 0.18, 0.55, 1.13), 0.0)
	var rest := Vector3(side * 0.29, 0.51, -0.045)
	var windup := Vector3(side * 0.43, 1.05, 0.02)
	var contact := ball_local + Vector3(side * 0.11, 0.075, 0.10)
	var reach := contact - shoulder
	contact = shoulder + reach.limit_length(0.72)
	var recoil := Vector3(side * 0.33, 0.83, -0.10)
	return _tap_trajectory(phase, rest, windup, contact, recoil)

func _swipe_camera_hand(phase: float, _ball_local: Vector3, side: float) -> Vector3:
	var rest := Vector3(side * 0.36, -0.60, -0.62)
	var windup := Vector3(side * 0.49, -0.43, -0.51)
	# The poke jabs where the player aims (the middle of the view), not at
	# the ball: it only touches the ball when the aim is on it.
	var contact := Vector3(side * 0.05, -0.10, -0.95)
	var recoil := Vector3(side * 0.39, -0.54, -0.64)
	return _tap_trajectory(phase, rest, windup, contact, recoil)

func _tap_trajectory(phase: float, rest: Vector3, windup: Vector3, contact: Vector3, recoil: Vector3) -> Vector3:
	var t := clampf(phase, 0.0, 1.0)
	if t < 0.25:
		return rest.lerp(windup, smoothstep(0.0, 0.25, t))
	if t < 0.55:
		return windup.lerp(contact, smoothstep(0.25, 0.55, t))
	return contact.lerp(recoil, smoothstep(0.55, 1.0, t))

func _can_reach_dribble(index: int) -> bool:
	if _ball_in_basket():
		return false
	if owner_index < 0 or possession_guard > 0.0 or _team(index) == _team(owner_index) or not _faces(index, ball.position):
		return false
	if chaos != null and chaos.protects(owner_index):
		return false
	if _flat_distance(roster[index].position, ball.position) > 1.18:
		return false
	var peak := roster[index].to_global(_swipe_hand(index, 0.55))
	return peak.distance_squared_to(ball.position) <= pow(BALL_RADIUS + 0.10, 2.0)


func _request_steal(index: int) -> void:
	if basket_display_left > 0.0 or flight_kind == "scored" or cooldown[index] > 0.0 or knock_time[index] > 0.0 or owner_index == index:
		return
	if not _spend_energy(index, STEAL_ENERGY):
		return
	steal_attempts[index] = SWIPE_TIME
	cooldown[index] = STEAL_RECOVERY

func _tick_steal_attempts(dt: float) -> void:
	for index: int in steal_attempts.keys():
		var before: float = steal_attempts[index]
		var remaining := maxf(0.0, before - dt)
		if remaining <= 0.0 or knock_time[index] > 0.0:
			steal_attempts.erase(index)
			continue
		steal_attempts[index] = remaining
		var phase_before := 1.0 - before / SWIPE_TIME
		var phase_after := 1.0 - remaining / SWIPE_TIME
		if phase_after < 0.25 or phase_before > 0.65:
			continue
		if not _can_reach_dribble(index):
			continue
		# A person's poke goes where they aim: it only touches the ball when
		# the aim is on it (mecanicas_1p.gd poke_aimed); bots keep their reach.
		if _human_slot(index) and not _raised_block(index):
			var look := _aim_of(index)
			if not MEC.poke_aimed(look[0], look[1], ball.position):
				continue
		var athlete := roster[index]
		var airborne := _raised_block(index)
		var side := _steal_side(index)
		var start := athlete.to_global(_block_hand(side, phase_before) if airborne else _swipe_hand(index, phase_before))
		var end := athlete.to_global(_block_hand(side, phase_after) if airborne else _swipe_hand(index, phase_after))
		var touch := Geometry3D.get_closest_point_to_segment(ball.position, start, end)
		# Técnica (Defensor nato) of the thief against Força of the ball handler.
		var steal_reach := BALL_RADIUS + 0.10 + (_attr(index, "tecnica", "recepcao") - 1.0) * 0.5 - (_attr(owner_index, "forca") - 1.0) * 0.3
		if touch.distance_squared_to(ball.position) > pow(maxf(BALL_RADIUS, steal_reach), 2.0):
			continue
		if not airborne:
			# A successful grounded steal controls the exposed ball. Leaving it
			# loose lets the bot's automatic pickup immediately undo the contact.
			# It is seen flying off the handler into the thief's hands, with a
			# flash where the hand struck it.
			_poke_flash(ball.global_position)
			_take(index)
			_begin_receive_carry()
			ball_gathered = false
			dribble_actor = -1
			_basket_sound(STEAL_AUDIO)
			message = "Bola roubada!"
			if chaos != null:
				chaos.on_steal(index)
			return
		var push := (end - start) / maxf(dt, 0.001)
		owner_index = -1
		flight_kind = "swatted"
		flight_time = 0.0
		aerial_target = -1
		pass_target = -1
		shot_charge = -1.0
		pass_charge = -1.0
		dribble_contact = -1
		ball_velocity = Vector3(push.x, 0.0, push.z).limit_length(3.4) + Vector3.DOWN * 2.4
		_basket_sound(STEAL_AUDIO)
		message = "Bola desviada! Dispute a posse."

## Where a person looks from and along: [eye, aim]. The local player's
## camera, a guest's sent yaw and pitch from the eyes.
func _aim_of(index: int) -> Array:
	if index == local_slot and camera != null and not developer_third_person:
		return [camera.global_position, -camera.global_basis.z]
	var controls: Dictionary = remote_controls.get(index, {})
	var yaw := float(controls.get("yaw", roster[index].rotation.y))
	var pitch := clampf(float(controls.get("pitch", 0.0)), -LOOK_LIMIT, LOOK_LIMIT)
	if index == local_slot:
		yaw = view_yaw
		pitch = view_pitch
	var eye := roster[index].position + Vector3.UP * _eye_height(index)
	return [eye, Vector3(0, sin(pitch), -cos(pitch)).rotated(Vector3.UP, yaw)]

## A short burst of sparks where a poke struck the ball.
func _poke_flash(at: Vector3) -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.amount = 18
	burst.lifetime = 0.32
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.0
	burst.gravity = Vector3.ZERO
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.2
	var spark := SphereMesh.new()
	spark.radius = 0.035
	spark.height = 0.07
	spark.radial_segments = 6
	spark.rings = 3
	burst.mesh = spark
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = VISUAL.YELLOW
	burst.material_override = glow
	add_child(burst)
	burst.global_position = at
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

func _faces(index: int, point: Vector3) -> bool:
	var offset := point - roster[index].position
	offset.y = 0.0
	return offset.length_squared() > 0.001 and (-roster[index].basis.z).dot(offset.normalized()) > 0.55

func _begin_flight(from: Vector3, target: Vector3, duration: float, kind: String) -> void:
	_launch_ball(from, (target - from) / duration + Vector3.UP * (_gravity() * duration * 0.5), kind)

func _launch_ball(from: Vector3, velocity: Vector3, kind: String) -> void:
	if chaos != null and kind in ["shot", "dunk_reach"]:
		chaos.on_shot()
	ball_from_pass = kind == "pass"
	backstop_hit = false
	upward_rim_crossings = 0
	if owner_index >= 0:
		release_actor = owner_index
		release_serial += 1
		court_release_left = SHOT_RELEASE_TIME
		court_release_kind = kind
	if owner_index == local_slot:
		_start_view_release(kind)
	ball.position = from
	ball_velocity = velocity
	hoop_sound_cooldown = 0.0
	flight_kind = kind
	flight_time = 0.0
	owner_index = -1
	shot_charge = -1.0
	pass_charge = -1.0

func _ball_in_basket() -> bool:
	if flight_kind == "scored" or basket_display_left > 0.0:
		return true
	if ball_velocity.y > 0.0 or ball.position.y > HOOP_Y or ball.position.y < HOOP_Y - NET_DEPTH - BALL_RADIUS:
		return false
	for team in range(2):
		if _flat_distance(ball.position, _hoop(team)) <= _rim_radius() - BALL_RADIUS + 0.008:
			return true
	return false

func _try_score_crossing(previous: Vector3) -> bool:
	if not opening_tip and not ball_from_pass and not backstop_hit and flight_kind not in ["scored", "swatted"] and previous.y >= HOOP_Y and ball.position.y < HOOP_Y and ball_velocity.y < 0.0:
		var fraction := (previous.y - HOOP_Y) / (previous.y - ball.position.y)
		var crossing := previous.lerp(ball.position, fraction)
		for team in range(2):
			if (upward_rim_crossings & (1 << team)) != 0:
				continue
			if _flat_distance(crossing, _hoop(team)) <= _rim_radius() - BALL_RADIUS + 0.008:
				if team != shot_team or flight_kind != "shot":
					shot_value = 2
				shot_team = team
				_award_basket()
				return true
	return false

func _step_ball(dt: float, wait_for_bounce := false) -> void:
	if chaos != null and chaos.drives_ball(dt):
		return
	if dunk_left > 0.0:
		var previous := ball.position
		dunk_left = maxf(0.0, dunk_left - dt)
		var phase := 1.0 - dunk_left / DUNK_REACH_TIME
		var rim := _hoop(shot_team)
		var grip := rim + Vector3.UP * 0.32
		var front := Vector3(0, 0, -signf(rim.z))
		var raised := rim + front * 0.28 + Vector3.UP * 0.60
		if phase < 0.68:
			ball.position = dunk_from.bezier_interpolate(
				dunk_from + Vector3.UP * 0.25, raised + front * 0.35,
				raised, smoothstep(0.0, 0.68, phase))
		else:
			ball.position = raised.lerp(grip, pow(smoothstep(0.68, 1.0, phase), 1.35))
		ball_velocity = (ball.position - previous) / maxf(dt, 0.001)
		if _block_shot(previous):
			return
		if dunk_left <= 0.0:
			flight_kind = "shot"
			flight_time = 0.0
			ball_velocity = Vector3.DOWN * 4.6
			court_release_left = 0.64
		return
	if opening_tip and tip_hold > 0.0:
		tip_hold = maxf(0.0, tip_hold - dt)
		if tip_hold == 0.0:
			ball_velocity = Vector3.UP * sqrt(2.0 * _gravity() * TIP_RISE)
			flight_time = 0.0
		return
	if owner_index >= 0:
		var actor := roster[owner_index]
		var controls: Dictionary = remote_controls.get(owner_index, {})
		var guard := protecting if owner_index == local_slot else bool(controls.get("guard", false))
		var charging := shot_charge >= 0.0 or pass_charge >= 0.0 if owner_index == local_slot else controls.has("charge") or controls.has("pass_charge")
		ball_gathered = _air_carry(owner_index) or guard or charging
		var hand := preferred_hand if owner_index == local_slot else float(controls.get("hand", 1.0))
		if not _human_slot(owner_index):
			var tactics := bot_tactics.get(owner_index) as BOT_TACTICS
			hand = tactics.dribble_hand() if tactics != null else 1.0
		var safe_hand := hand if _air_carry(owner_index) or ball_gathered else _safe_dribble_side(owner_index, hand)
		var avoiding_player := signf(safe_hand) != signf(hand)
		var hand_speed := 28.0 if avoiding_player else (24.0 if crossover_left[owner_index] > 0.0 else 12.0)
		visible_hand = lerpf(visible_hand, safe_hand * DRIBBLE_WIDTH, 1.0 - exp(-hand_speed * dt))
		var contact := floori(elapsed / 0.47 + 0.5)
		var path_dribble := not ball_gathered and _third_person_dribble(owner_index) and not _air_carry(owner_index)
		if not path_dribble:
			dribble_actor = -1
		if ball_gathered or path_dribble:
			dribble_contact = -1
		elif contact != dribble_contact:
			if dribble_contact >= 0:
				_basket_sound(BOUNCE_AUDIO, -4.0 if owner_index == 0 else -8.0)
			dribble_contact = contact
		var offset := _dribble_offset(owner_index)
		if ball_gathered:
			offset = Vector3(hand * 0.24, BALL_HOLD.y, BALL_HOLD.z)
			if guard:
				var guard_side := _guard_side(owner_index, hand)
				offset = GRIP.center(guard_side, Vector3.FORWARD)
			elif owner_index != local_slot and controls.has("charge"):
				offset = _shot_ball(hand, smoothstep(0.0, 0.36, float(controls.charge)))
			elif owner_index != local_slot and controls.has("pass_charge"):
				offset = Vector3(0.04, BALL_PASS_Y, -0.38)
			if _riding_vine(owner_index) or (last_vine.has(owner_index) and _air_carry(owner_index) and not charging):
				offset = VINE_CARRY
		if path_dribble:
			ball.position = _step_dribble(owner_index, dt)
			return
		ball.position = _held_position() if owner_index == local_slot else actor.to_global(offset)
		return
	flight_time += dt
	var displayed_before_step := ball_visual.global_position
	var steps := maxi(1, ceili(ball_velocity.length() * dt / 0.045))
	var step := dt / steps
	for _slice in steps:
		var previous := ball.position
		ball.position += ball_velocity * step - Vector3.UP * (0.5 * _gravity() * step * step)
		ball_velocity.y -= _gravity() * step
		if previous.y < HOOP_Y and ball.position.y >= HOOP_Y:
			var fraction := (HOOP_Y - previous.y) / (ball.position.y - previous.y)
			var crossing := previous.lerp(ball.position, fraction)
			for team in range(2):
				if _flat_distance(crossing, _hoop(team)) <= _rim_radius():
					upward_rim_crossings |= 1 << team
		hoop_sound_cooldown = maxf(0.0, hoop_sound_cooldown - step)
		_collide_hoops(previous)
		_bounce_perimeter()
		# Resolve the rim first; a valid entry then wins over player collisions.
		if _try_score_crossing(previous):
			return
		if flight_kind == "shot" and _block_shot(previous):
			continue
		if flight_kind == "pass" and _hard_pass_head_hit(previous):
			continue
		if ball.position.y <= BALL_RADIUS and not opening_tip:
			ball.position.y = BALL_RADIUS
			var impact := maxf(0.0, -ball_velocity.y)
			ball_velocity = BALL_DYNAMICS.floor_velocity(ball_velocity)
			if chaos != null:
				ball_velocity.y = chaos.floor_bounce(impact, ball_velocity.y)
			if is_zero_approx(ball_velocity.y):
				ball_velocity = BALL_DYNAMICS.rolling_velocity(ball_velocity, step)
			flight_kind = "loose"
			upward_rim_crossings = 0
		if wait_for_bounce and ball.position.y <= BALL_GROUND_CONTACT:
			break
	if opening_tip and ball.position.y <= 0.23:
		ball.position = TIP_ORIGIN
		ball_velocity = Vector3.ZERO
		tip_hold = 0.8
		flight_time = 0.0
		return
	if wait_for_bounce:
		return
	if _ball_in_basket():
		return
	if flight_kind == "swatted" or flight_time < 0.15 or (flight_kind == "shot" and ball.position.y >= HOOP_Y - 0.25):
		return
	var closest := -1
	var reach := INF
	for i in roster.size():
		var aerial_receive := flight_kind == "pass" and i == aerial_target and roster[i].position.y > 0.35
		var loose_auto := flight_kind == "loose" and ball.position.y <= 1.35
		if (i == pass_thrower and (flight_kind == "pass" or (ball_from_pass and flight_time < 0.45))) or knock_time[i] > 0.0 \
				or (_human_slot(i) and not catch_attempts.has(i) and not aerial_receive and not loose_auto):
			continue
		if opening_tip and (roster[i].position.y <= 0.12 or ball_velocity.y >= 0.0):
			continue
		if flight_kind == "pass" and not aerial_receive and _pass_threatens_head(i):
			continue
		# A ball near the floor is met low (the athlete bends to scoop it).
		var receive_height := 1.60 if opening_tip else (1.32 if i == aerial_target else BOT_ROLES.receive_height(BOT_ROLES.tuning(), ball.position.y))
		# Opening possession requires an airborne catch.
		var distance := ball.position.distance_to(roster[i].position + Vector3.UP * receive_height)
		var threshold := pass_window if flight_kind == "pass" and i == pass_target else (1.05 if _human_slot(i) and catch_attempts.has(i) else 0.74)
		if distance < minf(reach, threshold):
			closest = i
			reach = distance
	if closest >= 0:
		var caught_air := flight_kind == "pass" and closest == aerial_target and roster[closest].position.y > 0.35
		var caught_rebound := _rebound_in_flight() and roster[closest].position.y > 0.12
		_take(closest)
		if caught_rebound and receive_carry_left > 0.0:
			receive_carry_from = displayed_before_step
		if caught_air:
			aerial_finish = closest
			message = KEYS.fill("basquete", "Recepção aérea! {passar} para enterrar.")
			var wants_finish := not _human_slot(closest)
			if closest == 0:
				wants_finish = not pause_menu.is_open() and (KEYS.held("basquete", "passar") or KEYS.held("basquete", "arremessar"))
			elif _human_slot(closest):
				var receiver_input: Dictionary = session.inputs.get(closest, {})
				wants_finish = bool(receiver_input.get("pass", false)) or bool(receiver_input.get("shoot", false))
			if wants_finish and _can_dunk(closest):
				_shoot(closest, DUNK_RELEASE, _hoop(_team(closest)))

func _human_slot(index: int) -> bool:
	return index == 0 or (session != null and session.seats.values().has(index))

func _paint_line(from: Vector2, to: Vector2, ink: Color) -> void:
	var delta := to - from
	var center := (from + to) * 0.5
	var stripe := _box(Vector3(center.x, 0.014, center.y), Vector3(delta.length() + 0.025, 0.004, 0.065), ink)
	stripe.rotation.y = -delta.angle()

func _paint_arc(center: Vector2, radius: float, start: float, end: float, ink: Color) -> void:
	var count := ceili(absf(end - start) * 12.0)
	var previous := center + Vector2.from_angle(start) * radius
	for i in range(1, count + 1):
		var point := center + Vector2.from_angle(lerpf(start, end, float(i) / count)) * radius
		_paint_line(previous, point, ink)
		previous = point

func _paint_court() -> void:
	var ink := ART.CREAM
	var lane := Color("#344d7c")
	var apron := Color("#a54f54")
	if arena_kind == "jungle":
		lane = Color("#28796b")
		apron = Color("#405464")
	elif arena_kind == "space":
		ink = Color("#eee7ff")
		lane = Color("#314d75")
		apron = Color("#423862")
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 7.28, 0.003, 0), Vector3(0.56, 0.006, 25.12), apron)
		_box(Vector3(0, 0.003, side * 12.28), Vector3(14.0, 0.006, 0.56), apron)
		_box(Vector3(0, 0.008, side * 9.75), Vector3(3.6, 0.006, 4.5), lane)
		_paint_line(Vector2(side * HALF.x, -HALF.y), Vector2(side * HALF.x, HALF.y), ink)
		_paint_line(Vector2(-HALF.x, side * HALF.y), Vector2(HALF.x, side * HALF.y), ink)
		for edge in [-1.0, 1.0]:
			_paint_line(Vector2(edge * 1.8, side * HALF.y), Vector2(edge * 1.8, side * 7.5), ink)
			for tick in [8.25, 9.20, 10.15]:
				_paint_line(Vector2(edge * 1.8, side * tick), Vector2(edge * 2.02, side * tick), ink)
		_paint_line(Vector2(-1.8, side * 7.5), Vector2(1.8, side * 7.5), ink)
		var angle := asin(CORNER_LINE_X / THREE_POINT_RADIUS)
		var rim_z: float = _hoop(0).z * -side
		var center_angle: float = -side * PI * 0.5
		var join_z: float = rim_z - side * THREE_POINT_RADIUS * cos(angle)
		_paint_arc(Vector2(0, rim_z), THREE_POINT_RADIUS, center_angle - angle, center_angle + angle, ink)
		for edge in [-1.0, 1.0]:
			_paint_line(Vector2(edge * CORNER_LINE_X, side * HALF.y), Vector2(edge * CORNER_LINE_X, join_z), ink)
		_paint_arc(Vector2(0, side * 7.5), 1.8, center_angle - PI * 0.5, center_angle + PI * 0.5, ink)
		_paint_arc(Vector2(0, rim_z), 1.15, center_angle - PI * 0.5, center_angle + PI * 0.5, ink)
	_paint_line(Vector2(-HALF.x, 0), Vector2(HALF.x, 0), ink)
	_paint_arc(Vector2.ZERO, 1.8, 0.0, TAU, ink)

func _is_three_point(at: Vector3, rim: Vector3) -> bool:
	var inward := (rim.z - at.z) * signf(rim.z)
	var corner_depth := sqrt(THREE_POINT_RADIUS * THREE_POINT_RADIUS - CORNER_LINE_X * CORNER_LINE_X)
	if inward <= corner_depth:
		return absf(at.x) >= CORNER_LINE_X
	return _flat_distance(at, rim) >= THREE_POINT_RADIUS

func _build_hoop(rim: Vector3, side: float) -> void:
	for i in HOOP_SUPPORT.size():
		var piece: Array = HOOP_SUPPORT[i]
		var center: Vector3 = piece[0]
		center.z *= side
		_box(center, piece[1], Color("#416487") if i == 3 else Color("#25364a"))
	var board := Vector3(0, 3.44, side * BOARD_Z)
	var glass := _box(board, BOARD_SIZE, Color("#8dbbd6"))
	var glazing := glass.material_override as StandardMaterial3D
	glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.albedo_color = Color("#8dbbd6", 0.42)
	glazing.roughness = 0.26
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var frame := Color("#33485f")
	var face := side * (BOARD_Z - BOARD_SIZE.z * 0.5 - 0.005)
	for edge in [-1.0, 1.0]:
		_box(Vector3(0, board.y + edge * 0.535, face), Vector3(1.98, 0.05, 0.018), frame)
		_box(Vector3(edge * 0.965, board.y, face), Vector3(0.05, 1.12, 0.018), frame)
		_box(Vector3(0, 3.29 + edge * 0.19, face), Vector3(0.66, 0.028, 0.018), Color("#f4f8fc"))
		_box(Vector3(edge * 0.32, 3.29, face), Vector3(0.028, 0.38, 0.018), Color("#f4f8fc"))
	var rim_mesh := TorusMesh.new()
	rim_mesh.outer_radius = RIM_RADIUS + RIM_TUBE * 2.0
	rim_mesh.inner_radius = RIM_RADIUS
	rim_mesh.rings = 48
	rim_mesh.ring_segments = 12
	var metal := _mesh(rim_mesh, rim, Color("#f06427"))
	rim_meshes.append(metal)
	var coating := metal.material_override as StandardMaterial3D
	coating.roughness = 0.34
	coating.metallic = 0.22
	var rim_joint := rim + Vector3(0, -0.045, side * (RIM_RADIUS + RIM_TUBE))
	var board_joint := Vector3(0, rim.y + 0.015, side * (BOARD_Z - BOARD_SIZE.z * 0.5))
	_branch(rim_joint, board_joint, 0.066, Color("#ca4b22"))
	_build_hoop_net(rim)

func _build_hoop_net(rim: Vector3) -> void:
	const LOOPS := 12
	const ROWS := 5
	const CORD_RADIUS := 0.006
	var opening := RIM_RADIUS + RIM_TUBE
	var heights := [-0.016, -0.09, -0.17, -0.26, -0.35, -NET_DEPTH]
	var radii := [opening, opening * 0.95, opening * 0.85, opening * 0.73, 0.275, 0.255]
	var points := PackedVector3Array()
	var angle_step := TAU / LOOPS
	for row in range(ROWS + 1):
		for loop in range(LOOPS):
			var angle := (float(loop) + float(row % 2) * 0.5) * angle_step
			points.append(Vector3(cos(angle) * radii[row], heights[row], sin(angle) * radii[row]))

	var cord := CylinderMesh.new()
	cord.top_radius = CORD_RADIUS
	cord.bottom_radius = CORD_RADIUS
	cord.height = 1.0
	cord.radial_segments = 8
	var weave := MultiMesh.new()
	weave.transform_format = MultiMesh.TRANSFORM_3D
	weave.mesh = cord
	weave.instance_count = LOOPS * (ROWS * 2 + 1)
	var strand := 0
	for row in range(ROWS + 1):
		for loop in range(LOOPS):
			var start := points[row * LOOPS + loop]
			var ends := PackedVector3Array()
			if row == ROWS:
				ends.append(points[row * LOOPS + (loop + 1) % LOOPS])
			else:
				# Stagger neighboring rows so the cords meet at the corners of each diamond.
				var neighbor := posmod(loop + (1 if row % 2 == 1 else -1), LOOPS)
				ends.append(points[(row + 1) * LOOPS + loop])
				ends.append(points[(row + 1) * LOOPS + neighbor])
			for end in ends:
				var rotation := Basis(Quaternion(Vector3.UP, start.direction_to(end)))
				var length := start.distance_to(end) + CORD_RADIUS
				var basis := rotation.scaled_local(Vector3(1.0, length, 1.0))
				weave.set_instance_transform(strand, Transform3D(basis, (start + end) * 0.5))
				strand += 1
	var net := MultiMeshInstance3D.new()
	net.multimesh = weave
	net.position = rim
	var fiber := ShaderMaterial.new()
	fiber.shader = NET_SHADER
	fiber.set_shader_parameter("net_depth", NET_DEPTH)
	net.material_override = fiber
	net.extra_cull_margin = 0.3
	add_child(net)
	fiber.set_shader_parameter("rim_center", net.global_position)
	hoop_nets.append(net)

func _bounce_perimeter() -> void:
	var limit := Vector2(HALF.x - 0.10, HALF.y - 0.10)
	var hit := false
	for axis in [0, 2]:
		var edge := limit.x if axis == 0 else limit.y
		if absf(ball.position[axis]) <= edge:
			continue
		var side := signf(ball.position[axis])
		ball.position[axis] = side * edge
		if ball_velocity[axis] * side > 0.0:
			ball_velocity[axis] *= -0.52
			if axis == 2:
				backstop_hit = true
				ball_velocity.z *= 0.48
				ball_velocity.y = minf(ball_velocity.y, -1.5)
				if flight_kind == "shot":
					flight_kind = "loose"
			hit = true
	if hit:
		ball_velocity.y *= 0.88
		_basket_sound(BOUNCE_AUDIO, -6.0, 1.25)
		message = "Bola na grade"

func _collide_hoops(previous: Vector3) -> void:
	for team in range(2):
		var rim := _hoop(team)
		if absf(ball.position.z - rim.z) > 2.05:
			continue
		var radial := Vector3(ball.position.x - rim.x, 0, ball.position.z - rim.z)
		if radial.length_squared() > 0.0001:
			var metal := rim + radial.normalized() * (_rim_radius() + RIM_TUBE)
			_bounce_off(metal, BALL_RADIUS + RIM_TUBE, MEC.hoop_bounce("aro") * (chaos.rim_bounce_scale() if chaos != null else 1.0), 0.73, "No aro!", previous)
		var side := signf(rim.z)
		_collide_hoop_box(Vector3(0, 3.44, side * BOARD_Z), BOARD_SIZE * 0.5,
			MEC.hoop_bounce("tabela"), 0.82, "Na tabela!", previous)
		# A slow ball on top of the backboard rolls off toward the court.
		_roll_off_top(Vector3(0, 3.44, side * BOARD_Z), BOARD_SIZE * 0.5, Vector3(0, 0, -side))
		for piece in HOOP_SUPPORT:
			var center: Vector3 = piece[0]
			center.z *= side
			_collide_hoop_box(center, piece[1] * 0.5, MEC.hoop_bounce("suporte"), 0.68, "No suporte!", previous)
			# On top of the post or its arm (above the fence line, out of reach)
			# it rolls off a side, down behind the backboard to the floor.
			_roll_off_top(center, piece[1] * 0.5, Vector3(-1.0 if ball.position.x < 0.0 else 1.0, 0, 0))
		# A slow ball can balance between the back of the rim and the glass.
		var behind_rim := (ball.position.z - rim.z) * side
		var above_rim := ball.position.y - rim.y
		if behind_rim >= _rim_radius() - RIM_TUBE and absf(ball.position.z) < BOARD_Z \
				and above_rim > 0.0 and above_rim <= BALL_RADIUS + RIM_TUBE \
				and absf(ball.position.x) < _rim_radius() and ball_velocity.length_squared() < 0.36:
			var roll_side := -1.0 if ball.position.x < 0.0 else 1.0
			ball_velocity.x = roll_side * 0.85

## A slow ball resting on the top face of the box at [param center] (half
## extents [param half]) is set rolling along [param away] (flat), so it
## cannot settle where nobody reaches it.
func _roll_off_top(center: Vector3, half: Vector3, away: Vector3) -> void:
	var above := ball.position.y - (center.y + half.y)
	if above < 0.0 or above > BALL_RADIUS + 0.03:
		return
	if absf(ball.position.x - center.x) > half.x + 0.05 or absf(ball.position.z - center.z) > half.z + 0.05:
		return
	var flat := Vector2(ball_velocity.x, ball_velocity.z)
	if flat.length() > LODGED_ROLL_SPEED or absf(ball_velocity.y) > 1.0:
		return
	ball_velocity.x = away.x * LODGED_ROLL_SPEED
	ball_velocity.z = away.z * LODGED_ROLL_SPEED

func _collide_hoop_box(center: Vector3, half: Vector3, bounce: float, friction: float,
		caption: String, previous: Vector3) -> void:
	var low := center - half
	var high := center + half
	var contact := ball.position.clamp(low, high)
	if contact.is_equal_approx(ball.position):
		var prior_contact := previous.clamp(low, high)
		if prior_contact.is_equal_approx(previous):
			return
		contact = prior_contact
	_bounce_off(contact, BALL_RADIUS, bounce, friction, caption, previous)

func _bounce_off(contact: Vector3, radius: float, bounce: float, friction: float,
		caption: String, previous: Vector3) -> void:
	var offset := ball.position - contact
	var length := offset.length()
	if length >= radius:
		return
	var normal := offset / length if length > 0.0001 else (previous - contact).normalized()
	if normal.is_zero_approx():
		return
	ball.position = contact + normal * (radius + 0.001)
	var normal_speed := ball_velocity.dot(normal)
	if normal_speed >= 0.0:
		return
	var tangent := ball_velocity - normal * normal_speed
	var rebound := -normal_speed * bounce if normal_speed < -0.32 else 0.0
	ball_velocity = tangent * friction + normal * rebound
	if normal_speed < -1.0 and hoop_sound_cooldown <= 0.0:
		hoop_sound_cooldown = 0.12
		var hit_pitch := 1.48 if caption == "No aro!" else (0.78 if caption == "Na tabela!" else 0.65)
		_basket_sound(BOUNCE_AUDIO, -7.0, hit_pitch)
		message = caption

func _hard_pass_head_hit(previous: Vector3) -> bool:
	if ball_velocity.length_squared() < HARD_PASS_SPEED * HARD_PASS_SPEED:
		return false
	for i in roster.size():
		if i == pass_thrower or knock_time[i] > 0.0:
			continue
		var head := roster[i].position + Vector3.UP * 1.73
		var contact := Geometry3D.get_closest_point_to_segment(head, previous, ball.position)
		if contact.distance_squared_to(head) > HEAD_CONTACT_RADIUS * HEAD_CONTACT_RADIUS:
			continue
		knock_time[i] = 1.25
		ball.position = contact
		var incoming := Vector3(ball_velocity.x, 0.0, ball_velocity.z)
		var across := Vector3(-incoming.z, 0.0, incoming.x).normalized()
		var impact_side := (contact - head).dot(across)
		var side := signf(impact_side) if absf(impact_side) > 0.025 else (-1.0 if randf() < 0.5 else 1.0)
		var deflection := across * side * clampf(2.0 + absf(impact_side) * 9.0, 2.0, 4.0)
		ball_velocity = deflection + incoming * 0.10 + Vector3.UP * 2.4
		flight_kind = "loose"
		flight_time = 0.0
		aerial_target = -1
		pass_target = -1
		_basket_sound(STEAL_AUDIO)
		message = "Bolada! Jogador derrubado."
		return true
	return false

func _pass_threatens_head(index: int) -> bool:
	if ball_velocity.length_squared() < HARD_PASS_SPEED * HARD_PASS_SPEED:
		return false
	var head := roster[index].position + Vector3.UP * 1.73
	const LOOK_AHEAD := 0.13
	var future := ball.position + ball_velocity * LOOK_AHEAD - Vector3.UP * (0.5 * _gravity() * LOOK_AHEAD * LOOK_AHEAD)
	var closest := Geometry3D.get_closest_point_to_segment(head, ball.position, future)
	return closest.distance_squared_to(head) <= HEAD_CONTACT_RADIUS * HEAD_CONTACT_RADIUS

func _raised_block(index: int) -> bool:
	return roster[index].position.y > 0.15 and steal_attempts.has(index) and owner_index != index


func _block_hand(side: float, phase: float) -> Vector3:
	var lift := smoothstep(0.03, 0.29, phase) * (1.0 - smoothstep(0.72, 1.0, phase))
	return Vector3(side * 0.30, 0.91, -0.13).lerp(Vector3(side * 0.29, 1.83, -0.32), lift)


func _block_shot(previous: Vector3) -> bool:
	if _ball_in_basket():
		return false
	var best_distance := INF
	var best_contact := PackedVector3Array()
	var best_radius := 0.0
	var arm_block := false
	var blocker := -1
	for i in roster.size():
		var athlete := roster[i]
		if i == release_actor or athlete.position.y <= 0.15 or knock_time[i] > 0.0:
			continue
		var body := Geometry3D.get_closest_points_between_segments(previous, ball.position,
			athlete.to_global(Vector3.UP * 0.24), athlete.to_global(Vector3.UP * 1.68))
		var body_radius := BALL_RADIUS + 0.28
		var body_distance := previous.distance_squared_to(body[0])
		if body[0].distance_squared_to(body[1]) <= body_radius * body_radius and body_distance < best_distance:
			best_contact = body
			best_distance = body_distance
			best_radius = body_radius
			arm_block = false
		if _team(i) == shot_team or not _raised_block(i):
			continue
		var phase := 1.0 - float(steal_attempts[i]) / SWIPE_TIME
		if phase < 0.13 or phase > 0.88:
			continue
		var side := _steal_side(i)
		var hand := _block_hand(side, phase)
		var elbow := Vector3(side * 0.26, 1.17, -0.04).lerp(hand, 0.47)
		var arm := Geometry3D.get_closest_points_between_segments(previous, ball.position,
			athlete.to_global(elbow), athlete.to_global(hand))
		# Alcance (Saltador, Muralha) lengthens the blocking arm.
		var arm_radius := BALL_RADIUS + 0.10 + maxf(0.0, (_attr(i, "alcance", "bloqueio") - 1.0) * 0.8)
		var arm_distance := previous.distance_squared_to(arm[0])
		if arm[0].distance_squared_to(arm[1]) <= arm_radius * arm_radius and arm_distance <= best_distance:
			best_contact = arm
			best_distance = arm_distance
			best_radius = arm_radius
			arm_block = true
			blocker = i
	if best_contact.is_empty():
		return false
	var normal := (best_contact[0] - best_contact[1]).normalized()
	if normal.is_zero_approx():
		normal = -ball_velocity.normalized() if not ball_velocity.is_zero_approx() else Vector3.BACK
	ball.position = best_contact[1] + normal * (best_radius + 0.01)
	var rebound := Vector3(normal.x, 0.0, normal.z) * minf(ball_velocity.length() * 0.21, 2.1)
	var forward := Vector3(ball_velocity.x, 0.0, ball_velocity.z).normalized()
	rebound -= forward * maxf(rebound.dot(forward), 0.0)
	ball_velocity = rebound + Vector3.DOWN * (2.5 if arm_block else 1.7)
	flight_kind = "swatted"
	flight_time = 0.0
	dunk_left = 0.0
	dunk_actor = -1
	court_release_left = 0.0
	aerial_target = -1
	pass_target = -1
	_basket_sound(STEAL_AUDIO)
	_feel.trigger(0.20, 0.12, 0.045, Haptics.Kind.IMPACT, 1.0, session != null)
	message = "Toco! Bola solta." if arm_block else "Bloqueio com o corpo!"
	if chaos != null:
		chaos.on_block(blocker if arm_block else -1)
	return true

func _take(index: int, restart := false) -> void:
	if not restart and _ball_in_basket():
		return
	if chaos != null:
		chaos.on_take(index, restart)
	if not restart and ((flight_kind == "pass" and index == pass_target) or (_rebound_in_flight() and roster[index].position.y > 0.12)):
		_begin_receive_carry()
	else:
		receive_carry_left = 0.0
	ball_from_pass = false
	upward_rim_crossings = 0
	aerial_finish = -1
	if owner_index != index and (opening_tip or flight_time > 0.0 or owner_index >= 0):
		_show_possession_change(index, owner_index)
	opening_tip = false
	catch_attempts.erase(index)
	if owner_index != index:
		possession_guard = 1.10
		steal_attempts.clear()
	if _team(index) != shot_team:
		clock = POSSESSION_SECONDS
	shot_team = _team(index)
	shot_shooter = -1
	owner_index = index
	dribble_contact = -1
	if aerial_target != index:
		aerial_target = -1
	pass_target = -1
	flight_kind = ""
	shot_charge = -1.0
	pass_charge = -1.0
	decision = 0.35
	elapsed = 0.0

func _try_practice_lob() -> void:
	if not shooting_practice or dunk_left > 0.0 or _riding_vine(0):
		return
	var feet := roster[0].position
	if feet.y <= 0.35:
		return
	const TRAVEL := 0.26
	var receive_height := feet.y + jump_speed * TRAVEL - 0.5 * _jump_gravity() * TRAVEL * TRAVEL
	if receive_height <= 0.42:
		return
	var rim := _hoop(_team(0))
	var from := Vector3(clampf(feet.x + (-2.4 if feet.x > 0.0 else 2.4), -HALF.x + 0.35, HALF.x - 0.35),
		1.55, clampf(feet.z - signf(rim.z) * 2.2, -HALF.y + 0.35, HALF.y - 0.35))
	var movement: Vector3 = movement_velocity[0]
	var target := feet + Vector3(movement.x, 0, movement.z) * TRAVEL
	target.x = clampf(target.x, -HALF.x + 0.35, HALF.x - 0.35)
	target.z = clampf(target.z, -HALF.y + 0.35, HALF.y - 0.35)
	target.y = receive_height + 1.32
	practice_lob_queued = false
	owner_index = -1
	pass_target = 0
	pass_thrower = -1
	aerial_target = 0
	aerial_finish = -1
	pass_window = 1.05
	_basket_sound(PASS_AUDIO)
	_begin_flight(from, target, TRAVEL, "pass")
	message = "Ponte aérea! · Clique direito para enterrar no ar"

func _recall_practice_ball() -> void:
	practice_lob_queued = false
	dunk_left = 0.0
	dunk_actor = -1
	basket_display_left = 0.0
	ball_velocity = Vector3.ZERO
	_take(0, true)
	ball.position = _held_position()

func _reset_play(team: int, receiver := 0) -> void:
	locomotion_states.clear()
	last_vine.clear()
	aerial_finish = -1
	dunk_left = 0.0
	dunk_actor = -1
	boost_support.fill(0.0)
	boosted_jump.fill(false)
	steal_attempts.clear()
	catch_attempts.clear()
	aerial_target = -1
	_release_vine()
	for i in roster.size():
		airtime[i] = 0.0
		knock_time[i] = 0.0
		movement_velocity[i] = Vector3.ZERO
		roster[i].rotation.z = 0.0
		roster[i].position = Vector3((i % team_size - (team_size - 1) * 0.5) * 3.1, 0.0, 5.7 if _team(i) == 0 else -5.7)
	jump_height = 0.0
	jump_speed = 0.0
	clock = POSSESSION_SECONDS
	var candidates: Array[int] = []
	for index in roster.size():
		if _team(index) == team:
			candidates.append(index)
	_take(candidates[clampi(receiver, 0, candidates.size() - 1)], true)
	if chaos != null:
		chaos.on_dead_ball()

func _show_possession_change(index: int, previous: int) -> void:
	var stolen := previous >= 0 and _team(previous) != _team(index)
	var name := "Você" if index == local_slot else lan_labels[index].text
	steal_notice.text = ("%s roubou a bola" if stolen else "Posse: %s") % name
	steal_notice.modulate = Color.WHITE
	notice_left = 1.45
	steal_notice.show()

func _build_scoreboard(layer: CanvasLayer) -> void:
	var shell := VISUAL.hud_panel(VISUAL.CORAL, 12)
	layer.add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	shell.offset_left = -226.0
	shell.offset_right = 226.0
	shell.offset_top = 12.0
	var scores := VBoxContainer.new()
	scores.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scores.add_theme_constant_override("separation", 4)
	shell.add_child(scores)
	var score_row := HBoxContainer.new()
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 18)
	scores.add_child(score_row)
	score_home = VISUAL.label("CASA", 20, VISUAL.CORAL, VISUAL.DISPLAY)
	score_home.custom_minimum_size.x = 92
	score_home.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_row.add_child(score_home)
	hud = VISUAL.label("", 26, VISUAL.CREAM, VISUAL.NUMBERS)
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_row.add_child(hud)
	score_away = VISUAL.label("VISITANTE", 20, VISUAL.MINT, VISUAL.DISPLAY)
	score_away.custom_minimum_size.x = 92
	score_row.add_child(score_away)
	possession_text = VISUAL.label("", 14, VISUAL.MUTED, VISUAL.NUMBERS)
	possession_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scores.add_child(possession_text)
	# The match messages sit low in the middle; the command card
	# (painel_comandos.gd) has the bottom-left corner.
	var help := VISUAL.hud_panel()
	layer.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_left = -230
	help.offset_right = 230
	help.offset_top = -48
	help.offset_bottom = -12
	message_box = help
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 3)
	help.add_child(lines)
	feedback = VISUAL.label("", 17, VISUAL.CREAM, VISUAL.DISPLAY)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(feedback)

func _build_match_overlays(layer: CanvasLayer) -> void:
	var cross := VISUAL.label("+", 20, VISUAL.CREAM, VISUAL.NUMBERS)
	layer.add_child(cross)
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	cross.add_theme_constant_override("outline_size", 4)
	ball_pointer = BALL_INDICATOR.new()
	ball_pointer.name = "IndicadorBola"
	layer.add_child(ball_pointer)
	steal_notice = VISUAL.label("", 26, VISUAL.YELLOW, VISUAL.DISPLAY)
	layer.add_child(steal_notice)
	steal_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	steal_notice.offset_left = -190.0
	steal_notice.offset_right = 190.0
	steal_notice.offset_top = 84.0
	steal_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	steal_notice.add_theme_color_override("font_outline_color", VISUAL.NIGHT)
	steal_notice.add_theme_constant_override("outline_size", 6)
	steal_notice.hide()

	shot_energy_notice = VISUAL.hud_panel(VISUAL.CORAL, 13)
	layer.add_child(shot_energy_notice)
	shot_energy_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	shot_energy_notice.offset_left = -158.0
	shot_energy_notice.offset_right = 158.0
	shot_energy_notice.offset_top = -112.0
	shot_energy_notice.offset_bottom = -51.0
	var energy_copy := VBoxContainer.new()
	shot_energy_notice.add_child(energy_copy)
	var energy_title := VISUAL.label("ESTAMINA INSUFICIENTE", 20, VISUAL.CORAL, VISUAL.DISPLAY)
	energy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	energy_copy.add_child(energy_title)
	var energy_hint := VISUAL.label("Ande ou pare para recuperar", 14, VISUAL.CREAM)
	energy_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	energy_copy.add_child(energy_hint)
	shot_energy_notice.hide()

	stamina_meter = _corner_meter(layer, 20)
	charge_meter = CHARGE_BOLT.new()
	layer.add_child(charge_meter)
	charge_meter.hide()
	shot_arc = ARC_METER.new()
	layer.add_child(shot_arc)
	shot_arc.hide()
	jump_bar = ARC_METER.new()
	layer.add_child(jump_bar)
	jump_bar.hide()

	result_card = VISUAL.hud_panel(VISUAL.CORAL, 22)
	layer.add_child(result_card)
	result_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_card.offset_left = -202
	result_card.offset_right = 202
	result_card.offset_top = -90
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", 5)
	result_card.add_child(result)
	var caption := VISUAL.label("PLACAR FINAL", 14, VISUAL.MUTED, VISUAL.NUMBERS)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_child(caption)
	result_overlay = VISUAL.label("", 46, VISUAL.YELLOW, VISUAL.DISPLAY)
	result_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_child(result_overlay)
	result_score = VISUAL.label("", 26, VISUAL.CREAM, VISUAL.NUMBERS)
	result_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_child(result_score)
	result_card.hide()

## The end screen every sport shares (game/ui/recanto/fim_de_partida.gd).
## "Jogar de novo": a fresh court here (same settings), or on LAN the host
## takes everyone back to the room's lobby with the same teams.
func _show_end_screen(mine: int) -> void:
	var again := Callable()
	var back := func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if session == null:
			GameConfig.set_meta("basketball_return", "%s venceu!   %02d × %02d" % ["Casa" if score[0] > score[1] else "Visitante", score[0], score[1]])
		GameConfig.goto_scene("res://game/ui/menu.tscn")
	if session == null:
		again = func(): get_tree().reload_current_scene()
	elif session.hosting:
		again = func(): session.rematch()
	END_SCREEN.show_end(self, {"sport": "basquete", "outcome": "win" if score[mine] > score[1 - mine] else "loss",
		"score": "CASA  %02d × %02d  VISITANTE" % [score[0], score[1]], "reward": match_reward,
		"again": again, "waiting": session != null and not session.hosting, "back": back})

func _corner_meter(layer: CanvasLayer, right: float) -> RADIAL_METER:
	var meter := RADIAL_METER.new()
	layer.add_child(meter)
	meter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	meter.offset_left = -right - 110.0
	meter.offset_right = -right
	meter.offset_top = -132.0
	meter.offset_bottom = -20.0
	return meter

func _update_hud() -> void:
	# The old result card gave way to the shared end screen.
	result_card.visible = false
	if finished and not match_rewarded and not shooting_practice:
		match_rewarded = true
		var mine := _team(local_slot)
		match_reward = PROGRESS.finish_match(score[mine] > score[1 - mine],
			{"sport": "basquete", "mine": score[mine], "theirs": score[1 - mine], "unit": "pontos"})
		_show_end_screen(mine)
	if finished:
		var winner := "CASA" if score[0] > score[1] else "VISITANTE"
		result_overlay.text = "%s VENCEU!" % winner
		result_overlay.add_theme_color_override("font_color", VISUAL.CORAL if score[0] > score[1] else VISUAL.MINT)
		result_score.text = "%02d  ×  %02d" % [score[0], score[1]]
		if not match_reward.is_empty():
			result_score.text += "\n" + PROGRESS.reward_text(match_reward)
	possession_marker.visible = owner_index >= 0 and not finished
	if possession_marker.visible:
		var at := roster[owner_index].position
		possession_marker.position = Vector3(at.x, 0.038, at.z)
	for i in lan_labels.size():
		lan_labels[i].outline_size = 11 if i == owner_index else 4
		lan_labels[i].modulate = VISUAL.YELLOW if i == owner_index else (VISUAL.CORAL if _team(i) == 0 else VISUAL.MINT)
	var possession := "Bola solta" if owner_index < 0 else ("Você" if owner_index == local_slot else lan_labels[owner_index].text)
	hud.text = "%02d  ×  %02d" % [score[0], score[1]]
	possession_text.text = "%02d s   ·   %s" % [ceili(maxf(clock, 0.0)), possession]
	_update_ball_pointer()
	if timed_match:
		var seconds := ceili(match_seconds)
		var timer := "%02d:%02d" % [seconds / 60, seconds % 60]
		if match_seconds <= 0.0 and score[0] == score[1]:
			timer = "Morte súbita"
		possession_text.text = timer + "  ·  " + possession_text.text
	var reserve := stamina[local_slot]
	var stamina_color := VISUAL.CORAL if reserve < 0.25 else VISUAL.MINT
	stamina_meter.display(reserve, "ESTAMINA", "%d%%" % roundi(reserve * 100), stamina_color)
	# Commands of the moment for the card (painel_comandos.gd); a short tip
	# shows in the message box when there is no match message.
	var tip := ""
	var rows: Array = [["roubar", "Pegar, receber ou roubar"], ["proteger", "Marcar"], ["pular", "(Segure) Pular / toco"], ["correr", "Correr"]]
	var dunk_ready := owner_index == local_slot and _can_dunk(local_slot)
	if owner_index == local_slot:
		rows = [["arremessar", "(Segure) Arremessar"], ["passar", "Passar"], ["pular", "(Segure) Pular"],
			["crossover", "Crossover"], ["proteger", "Proteger a bola"], ["correr", "Correr"]]
		if dunk_ready:
			rows = [["passar", "Enterrar (no ar)"], ["arremessar", "(Segure) Arremessar"]]
		elif shot_charge >= 0.0:
			rows = [["arremessar", "Solte para arremessar"], ["cancelar", "Cancelar arremesso"]]
			tip = "Mire no aro e solte para arremessar"
		elif pass_charge >= 0.0:
			rows = [["passar", "Solte para passar"]]
			tip = "PASSE  %.2f / 0,35 s%s" % [pass_charge, "   SOLTE!" if absf(pass_charge - 0.35) < 0.10 else ""]
	if not opening_tip and not finished and not steal_attempts.has(local_slot) \
		and cooldown[local_slot] <= 0.0 and knock_time[local_slot] <= 0.0 \
		and stamina[local_slot] >= STEAL_ENERGY and _can_reach_dribble(local_slot):
		rows = [["roubar", "Roubar a bola"], ["proteger", "Marcar"], ["pular", "(Segure) Pular / toco"]]
		tip = "Mire na bola e dê o bote"
	if opening_tip:
		rows = [["pular", "Pular"], ["roubar", "Pegar a bola"], ["mover", "Mover"]]
		tip = "Corra para o círculo central" if tip_hold > 0.0 or ball_velocity.y > 0.0 else "Bola descendo · pule e pegue"
	if finished:
		rows = []

	var charging := shot_charge >= 0.0 or pass_charge >= 0.0
	charge_meter.visible = charging and owner_index == local_slot and not finished
	if charge_meter.visible:
		var ideal := (DUNK_RELEASE if dunk_ready else 0.36) if shot_charge >= 0.0 else 0.35
		var tolerance := DUNK_TOLERANCE * _attr(local_slot, "forca") if dunk_ready and shot_charge >= 0.0 else (0.045 if shot_charge >= 0.0 else 0.065)
		var held := maxf(shot_charge, pass_charge)
		var force := clampf(held / (0.72 if shot_charge < 0.0 else (SHOT_FULL_CHARGE if not dunk_ready else ideal * 1.45)), 0.0, 1.0)
		var good := (dunk_ready and shot_charge >= 0.0) or absf(held - ideal) <= tolerance
		var free_shot := shot_charge >= 0.0 and not dunk_ready
		var accent := VISUAL.YELLOW if free_shot else (VISUAL.MINT if good else (VISUAL.CORAL if held > ideal else VISUAL.YELLOW))
		charge_meter.display(force, "SOLTE" if good and not free_shot else "%d%%" % roundi(force * 100), accent)
		_position_charge_bolt()
		# A free jump shot in first person shows the arc beside the rim instead.
		if free_shot and not developer_third_person:
			charge_meter.visible = false
	_update_shot_meter()
	_update_jump_bar()
	if possession_guard > 0.0 and owner_index == local_slot and not finished and tip.is_empty():
		tip = "Posse protegida"
	if arena_kind == "jungle" and not finished:
		rows.append(["cipo", "(Segure no ar) Cipó"])
	if shooting_practice:
		score_home.hide()
		score_away.hide()
		hud.text = "Treino de arremesso"
		possession_text.text = "%d pontos" % score[0]
		if practice_lob_queued:
			rows = [["pular", "Pular para receber"], ["tecla:R", "Cancelar ponte aérea"]]
		else:
			rows.append_array([["tecla:R", "Chamar a bola"], ["tecla:T", "Ponte aérea"]])
	if chaos != null and not finished and CHAOS_RULES.is_full(chaos.energy[local_slot]):
		rows.append_array([["especial1", "Meteoro" if owner_index == local_slot else "Toco Ímã"],
			["especial2", "Teleguiado" if owner_index == local_slot else "Relâmpago"]])
	feedback.text = message if not message.is_empty() else tip
	message_box.visible = not feedback.text.is_empty()
	if painel != null:
		painel.set_rows(rows)

## Where a meter goes on screen: beside the rim the player attacks
## ([param side] +1 right, -1 left), or at the screen's side when the rim is
## behind or off the screen.
func _beside_rim(meter: Control, side: float) -> void:
	var screen := get_viewport().get_visible_rect().size
	var rim := to_global(_hoop(_team(local_slot)))
	var at := screen * Vector2(0.5 + side * 0.22, 0.42)
	if not camera.is_position_behind(rim):
		var projected := camera.unproject_position(rim)
		if Rect2(Vector2.ZERO, screen).grow(-40.0).has_point(projected):
			at = projected + Vector2(side * 70.0, -10.0)
	var origin := at - Vector2(0.0 if side > 0.0 else meter.size.x, meter.size.y * 0.5)
	meter.position = origin.clamp(Vector2.ZERO, screen - meter.size)

## The shot's power arc while the local player charges a free shot in first
## person: the fill is the power held now, the green band the power that
## reaches the rim from here as aimed (mecanicas_1p.gd shot_window, the
## shot's own launch, _human_shot_velocity).
func _update_shot_meter() -> void:
	var showing := shot_charge >= 0.0 and owner_index == local_slot and not finished \
		and not developer_third_person and not _can_dunk(local_slot)
	shot_arc.visible = showing
	if not showing:
		return
	var rim := _hoop(_team(local_slot))
	var from := _shot_release_point(local_slot)
	var aim := _aim_through_crosshair(local_slot, from, -camera.global_basis.z, rim)
	var span := _shot_zone(local_slot, from, aim, rim)
	var aim_hint := ""
	if span.is_empty():
		# Even the softest shot flies long: aim lower; even the hardest shot
		# falls short: too far for this athlete's força; otherwise aim higher.
		var softest := _human_shot_velocity(local_slot, from, aim, 0.0, rim, true)
		var hardest := _human_shot_velocity(local_slot, from, aim, SHOT_FULL_CHARGE, rim, true)
		if MEC.landing_error(from, softest, rim, _gravity()) > 0.0:
			aim_hint = "MIRE MAIS BAIXO"
		elif MEC.landing_error(from, hardest, rim, _gravity()) < 0.0:
			aim_hint = "LONGE DEMAIS"
		else:
			aim_hint = "MIRE MAIS ALTO"
	shot_arc.display_arc(clampf(shot_charge / SHOT_FULL_CHARGE, 0.0, 1.0), float(span.get("lo", -1.0)), float(span.get("hi", -1.0)), aim_hint)
	_beside_rim(shot_arc, 1.0)

## Where a first-person jump shot leaves: the set point over the forehead on
## the shooting side (_shot_ball at full lift), as the others see it.
func _shot_release_point(index: int) -> Vector3:
	var hand := preferred_hand if index == local_slot else float(remote_controls.get(index, {}).get("hand", 1.0))
	var yaw := view_yaw if index == local_slot else roster[index].rotation.y
	return roster[index].position + _shot_ball(hand, 1.0).rotated(Vector3.UP, yaw)

## [param aim] (where the eyes look) turned to leave the ball at
## [param from] toward the point the crosshair covers at the rim's distance:
## the ball sits low on the hand's side, so without this a shot aimed at the
## rim would fly parallel to the aim, wide of it by the hand's offset.
func _aim_through_crosshair(index: int, from: Vector3, aim: Vector3, rim: Vector3) -> Vector3:
	var eye: Vector3 = _aim_of(index)[0]
	var flat := Vector2(aim.x, aim.z).length()
	if flat < 0.05:
		return aim
	var point := eye + aim * (Vector2(rim.x - eye.x, rim.z - eye.z).length() / flat)
	var turned := point - from
	return turned.normalized() if turned.length() > 0.1 else aim

## The arc meter's green band for [param index] shooting from [param from]
## along [param aim] at [param rim] (mecanicas_1p.gd shot_zone over the
## shot's own launch): {best, lo, hi} or {}.
func _shot_zone(index: int, from: Vector3, aim: Vector3, rim: Vector3) -> Dictionary:
	var launch := func(power: float) -> Vector3:
		return _human_shot_velocity(index, from, aim, power * SHOT_FULL_CHARGE, rim, true)
	return MEC.shot_zone(launch, from, rim, _gravity(), _attr(index, "tecnica"))

## The jump's charge bar, on the rim's other side, while the jump is held.
func _update_jump_bar() -> void:
	var showing := jump_charge >= 0.0 and not finished and not developer_third_person
	jump_bar.visible = showing
	if showing:
		jump_bar.display_bar(jump_charge / MEC.jump_full_charge())
		_beside_rim(jump_bar, -1.0)

func _position_charge_bolt() -> void:
	var screen := get_viewport().get_visible_rect().size
	var meter_size := charge_meter.size
	var side := -signf(preferred_hand)
	var fallback := screen * Vector2(0.5 + side * 0.12, 0.62) - meter_size * 0.5
	var depth := -camera.to_local(ball.global_position).z
	var weight := smoothstep(0.12, 0.42, depth)
	var position := fallback
	if weight > 0.0 and not camera.is_position_behind(ball.global_position):
		var center := camera.unproject_position(ball.global_position)
		var edge := camera.unproject_position(ball.global_position + camera.global_basis.x * BALL_RADIUS)
		var top := camera.unproject_position(ball.global_position + camera.global_basis.y * BALL_RADIUS)
		var radius := absf(edge.x - center.x)
		var x := center.x + radius * 0.82 if side > 0.0 else center.x - radius * 0.82 - meter_size.x
		var projected := Vector2(
			clampf(x, 12.0, maxf(12.0, screen.x - meter_size.x - 12.0)),
			clampf(lerpf(center.y, top.y, 0.70) - meter_size.y * 0.65,
				12.0, maxf(12.0, screen.y - meter_size.y - 24.0)))
		position = fallback.lerp(projected, weight)
	charge_meter.position = position


func _update_ball_pointer() -> void:
	var shown := owner_index != local_slot and not finished
	var distance := _flat_distance(roster[local_slot].position, ball.position) if local_slot < roster.size() else 0.0
	ball_pointer.show_ball(get_viewport().get_camera_3d(), ball.global_position, BALL_RADIUS, distance, shown, get_process_delta_time())

func _dribble() -> float:
	var phase := fposmod(elapsed / 0.47 + 0.5, 1.0)
	return 1.0 - pow(absf(phase * 2.0 - 1.0), 2.0)

## True when [param index]'s dribble is seen in third person: everyone but the
## local player in their own first-person view.
func _third_person_dribble(index: int) -> bool:
	return index >= 0 and not (index == local_slot and not developer_third_person)

## How fast athlete [param index] moves, from 0 (still) to 1 (full run speed).
func _run_share(index: int) -> float:
	if index < 0 or index >= movement_velocity.size():
		return 0.0
	return clampf(Vector2(movement_velocity[index].x, movement_velocity[index].z).length() / RUN_SPEED, 0.0, 1.0)

## Where the dribble meets the hand, on the floor plane (athlete space, y 0):
## beside the hand's hip and ahead of the feet, a little further ahead running.
## [param side] is the lateral offset (visible_hand by default).
func _dribble_anchor(index: int, side: float = INF) -> Vector3:
	var tuning := DRIBBLE_PATH.tuning()
	if is_inf(side):
		side = visible_hand
	var width := float(arm_looks[index].get("weight", 0.0)) if index >= 0 and index < arm_looks.size() else 0.0
	var clearance := BALL_RADIUS + 0.14 + maxf(width, 0.0) * 0.045 + 0.015
	# Carry the crossover in front of the player instead of through the body.
	var forward := sqrt(maxf(0.0, clearance * clearance - side * side))
	forward = maxf(forward, float(tuning.get("drible_frente_min", 0.45))) \
		+ float(tuning.get("drible_frente_correndo", 0.22)) * _run_share(index)
	if index >= 0 and index < movement_velocity.size() and side != 0.0:
		# Moving toward the ball's side, the feet land that way: the ball goes
		# further out with the sideways speed (it changes slowly, so the bounce
		# stays straight).
		var local_velocity: Vector3 = movement_velocity[index].rotated(Vector3.UP, -roster[index].rotation.y - body_frames[index].rotation.y)
		side += signf(side) * float(tuning.get("drible_abrir_lateral", 0.14)) * clampf(local_velocity.x * signf(side) / RUN_SPEED, 0.0, 1.0)
	return Vector3(side, 0.0, -forward)

## Length of one dribble cycle for athlete [param index]: the standing rhythm,
## or, moving, a whole number of bounces per gait cycle (two steps), so the
## ball keeps time with the feet.
func _dribble_period(index: int) -> float:
	var tuning := DRIBBLE_PATH.tuning()
	var standing := float(tuning.get("drible_periodo_parado", 0.48))
	var shortest := float(tuning.get("drible_periodo_min", 0.40))
	var longest := float(tuning.get("drible_periodo_max", 0.56))
	var speed := Vector2(movement_velocity[index].x, movement_velocity[index].z).length()
	if speed < 0.3:
		return standing
	var gait := _gait_cycle(index, speed)
	var bounces := maxi(1, ceili(gait / longest))
	return clampf(gait / bounces, shortest, longest)

## Seconds of athlete [param index]'s gait cycle at [param speed]: a stride's
## two steps, or a slide's step and close.
func _gait_cycle(index: int, speed: float) -> float:
	var gait := gaits.get(index) as GAIT
	return gait.current_cycle(DRIBBLE_PATH.tuning(), speed) if gait != null else GAIT.cycle_time(DRIBBLE_PATH.tuning(), speed)

## Plans the next bounce of athlete [param index] from where the ball is now.
func _plan_dribble(index: int) -> void:
	var tuning := DRIBBLE_PATH.tuning()
	var run := _run_share(index)
	var release := lerpf(float(tuning.get("drible_altura_soltura", 0.50)), float(tuning.get("drible_altura_soltura_correndo", 0.60)), run)
	dribble_cycle = DRIBBLE_PATH.plan(_dribble_period(index), float(tuning.get("drible_contato", 0.36)), release,
		BALL_RADIUS, float(tuning.get("drible_gravidade", 9.8)), float(tuning.get("drible_restituicao", 0.80)),
		float(tuning.get("drible_velocidade_pegada", 0.4)),
		Vector2(float(tuning.get("drible_pegada_acima_min", -0.06)), float(tuning.get("drible_pegada_acima_max", 0.20))))
	dribble_from = ball.position

## Advances the third-person dribble of athlete [param index] by [param dt]
## and returns the ball's position (court space). In the air the ball moves in
## a straight line at constant speed from where it left the hand to where the
## hand will be at the catch; in the hand it moves with the athlete.
func _step_dribble(index: int, dt: float) -> Vector3:
	var drawn := _body_transform(index)
	if dribble_actor != index or dribble_cycle.is_empty():
		dribble_actor = index
		dribble_time = 0.0
		ball.position = drawn * (_dribble_anchor(index) + Vector3.UP * DRIBBLE_PATH.tuning().get("drible_altura_soltura", 0.50))
		_plan_dribble(index)
	dribble_time += dt
	var moving := Vector2(movement_velocity[index].x, movement_velocity[index].z).length() > 0.3
	if moving and DRIBBLE_PATH.in_hand(dribble_cycle, dribble_time):
		# Keep time with the feet: nudge the cycle toward the gait's phase, so the
		# ball meets the floor at the same point of every stride. Only while the
		# hand has the ball (it moves with the athlete then): in the air a time
		# shift would jerk the ball along its path.
		var tuning := DRIBBLE_PATH.tuning()
		var period: float = dribble_cycle.period
		var gait := _gait_cycle(index, maxf(Vector2(movement_velocity[index].x, movement_velocity[index].z).length(), 0.3))
		var bounces := maxf(1.0, roundf(gait / period))
		var wanted := fposmod(gait_phase[index] * bounces + float(tuning.get("drible_fase_passada", 0.25)), 1.0) * period
		var gap := wrapf(wanted - dribble_time, -period * 0.5, period * 0.5)
		dribble_time += gap * clampf(float(tuning.get("drible_trava_fase", 4.0)) * dt, 0.0, 1.0)
	var was := dribble_time - dt
	if dribble_time >= float(dribble_cycle.period):
		dribble_time = fposmod(dribble_time, float(dribble_cycle.period))
		was = -1.0
		_plan_dribble(index)
		# The ball leaves from where the hand is now (ball.position is a frame old).
		dribble_from = drawn * _dribble_anchor(index)
	var fall: float = dribble_cycle.fall
	if was < fall and dribble_time >= fall:
		_basket_sound(BOUNCE_AUDIO, -4.0 if index == 0 else -8.0)
	var hand := drawn * _dribble_anchor(index)
	var at := hand
	if not DRIBBLE_PATH.in_hand(dribble_cycle, dribble_time):
		var flight: float = dribble_cycle.flight
		var velocity: Vector3 = movement_velocity[index]
		var catch := hand + Vector3(velocity.x, 0.0, velocity.z) * (flight - dribble_time)
		at = dribble_from.lerp(catch, DRIBBLE_PATH.flight_progress(dribble_cycle, dribble_time))
	at.y = DRIBBLE_PATH.height(dribble_cycle, dribble_time)
	return at

## Where athlete [param index]'s drawn body stands (court space): the
## athlete turned by the hips' turn (body_frames).
func _body_transform(index: int) -> Transform3D:
	return roster[index].transform * body_frames[index].transform

## Height of the ball in the dribble, 0 at the floor and 1 at the top of the
## bounce, for the arm and body poses.
func _dribble_level(index: int) -> float:
	if not _third_person_dribble(index) or dribble_cycle.is_empty():
		return _dribble()
	var top := maxf(float(dribble_cycle.catch_height), float(dribble_cycle.release_height)) + 0.04
	return clampf((ball.position.y - BALL_RADIUS) / maxf(top - BALL_RADIUS, 0.01), 0.0, 1.0)

func _air_carry(index: int) -> bool:
	return roster[index].position.y > 0.08 or _riding_vine(index)

func _dribble_offset(index: int, lateral: float = INF) -> Vector3:
	var height := lerpf(BALL_RADIUS, DRIBBLE_APEX, _dribble())
	var width := float(arm_looks[index].get("weight", 0.0))
	# Allow for the planted shoes near the floor and the torso above them.
	var body_radius := lerpf(0.17, 0.14, smoothstep(0.25, 0.61, height))
	var clearance := BALL_RADIUS + body_radius + maxf(width, 0.0) * 0.045 + 0.015
	var side := visible_hand if is_inf(lateral) else lateral
	# The local player's own first-person view shows no legs: it keeps the
	# closer dribble of that view.
	if index == local_slot and not developer_third_person:
		side *= FIRST_PERSON_DRIBBLE_WIDTH / DRIBBLE_WIDTH
		var near := sqrt(maxf(0.0, clearance * clearance - side * side))
		return Vector3(side, height, -maxf(-DRIBBLE_DEPTH, near))
	var anchor := _dribble_anchor(index, side)
	return Vector3(anchor.x, height, anchor.z)

func _dribble_side() -> float:
	return visible_hand

func _safe_dribble_side(index: int, preferred: float) -> float:
	if index < 0 or index >= roster.size():
		return preferred
	var actor := roster[index]
	var desired := -1.0 if preferred < 0.0 else 1.0
	var current := -1.0 if visible_hand < 0.0 else 1.0
	var preferred_risk := _dribble_side_risk(index, desired)
	var current_risk := _dribble_side_risk(index, current)
	# Preserve the normal hand unless a nearby body occupies its dribble lane.
	if current == desired:
		if preferred_risk < 0.025:
			return desired
		var free_side := -desired
		return free_side if _dribble_side_risk(index, free_side) + 0.035 < preferred_risk else desired
	# Hold the crossover while crowded; return to the requested hand once both lanes clear.
	if current_risk < 0.025 and preferred_risk < 0.025:
		return desired
	var return_side := -current
	return return_side if _dribble_side_risk(index, return_side) + 0.035 < current_risk else current

func _dribble_side_risk(index: int, side: float) -> float:
	var actor := roster[index]
	var lane := actor.position + _dribble_offset(index, side * DRIBBLE_WIDTH).rotated(Vector3.UP, actor.rotation.y)
	var risk := 0.0
	for other_index in roster.size():
		if other_index == index:
			continue
		var other := roster[other_index]
		var distance := _flat_distance(lane, other.position)
		if absf(actor.position.y - other.position.y) > 0.65:
			continue
		var overlap := maxf(0.0, 0.86 - distance)
		risk += overlap * overlap
	return risk

## How far from the center an athlete can go (x, z; m): the fence less a
## body's room (as _move clamps).
func reach_limit() -> Vector2:
	return HALF - Vector2(0.35, 0.35)

func _hoop(team: int) -> Vector3:
	var rim := Vector3(0, HOOP_Y, -10.6 if team == 0 else 10.6)
	# Aro em órbita (Basquete Caos, Órbita) moves one rim for a while.
	return rim + chaos.rim_offset(team) if chaos != null else rim

func _team(index: int) -> int:
	var teams: Array = match_settings.get("teams", [])
	if index >= 0 and index < teams.size():
		return clampi(int(teams[index]), 0, 1)
	return 0 if index < team_size else 1

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _ring(at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.035
	torus.outer_radius = radius
	torus.rings = 48
	torus.ring_segments = 8
	return _mesh(torus, at, color)

func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(box, at, color)

func _mesh(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	item.mesh = mesh
	item.material_override = mat
	item.position = at
	add_child(item)
	return item
