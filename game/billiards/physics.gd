extends RefCounted
## SI units, equal solid spheres, level cue. No engine-dependent rigid bodies.
## Cloth transitions analytically from sliding to rolling; contacts use impulses.
const ATTR := preload("res://game/core/atributos_atleta.gd")
const R := 0.02625
const MASS := 0.142
const HALF := Vector2(0.71, 1.42)
const G := 9.81
const SLIDE := 0.20
const ROLL := 0.012
const BALL_E := 0.94
const RAIL_E := 0.82
const BALL_MU := 0.045
const RAIL_MU := 0.14
const TICK := 1.0 / 240.0
const POCKET_R := 0.047
const WELL_TOP := 0.055
const WELL_BASE := 0.037
const WELL_DEPTH := 0.24
const D_CENTER := Vector2(0,0.85)
const D_RADIUS := 0.23
const SPOTS := [Vector2(0.115,0.97),Vector2(0.355,-0.71),Vector2(0.23,0.85),Vector2(-0.23,0.85),Vector2(0,0.85),Vector2.ZERO,Vector2(0,-0.71),Vector2(0,-1.16)]
const POCKETS := [Vector2(0.71,1.42),Vector2(0.755,0),Vector2(0.71,-1.42),Vector2(-0.71,-1.42),Vector2(-0.755,0),Vector2(-0.71,1.42)]

var balls: Array[Dictionary] = []
var rails: Array[Array] = []
var events: Array[Dictionary] = []
var accumulator := 0.0
var elapsed := 0.0
var pool_mode := false
const POOL_START := Vector2(0,0.85)
const FOOT_SPOT := Vector2(0,-0.71)

func _init(pool := false) -> void:
	pool_mode = pool
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			rails.append([Vector2(side*HALF.x,end*0.047),Vector2(side*HALF.x,end*(HALF.y-0.062))])
			rails.append([Vector2(side*HALF.x,end*0.047),Vector2(side*(HALF.x+0.065),end*0.034)])
			rails.append([Vector2(side*HALF.x,end*(HALF.y-0.062)),Vector2(side*(HALF.x+0.026),end*(HALF.y-0.026))])
			rails.append([Vector2(side*(HALF.x-0.062),end*HALF.y),Vector2(side*(HALF.x-0.026),end*(HALF.y+0.026))])
		rails.append([Vector2(-HALF.x+0.062,side*HALF.y),Vector2(HALF.x-0.062,side*HALF.y)])
	rack()

func rack() -> void:
	balls.clear()
	events.clear()
	accumulator = 0.0
	elapsed = 0.0
	for id in (16 if pool_mode else 8):
		balls.append({"id":id,"p":Vector2.ZERO,"v":Vector2.ZERO,"w":Vector3.ZERO,"live":true,"q":Quaternion.IDENTITY,"pocket":-1})
	if pool_mode:
		balls[0].p = POOL_START
		var ids := [1,9,2,3,8,10,11,4,12,5,6,13,7,14,15]
		var index := 0
		for row in 5:
			for col in row+1:
				balls[ids[index]].p = FOOT_SPOT+Vector2((col-row*0.5)*(2*R+0.00002),-row*(2*R+0.00002)*sqrt(3.0)*0.5)
				index += 1
	else:
		for id in 8: balls[id].p = SPOTS[id]

func can_place(p: Vector2, kitchen := false) -> bool:
	var outside_start := p.y < HALF.y*0.5 if pool_mode else (p.y < D_CENTER.y or p.distance_to(D_CENTER) > D_RADIUS)
	if not p.is_finite() or absf(p.x) > HALF.x-R or absf(p.y) > HALF.y-R or (kitchen and outside_start):
		return false
	for pocket: Vector2 in POCKETS:
		if p.distance_to(pocket) < POCKET_R+R: return false
	for ball in balls:
		if ball.id != 0 and ball.live and p.distance_to(ball.p) < 2.0*R+0.0001: return false
	return true

func place(p: Vector2, kitchen := false) -> bool:
	if not can_place(p,kitchen): return false
	balls[0].merge({"p":p,"v":Vector2.ZERO,"w":Vector3.ZERO,"live":true,"pocket":-1},true)
	return true

