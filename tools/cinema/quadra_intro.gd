extends Node2D
## Animated broadcast bumper, drawn in the same palette and type as the lobby.
const FONT := preload("res://game/ui/recanto/BarlowCondensed-ExtraBold.ttf")
const BADGE := preload("res://game/logo/recanto_icon.svg")
const ART := [preload("res://game/ui/recanto/basquete.png"), preload("res://game/ui/recanto/tenis.png"), preload("res://game/ui/recanto/volei.png")]
const NAMES := ["BASQUETE", "TÊNIS", "VÔLEI"]
const INK := Color("#14172b")
const CREAM := Color("#fff3d8")
const COLORS := [Color("#ff806e"), Color("#60dfbb"), Color("#b6a3fb")]
const SEGMENT := 3.0
var time := 0.0

func _process(dt: float) -> void:
	time += dt
	queue_redraw()
	if time >= 12.0:
		get_tree().quit()

func _draw() -> void:
	var size := get_viewport_rect().size
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1280,720))
	draw_rect(Rect2(0,0,1280,720), INK)
	var sport := mini(int(time / SEGMENT), 3)
	var phase := fmod(time, SEGMENT) / SEGMENT
	if sport == 3:
		var settle := smoothstep(0,0.15,phase)
		draw_texture_rect(BADGE,Rect2(582,115+14*(1-settle),116,116),false)
		draw_string(FONT,Vector2(0,380), "RECANTO SPORTS", HORIZONTAL_ALIGNMENT_CENTER,1280,116,CREAM)
		for i in 3:
			var x := 555+i*85.0
			_ball(i,Vector2(x,474-absf(sin(minf(phase*2,1)*PI))*18),23)
		return
	var art: Texture2D = ART[sport]
	var crop_size := Vector2(art.get_height()*1.13,art.get_height()) * (1.0-0.055*phase)
	crop_size.x = minf(crop_size.x,art.get_width())
	var origin := (art.get_size()-crop_size)*Vector2(0.56+0.1*phase,0.48)
	draw_texture_rect_region(art,Rect2(465,0,815,720),Rect2(origin,crop_size))
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(660,0),Vector2(498,720),Vector2(0,720)]),COLORS[sport])
	draw_line(Vector2(654,0),Vector2(492,720),INK,9,true)
	draw_string(FONT,Vector2(54,158),NAMES[sport],HORIZONTAL_ALIGNMENT_LEFT,-1,100,INK)
	var u := clampf((phase-0.07)/0.79,0,1)
	var x := lerpf(82,453,u)
	var y := 0.0
	match sport:
		0:
			# Two dribbles, then an arc into the hoop.
			if u < 0.5:
				y = 486 - 110*absf(cos(u*TAU*2))
			else:
				var v := (u-0.5)*2
				y = lerpf(376,324,v)-148*sin(PI*v)
			draw_line(Vector2(503,240),Vector2(503,337),INK,8,true)
			draw_line(Vector2(410,345),Vector2(502,345),INK,8,true)
			for j in 4:
				draw_line(Vector2(414+j*24,350),Vector2(428+j*15,392),CREAM,3,true)
		1,2:
			var net_height := 368 if sport == 1 else 318
			draw_line(Vector2(273,net_height),Vector2(273,518),INK,8,true)
			draw_line(Vector2(279,net_height+4),Vector2(295,net_height+12),CREAM,5,true)
			# A tennis return clears the tape; the volleyball set rises into a spike.
			if sport == 1:
				y = lerpf(436,483,u)-176*sin(PI*u)
			elif u < 0.5:
				y = 446-212*sin(u*PI)
			else:
				y = lerpf(234,480,(u-0.5)*2)
	draw_line(Vector2(48,522),Vector2(495,522),INK,4,true)
	_ball(sport,Vector2(x,y),24)
	for j in 3:
		draw_rect(Rect2(55+j*50,644,38,6),INK if j == sport else Color(1,1,1,0.55))
	if phase > 0.92:
		var edge := smoothstep(0.92,1,phase)*1500
		draw_colored_polygon(PackedVector2Array([Vector2(-220,0),Vector2(edge,0),Vector2(edge-180,720),Vector2(-220,720)]),INK)

func _ball(sport: int, center: Vector2, radius: float) -> void:
	var fills := [Color("#ffab49"),Color("#e6ef65"),CREAM]
	draw_circle(center,radius+2,INK,true,-1,true)
	draw_circle(center,radius,fills[sport],true,-1,true)
	var twist := time*3
	if sport == 0:
		var axis := Vector2.from_angle(twist)*radius
		draw_line(center-axis,center+axis,INK,3,true)
		draw_line(center-axis.orthogonal(),center+axis.orthogonal(),INK,3,true)
	else:
		var count := 2 if sport == 1 else 3
		for j in count:
			var pts := PackedVector2Array()
			for k in 17:
				var u := k/16.0
				var p := Vector2(lerpf(-0.68,0.68,u),0.71-0.47*sin(PI*u))
				pts.append(center+p.rotated(twist+j*TAU/count)*radius)
			draw_polyline(pts,Color.WHITE if sport == 1 else Color("#36789b"),3 if sport == 1 else 5,true)