## Bar-pool rule used by Recanto: the cue ball always returns to the fixed
## opening spot after a scratch.  It is not ball-in-hand placement.
func reset_white() -> void:
	balls[0].merge({"p":POOL_START,"v":Vector2.ZERO,"w":Vector3.ZERO,"live":true,"pocket":-1},true)

## Aim preview sightline length (m) scaled by the athlete's alcance multiplier.
static func aim_guide_reach(alcance_mult: float) -> float:
	var effect := maxf(float(ATTR.tuning().get("efeito_maximo", 0.15)), 0.001)
	return clampf(1.65 + ((alcance_mult - 1.0) / effect) * 1.15, 0.65, 3.5)

## Maximum angular stroke scatter (radians) for a human stroke at [param power]
## 0..1: high técnica keeps the cue laser-true, low técnica introduces real aim wobble.
static func aim_scatter(tecnica_mult: float, power: float) -> float:
	var spread := ATTR.spread_scale(tecnica_mult)
	var deficit := ATTR.skill_deficit(tecnica_mult)
	return (0.0012 * spread + 0.028 * deficit) * lerpf(0.55, 1.30, clampf(power, 0.0, 1.0))

## Maximum spin offset radius controllable by an athlete with [param tecnica_mult].
static func max_spin_offset(tecnica_mult: float) -> float:
	return clampf(0.72 * tecnica_mult, 0.52, 0.82)

func shoot(direction: Vector2, power: float, offset: Vector2, chalk: float, mods: Dictionary = {}) -> Dictionary:
	if moving() or not balls[0].live or not direction.is_finite() or direction.length_squared() < 0.5 or not offset.is_finite() or not is_finite(power): return {}
	var forca_mult := float(mods.get("forca", 1.0))
	var tec_mult := float(mods.get("tecnica", 1.0))
	var chalk_cost := clampf(float(mods.get("chalk_cost", 1.0)), 0.45, 1.6)
	# Real cue elevation angle in radians (0 = level cue, >0 = butt raised over rail).
	var elevation := clampf(float(mods.get("elevation", 0.0)), 0.0, deg_to_rad(55.0))
	direction = direction.normalized()
	offset = offset.limit_length(max_spin_offset(tec_mult))
	var coverage := clampf(chalk,0.0,1.0)
	var mu := lerpf(0.32,0.82,coverage) * clampf(tec_mult, 0.75, 1.35)
	# Steep downward cue strikes slightly increase tip-slip risk when applying spin.
	var tangent := offset.length()/sqrt(1.0-offset.length_squared()) + sin(elevation) * offset.length() * 0.22
	var miscue := tangent > mu
	if miscue:
		# Tip slides: deterministic glancing impulse and reduced transfer.
		direction = direction.rotated(offset.x*0.16)
		offset *= mu/maxf(tangent,0.001)
	else:
		# Small cue deflection with side english (reduced by higher técnica).
		direction = direction.rotated(-offset.x*0.035*ATTR.spread_scale(tec_mult))
	var speed := lerpf(0.12,8.5,pow(clampf(power,0,1),1.4))/(1.0+2.5*offset.length_squared())
	speed *= ATTR.power_scale(forca_mult, 1.25)
	if miscue: speed *= 0.45
	# Downward cue elevation transfers cos(elevation) into horizontal motion
	# (the vertical component is absorbed by the slate bed) and tilts the spin
	# axis so side english produces real cloth swerve (massé) in _cloth().
	var cos_e := cos(elevation)
	var sin_e := sin(elevation)
	var horiz_speed := speed * cos_e
	var flat_fwd := Vector3(direction.x, 0.0, direction.y)
	var right := flat_fwd.cross(Vector3.UP)
	var strike_3d := (flat_fwd * cos_e + Vector3.DOWN * sin_e).normalized()
	var cue_up := right.cross(strike_3d).normalized()
	var contact := -strike_3d * R * sqrt(1.0 - offset.length_squared()) + right * offset.x * R + cue_up * offset.y * R
	balls[0].v = direction * horiz_speed
	balls[0].w = contact.cross(strike_3d * speed) / (0.4 * R * R)
	# Steep elevation also trims clean low-ball draw slightly as the ball is driven into the bed.
	if elevation > 0.08 and offset.y < 0.0:
		var draw_keep := lerpf(1.0, 0.65, clampf(sin_e, 0.0, 1.0))
		balls[0].w = Vector3(balls[0].w.x * draw_keep, balls[0].w.y, balls[0].w.z * draw_keep)
	events.clear()
	elapsed = 0.0
	var wear := (0.16 + offset.length() * 0.10 + power * 0.04) * chalk_cost
	return {"miscue":miscue,"chalk":maxf(0,coverage-wear),"speed":horiz_speed,"elevation":elevation}

func moving() -> bool:
	for b in balls:
		if b.get("falling", false): return true
		if b.live and ((b.v as Vector2).length_squared() > 0.000001 or (b.w as Vector3).length_squared() > 0.0001): return true
	return false

func advance(dt: float) -> void:
	accumulator += maxf(0,dt)
	while accumulator >= TICK:
		accumulator -= TICK
		var fastest := 0.0
		for b in balls:
			if b.live: fastest = maxf(fastest,(b.v as Vector2).length())
		var subdivisions := maxi(1,ceili(fastest*TICK/(R*0.35)))
		for step in subdivisions: _step(TICK/subdivisions)

func _cloth(b: Dictionary, dt: float) -> void:
	var w: Vector3 = b.w
	var v: Vector2 = b.v
	var slip := v+Vector2(w.z*R,-w.x*R)
	var remaining := dt
	if slip.length() > 0.00001:
		var sliding := minf(dt,slip.length()/(3.5*SLIDE*G))
		var acceleration := -slip.normalized()*SLIDE*G
		b.p += v*sliding+0.5*acceleration*sliding*sliding
		v += acceleration*sliding
		w += Vector3.DOWN.cross(Vector3(acceleration.x,0,acceleration.y))*sliding/(0.4*R)
		remaining -= sliding
	if remaining > 0:
		var speed := v.length()
		var duration := minf(remaining,speed/(ROLL*G))
		var a := -v.normalized()*ROLL*G
		b.p += v*duration+0.5*a*duration*duration
		v = v.move_toward(Vector2.ZERO,ROLL*G*duration)
		w.x = v.y/R
		w.z = -v.x/R
	w.y = move_toward(w.y,0,12.0*dt)
	if v.length_squared() < 0.000001 and Vector2(w.x,w.z).length_squared() < 0.002:
		v = Vector2.ZERO
		w.x = 0
		w.z = 0
	if absf(w.y) < 0.001: w.y = 0
	b.v = v
	b.w = w
	if w.length_squared() > 0.000001: b.q = (Quaternion(w.normalized(),w.length()*dt)*(b.q as Quaternion)).normalized()

# Captured balls leave play immediately but keep moving inside the tapered pocket.
func _fall(b: Dictionary, dt: float) -> void:
	var center: Vector2 = POCKETS[b.pocket]
	var offset: Vector2 = b.p - center
	var velocity: Vector2 = b.v
	velocity -= (offset * 95.0 + velocity * 5.0) * dt
	offset += velocity * dt
	b.down_speed += G * dt
	b.depth += b.down_speed * dt
	var radius := lerpf(WELL_TOP, WELL_BASE, clampf((b.depth - R) / WELL_DEPTH, 0, 1))
	var limit := lerpf(POCKET_R, radius - R, smoothstep(0.0, R, b.depth))
	if offset.length_squared() > limit * limit:
		var normal := offset.normalized()
		offset = normal * limit
		velocity -= normal * (1.32 * maxf(0, velocity.dot(normal)))
	b.p = center + offset
	b.v = velocity
	var spin: Vector3 = b.w
	if spin.length_squared() > 0.000001:
		b.q = (Quaternion(spin.normalized(), spin.length() * dt) * (b.q as Quaternion)).normalized()
		b.w = spin * exp(-6.0 * dt)
	if b.depth >= WELL_DEPTH:
		b.depth = WELL_DEPTH
		if b.down_speed > 0.6:
			b.down_speed *= -0.18
		else:
			b.falling = false
			b.down_speed = 0.0
			b.v = Vector2.ZERO
			b.w = Vector3.ZERO

func _step(dt: float) -> void:
	elapsed += dt
	for b in balls:
		if not b.live:
			if b.get("falling", false): _fall(b, dt)
			continue
		_cloth(b,dt)
		for pocket in POCKETS.size():
			if (b.p as Vector2).distance_to(POCKETS[pocket]) < POCKET_R:
				b.live = false
				b.pocket = pocket
				b.falling = true
				b.depth = 0.0
				b.down_speed = 0.0
				b.v = (b.v as Vector2).limit_length(1.35)
				events.append({"type":"pocket","ball":b.id,"pocket":pocket,"time":elapsed})
				break
	for i in balls.size():
		var a := balls[i]
		if not a.live: continue
		for j in range(i+1,balls.size()):
			var b := balls[j]
			if not b.live: continue
			var difference: Vector2 = b.p-a.p
			var distance := difference.length()
			if distance >= 2*R: continue
			var n := difference/maxf(distance,0.0000001) if distance > 0.0000001 else Vector2.RIGHT
			var overlap := maxf(0,2*R-distance)*0.5+0.00000005
			a.p -= n*overlap
			b.p += n*overlap
			var normal := Vector3(n.x,0,n.y)
			var av: Vector2 = a.v
			var bv: Vector2 = b.v
			var relative := Vector3(bv.x-av.x,0,bv.y-av.y)-(b.w as Vector3).cross(normal*R)-(a.w as Vector3).cross(normal*R)
			var approach := relative.dot(normal)
			if approach >= 0: continue
			var jn := -(1+BALL_E)*approach*0.5
			var tangent := relative-normal*approach
			var jt := (-tangent/7.0).limit_length(BALL_MU*jn)
			var impulse := normal*jn+jt
			a.v -= Vector2(impulse.x,impulse.z)
			b.v += Vector2(impulse.x,impulse.z)
			a.w -= normal.cross(impulse)/(0.4*R)
			b.w -= normal.cross(impulse)/(0.4*R)
			events.append({"type":"contact","a":i,"b":j,"time":elapsed,"speed":-approach})
		for segment in rails: _rail(a,segment)
		# Safety beyond the physical pocket throats: never silently lose a ball.
		if absf(a.p.x) > HALF.x+0.18 or absf(a.p.y) > HALF.y+0.18:
			a.live = false
			a.v = Vector2.ZERO
			a.w = Vector3.ZERO
			events.append({"type":"off","ball":i,"time":elapsed})

func _rail(b: Dictionary, segment: Array) -> void:
	var closest := Geometry2D.get_closest_point_to_segment(b.p,segment[0],segment[1])
	var difference: Vector2 = b.p-closest
	var distance := difference.length()
	if distance >= R or distance < 0.0000001: return
	var n := difference/distance
	b.p += n*(R-distance+0.0000001)
	var normal := Vector3(n.x,0,n.y)
	var v: Vector2 = b.v
	var surface := Vector3(v.x,0,v.y)+(b.w as Vector3).cross(-normal*R)
	var approach := surface.dot(normal)
	if approach >= 0: return
	var jn := -(1+RAIL_E)*approach
	var tangential := surface-normal*approach
	# Horizontal cushion friction transfers side spin; cloth handles vertical support.
	tangential.y = 0
	var impulse := normal*jn+(-tangential/3.5).limit_length(RAIL_MU*jn)
	b.v += Vector2(impulse.x,impulse.z)
	b.w += (-normal).cross(impulse)/(0.4*R)
	events.append({"type":"rail","ball":b.id,"time":elapsed,"speed":-approach})

func kinetic_energy() -> float:
	var total := 0.0
	for b in balls:
		if b.live: total += 0.5*MASS*(b.v as Vector2).length_squared()+0.2*MASS*R*R*(b.w as Vector3).length_squared()
	return total
