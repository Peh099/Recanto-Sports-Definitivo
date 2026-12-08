extends RefCounted
## The golf courses of Recanto Sports (game/golf/golfe.gd), original:
## "Morro do Recanto" (9 holes on a hill above the city) and "Orla do
## Recanto" (6 holes by the sea, with a long par 6 around a corner) and "Centro
## do Recanto" (downtown: a par 5 turning at a crossroads, cars on the
## avenue, a big tree in the corner, towers all around). Each hole
## is data — the path of its fairway (tee first, the pin last), widths, the
## green and its slope, bunkers, lakes, heights along the path and its
## obstacles — and these functions turn it into the ground the ball plays on
## (height, normal, lie, obstacles) and the meshes the player sees.
##
## Coordinates of a hole: meters, x to the right of the tee, z forward is
## negative (Vector2(x, z) in the data), y up. The ground query is the
## Callable bola_golfe.gd expects: {h, n, lie} with lie "tee" | "fairway" |
## "rough" | "bunker" | "lama" | "green" | "agua" | "mato" (past the rough,
## inside the drawn ground: playable, hard) | "duna" (the same by the sea:
## soft sand) | "calcada" (the same on a city hole) | "fora" (past the drawn ground: out of bounds), plus, where an
## obstacle stands: "solid" {c, r, top} (trees and rocks: the ball bounces
## off), "push" Vector3 (a boost strip: the rolling ball speeds up along its
## arrow) and "ring" {low, high, push} (a wind arch: the ball flying through
## is pushed).
##
## Obstacles of a hole (all optional): rocks [[Vector2, radius, height]],
## trees [[Vector2, size]] (anywhere, the fairway included; the trees lining
## the hole are solid too), pads [[Vector2 centre, Vector2 direction, length,
## width]], rings [[Vector2 centre, height above ground, Vector2 direction,
## radius]], mud [[Vector2, radius]], mounds [[Vector2, radius, height]]
## (smooth humps of the ground) and movers [[Vector2 a, Vector2 b, kind]]:
## things that pass across the hole, back and forth from a to b, solid for
## the ball where they are at the course clock (MOVERS: "carrinho" a golf
## cart, "capivara", "bicicleta", "carro" a car driving one way, again and
## again; an optional 4th value starts it that many m along); the ball they
## hit takes their speed.
##
## A city hole ("city": true) has a street "road" [Vector2 a, Vector2 b,
## half width] (asphalt, flat, crossing the hole and running on past it),
## buildings instead of trees past its rough (solid, see blocks()) and
## "buildings" [[Vector2 centre, Vector2 size, height]] placed first.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const TERRAIN_SHADER := preload("res://game/golf/spatial_env_golf_terrain.gdshader")
const WATER_SHADER := preload("res://game/golf/spatial_env_golf_water.gdshader")
const LAVA_SHADER := preload("res://game/golf/spatial_env_golf_lava.gdshader")
const GRASS_SHADER := preload("res://game/golf/spatial_env_golf_grass.gdshader")
## The land around each hole (city, coast, mountains, sky).
const SCENERY := preload("res://game/golf/cenario_golfe.gd")
## Mesh cell (m) and how far the ground is drawn past the rough.
const CELL := 2.0
const MARGIN := 40.0
const TEE_RADIUS := 4.5
## Width of the fringe drawn around a green (m, looks only).
const FRINGE := 1.8
## Spacing of the trees lining a hole (m) and of the hedges along the
## rough's edge.
const TREE_STEP := 15.0
const STAKE_STEP := 12.0
## A hedge piece: its length along the edge (m), its top over the ground
## (m: a rolling or low ball meets it, a flying one passes) and the posts
## that make it solid for the ball.
const HEDGE_LENGTH := STAKE_STEP * 0.95
const HEDGE_TOP := 0.8
const HEDGE_POSTS := 8
## Size of the obstacle lookup cells (m).
const GRID := 8.0
const PAD_PUSH_DEFAULT := 7.0
const RING_PUSH_DEFAULT := 55.0
## The things that pass: radius and height (m, solid for the ball), speed
## (m/s) and whether a paved track is drawn under them.
const COURSE_PROPS := {
	"fardos": {"r": 1.45, "top": 1.35, "rebound": 0.22},
	"barris": {"r": 1.15, "top": 1.65, "rebound": 0.52},
	"rebatedor": {"r": 1.25, "top": 0.9, "rebound": 0.95},
}
const MOVERS := {
	"cortador": {"r": 1.35, "top": 1.35, "speed": 2.8, "track": false},
	"varredeira": {"r": 1.25, "top": 1.65, "speed": 3.6, "track": false},
	"carrinho": {"r": 1.5, "top": 1.9, "speed": 4.5, "track": true},
	"capivara": {"r": 0.85, "top": 0.95, "speed": 1.55, "track": false},
	"caramelo": {"r": 0.75, "top": 0.85, "speed": 1.95, "track": false},
	"tatu": {"r": 0.72, "top": 0.65, "speed": 2.0, "track": false},
	"bicicleta": {"r": 0.9, "top": 1.7, "speed": 6.0, "track": true},
	"carro": {"r": 2.3, "top": 1.6, "speed": 9.0, "track": false, "loop": true},
}
## Height (m) of the rolling swells of the ground, everywhere but the tee,
## the green and around the water.
const SWELL := 2.0
## The swells grow this much more out in the rough (and past it), and past
## the rough little hummocks of HUMMOCK m roll the mato: the ground reads
## as rougher the farther from the fairway.
const ROUGH_SWELL := 0.6
const HUMMOCK := 0.9
## Bunkers: how deep the sand sits and how high its lip.
const BUNKER_DEPTH := 0.7
const BUNKER_LIP := 0.25
## Width (m) of the blend from the swells around into a green or a tee box
## (narrower and the bigger swells make a step).
const GREEN_BLEND := 8.0

const MORRO := [
	{
		"name": "Mirante", "par": 3,
		"path": [Vector2(0, 0), Vector2(-10, -70), Vector2(6, -146)], "heights": [8.0, 0.0],
		"fairway_half": 11.0, "fairway_from": 0.62, "corridor_half": 34.0,
		"green_radius": 13.0, "green_slope": Vector2(0.035, 0.02),
		"bunkers": [[Vector2(-14, -138), 5.0], [Vector2(15, -152), 4.5]],
		"lakes": [[Vector2(2, -80), Vector2(26, 17)]],
		"rocks": [[Vector2(-27, -110), 1.6, 1.8]],
		"mounds": [[Vector2(-20, -124), 9.0, 1.6], [Vector2(26, -132), 8.0, 1.2]],
		"movers": [[Vector2(-40, -106), Vector2(40, -110), "capivara"]],
	},
	{
		"name": "Ladeira", "par": 4,
		"path": [Vector2(0, 0), Vector2(14, -90), Vector2(0, -178), Vector2(-56, -282)], "heights": [4.0, 0.0, 3.5],
		"fairway_half": 14.0, "fairway_from": 0.18, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(-0.03, 0.03),
		"bunkers": [[Vector2(15, -182), 7.0], [Vector2(-64, -266), 5.0], [Vector2(-42, -293), 4.0]],
		"lakes": [],
		"trees": [[Vector2(30, -200), 1.2], [Vector2(-22, -150), 1.0], [Vector2(-18, -214), 1.2]],
		"pads": [[Vector2(8, -122), Vector2(-0.16, -0.99), 18.0, 6.0]],
		"mounds": [[Vector2(-4, -58), 12.0, 1.8], [Vector2(22, -150), 10.0, 1.5]],
		"movers": [[Vector2(-48, -42), Vector2(58, -52), "carrinho"]],
	},
	{
		"name": "Terraços", "par": 5,
		"path": [Vector2(0, 0), Vector2(-12, -96), Vector2(22, -192), Vector2(8, -262), Vector2(-8, -338), Vector2(10, -440)], "heights": [10.0, 6.0, 2.5, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.12, "corridor_half": 42.0,
		"green_radius": 15.0, "green_slope": Vector2(0.02, -0.04),
		"bunkers": [[Vector2(-12, -206), 6.0], [Vector2(20, -426), 5.0], [Vector2(-8, -455), 4.0]],
		"lakes": [[Vector2(36, -296), Vector2(17, 40)]],
		"rings": [[Vector2(8, -266), 7.0, Vector2(-0.2, -1), 6.0]],
		"mud": [[Vector2(-30, -120), 5.0]],
		"trees": [[Vector2(4, -146), 1.2], [Vector2(-10, -390), 1.0]],
		"mounds": [[Vector2(-20, -60), 11.0, 1.8], [Vector2(26, -222), 10.0, 1.4]],
		"movers": [[Vector2(-58, -310), Vector2(46, -324), "carrinho"]],
	},
	{
		"name": "Varanda", "par": 4,
		"path": [Vector2(0, 0), Vector2(-16, -80), Vector2(10, -150), Vector2(16, -228), Vector2(42, -296)], "heights": [6.0, 2.0, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.2, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(-0.025, -0.02),
		"bunkers": [[Vector2(-6, -160), 6.0], [Vector2(30, -288), 4.5], [Vector2(54, -305), 4.0]],
		"lakes": [],
		"rocks": [[Vector2(28, -140), 2.0, 2.2], [Vector2(-8, -230), 1.6, 1.6]],
		"trees": [[Vector2(-4, -116), 1.2]],
		"mounds": [[Vector2(-30, -60), 10.0, 1.6], [Vector2(34, -200), 11.0, 2.0]],
		"movers": [[Vector2(-26, -246), Vector2(58, -256), "capivara"], [Vector2(-56, -32), Vector2(40, -44), "carrinho"]],
	},
	{
		"name": "Caixa d'Água", "par": 3,
		"path": [Vector2(0, 0), Vector2(14, -86), Vector2(-8, -172)], "heights": [2.0, 6.0],
		"fairway_half": 12.0, "fairway_from": 0.55, "corridor_half": 32.0,
		"green_radius": 12.0, "green_slope": Vector2(0.02, 0.03),
		"bunkers": [[Vector2(-20, -168), 4.5], [Vector2(4, -184), 4.5], [Vector2(-14, -150), 4.0]],
		"lakes": [],
		"trees": [[Vector2(18, -124), 1.1], [Vector2(2, -112), 1.0]],
		"mounds": [[Vector2(-18, -96), 9.0, 1.4]],
		"movers": [[Vector2(-42, -46), Vector2(48, -54), "carrinho"]],
	},
	{
		"name": "Beco", "par": 4,
		"path": [Vector2(0, 0), Vector2(14, -100), Vector2(0, -196), Vector2(-28, -252), Vector2(-70, -320)], "heights": [5.0, 1.0, 2.0],
		"fairway_half": 14.0, "fairway_from": 0.16, "corridor_half": 40.0,
		"green_radius": 13.0, "green_slope": Vector2(0.03, 0.015),
		"bunkers": [[Vector2(16, -206), 6.0], [Vector2(-80, -308), 4.5]],
		"lakes": [[Vector2(-42, -214), Vector2(16, 13)]],
		"mud": [[Vector2(26, -160), 5.0]],
		"pads": [[Vector2(-38, -268), Vector2(-0.52, -0.85), 16.0, 6.0]],
		"rocks": [[Vector2(8, -128), 1.8, 2.0]],
		"mounds": [[Vector2(-14, -70), 10.0, 1.6]],
		"movers": [[Vector2(-44, -140), Vector2(58, -152), "carrinho"]],
	},
	{
		"name": "Laje", "par": 5,
		"path": [Vector2(0, 0), Vector2(12, -90), Vector2(-20, -196), Vector2(-4, -278), Vector2(20, -360), Vector2(0, -476)], "heights": [12.0, 7.0, 4.0, 1.0],
		"fairway_half": 14.0, "fairway_from": 0.1, "corridor_half": 42.0,
		"green_radius": 15.0, "green_slope": Vector2(-0.02, 0.035),
		"bunkers": [[Vector2(-36, -212), 6.0], [Vector2(36, -350), 6.0], [Vector2(-14, -464), 4.5], [Vector2(12, -486), 4.0]],
		"lakes": [],
		"rocks": [[Vector2(-6, -284), 2.4, 2.6], [Vector2(-34, -150), 1.8, 1.8]],
		"pads": [[Vector2(10, -316), Vector2(0.28, -0.96), 20.0, 6.0]],
		"trees": [[Vector2(2, -140), 1.2], [Vector2(12, -410), 1.1]],
		"mounds": [[Vector2(-30, -232), 11.0, 1.8], [Vector2(30, -70), 10.0, 1.5]],
		"movers": [[Vector2(-38, -432), Vector2(48, -428), "capivara"], [Vector2(-60, -50), Vector2(50, -60), "carrinho"]],
	},
	{
		"name": "Ribanceira", "par": 3,
		"path": [Vector2(0, 0), Vector2(-8, -58), Vector2(6, -118)], "heights": [9.0, 0.0],
		"fairway_half": 10.0, "fairway_from": 0.78, "corridor_half": 30.0,
		"green_radius": 12.0, "green_slope": Vector2(-0.03, 0.025),
		"bunkers": [[Vector2(-6, -126), 4.0], [Vector2(18, -112), 4.0]],
		"lakes": [[Vector2(3, -60), Vector2(18, 22)]],
		"mounds": [[Vector2(24, -100), 8.0, 1.4]],
		"movers": [[Vector2(-36, -90), Vector2(36, -93), "capivara"]],
	},
	{
		"name": "Volta pra Casa", "par": 4,
		"path": [Vector2(0, 0), Vector2(8, -80), Vector2(-30, -176), Vector2(-34, -262), Vector2(-10, -350)], "heights": [4.0, 2.0, 0.0],
		"fairway_half": 14.0, "fairway_from": 0.16, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(0.025, -0.03),
		"bunkers": [[Vector2(-46, -186), 6.0], [Vector2(0, -340), 4.5], [Vector2(-22, -362), 4.5]],
		"lakes": [[Vector2(14, -252), Vector2(14, 30)]],
		"trees": [[Vector2(-6, -112), 1.2], [Vector2(-40, -230), 1.0]],
		"rings": [[Vector2(-30, -280), 6.0, Vector2(0.25, -1), 5.5]],
		"mounds": [[Vector2(-26, -60), 10.0, 1.6]],
		"movers": [[Vector2(-76, -200), Vector2(20, -212), "carrinho"]],
	},
]

const ORLA := [
	{
		"name": "Quiosque", "par": 4,
		"path": [Vector2(0, 0), Vector2(-12, -78), Vector2(0, -150), Vector2(14, -222), Vector2(30, -300)], "heights": [2.0, 1.0, 1.5],
		"fairway_half": 14.0, "fairway_from": 0.18, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(0.025, 0.02),
		"bunkers": [[Vector2(-14, -160), 6.0], [Vector2(42, -292), 4.5], [Vector2(18, -310), 4.0]],
		"lakes": [[Vector2(110, -170), Vector2(60, 190)]],
		"trees": [[Vector2(-24, -90), 1.1], [Vector2(26, -60), 1.0]],
		"pads": [[Vector2(-4, -110), Vector2(0.16, -0.99), 18.0, 6.0]],
		"rocks": [[Vector2(10, -200), 1.8, 1.8]],
		"mounds": [[Vector2(-28, -150), 10.0, 1.4]],
		"movers": [[Vector2(-44, -186), Vector2(46, -196), "bicicleta"]],
	},
	{
		"name": "Duna", "par": 3,
		"path": [Vector2(0, 0), Vector2(-12, -78), Vector2(10, -160)], "heights": [6.0, 1.0],
		"fairway_half": 11.0, "fairway_from": 0.6, "corridor_half": 32.0,
		"green_radius": 12.0, "green_slope": Vector2(-0.02, 0.03),
		"bunkers": [[Vector2(-6, -100), 7.0], [Vector2(16, -92), 6.0], [Vector2(-4, -168), 4.5], [Vector2(24, -158), 4.5]],
		"lakes": [[Vector2(-90, -80), Vector2(45, 120)]],
		"rocks": [[Vector2(-20, -130), 1.6, 1.6]],
		"mounds": [[Vector2(-4, -44), 10.0, 2.0], [Vector2(26, -120), 9.0, 1.6]],
		"movers": [[Vector2(-40, -60), Vector2(40, -66), "capivara"]],
	},
	{
		"name": "Píer", "par": 4,
		"path": [Vector2(0, 0), Vector2(-12, -50), Vector2(0, -96), Vector2(-20, -270)], "heights": [3.0, 1.5, 2.0],
		"fairway_half": 13.0, "fairway_from": 0.12, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(0.03, -0.02),
		"bunkers": [[Vector2(-34, -262), 4.5], [Vector2(-6, -280), 4.0]],
		"lakes": [[Vector2(-8, -158), Vector2(34, 24)]],
		"rings": [[Vector2(-7, -150), 8.0, Vector2(-0.1, -1), 6.5]],
		"mud": [[Vector2(22, -104), 5.0]],
		"trees": [[Vector2(-4, -78), 1.1]],
		"mounds": [[Vector2(14, -40), 9.0, 1.4]],
		"movers": [[Vector2(-48, -200), Vector2(36, -210), "bicicleta"]],
	},
	{
		# The long L: up the beach, a sharp left at the rocks, then home along
		# the sea. Cutting the corner is out of bounds; the pads reward the
		# second leg.
		"name": "Esquina", "par": 6,
		"path": [Vector2(0, 0), Vector2(0, -380), Vector2(-250, -380)], "heights": [3.0, 2.0, 0.5],
		"fairway_half": 15.0, "fairway_from": 0.08, "corridor_half": 40.0,
		"green_radius": 15.0, "green_slope": Vector2(0.03, 0.025),
		"bunkers": [[Vector2(18, -300), 6.0], [Vector2(-16, -396), 6.5], [Vector2(-238, -364), 4.5], [Vector2(-262, -396), 4.5]],
		"lakes": [[Vector2(-130, -450), Vector2(150, 30)]],
		"rocks": [[Vector2(-30, -350), 2.6, 3.0], [Vector2(-22, -330), 2.0, 2.4], [Vector2(28, -400), 2.2, 2.4]],
		"trees": [[Vector2(-28, -250), 1.2], [Vector2(-30, -290), 1.1], [Vector2(-60, -352), 1.2]],
		"pads": [[Vector2(-120, -380), Vector2(-1, 0), 22.0, 7.0]],
		"mud": [[Vector2(24, -200), 5.5], [Vector2(-170, -356), 5.0]],
		"mounds": [[Vector2(-20, -130), 12.0, 1.8], [Vector2(16, -240), 10.0, 1.6], [Vector2(-200, -404), 10.0, 1.4]],
		"movers": [[Vector2(-46, -150), Vector2(46, -160), "carrinho"], [Vector2(-150, -334), Vector2(-156, -414), "bicicleta"]],
	},
	{
		"name": "Coqueiral", "par": 4,
		"path": [Vector2(0, 0), Vector2(10, -78), Vector2(-20, -168), Vector2(-12, -250), Vector2(10, -326)], "heights": [2.0, 1.0, 1.5],
		"fairway_half": 13.0, "fairway_from": 0.16, "corridor_half": 38.0,
		"green_radius": 13.0, "green_slope": Vector2(-0.025, -0.02),
		"bunkers": [[Vector2(-34, -180), 5.5], [Vector2(22, -322), 4.5]],
		"lakes": [],
		"trees": [[Vector2(-4, -150), 1.2], [Vector2(-30, -120), 1.0], [Vector2(-8, -236), 1.1], [Vector2(18, -272), 1.0], [Vector2(4, -60), 1.0]],
		"mud": [[Vector2(-40, -230), 5.0]],
		"mounds": [[Vector2(-26, -40), 10.0, 1.4]],
		"movers": [[Vector2(-58, -194), Vector2(30, -206), "bicicleta"]],
	},
	{
		"name": "Pôr do Sol", "par": 5,
		"path": [Vector2(0, 0), Vector2(-8, -96), Vector2(28, -196), Vector2(24, -288), Vector2(0, -374), Vector2(20, -462)], "heights": [4.0, 2.0, 1.0, 0.5],
		"fairway_half": 14.0, "fairway_from": 0.1, "corridor_half": 40.0,
		"green_radius": 14.0, "green_slope": Vector2(0.02, 0.03),
		"bunkers": [[Vector2(48, -210), 6.0], [Vector2(8, -452), 4.5], [Vector2(34, -470), 4.0]],
		"lakes": [[Vector2(-90, -260), Vector2(50, 230)]],
		"rocks": [[Vector2(14, -334), 2.0, 2.0]],
		"pads": [[Vector2(26, -250), Vector2(-0.04, -1.0), 20.0, 6.0]],
		"rings": [[Vector2(8, -414), 7.0, Vector2(0.22, -1), 6.0]],
		"trees": [[Vector2(10, -150), 1.1]],
		"mounds": [[Vector2(-30, -70), 10.0, 1.4], [Vector2(48, -280), 10.0, 1.6]],
		"movers": [[Vector2(-40, -128), Vector2(58, -142), "carrinho"]],
	},
]

const CENTRO := [
	{
		# From the tee up a street to the crossroads, right along the avenue
		# (cars both ways), then up past the big tree to the green. Cutting
		# the corners means flying over the buildings (or landing on the rooftop).
		"name": "Cruzamento", "par": 5, "city": true,
		"path": [Vector2(0, 0), Vector2(0, -165), Vector2(205, -165), Vector2(205, -305)], "heights": [1.0, 0.0, 0.5],
		"fairway_half": 12.0, "fairway_from": 0.1, "corridor_half": 24.0,
		"green_radius": 13.0, "green_slope": Vector2(0.025, 0.02),
		"bunkers": [[Vector2(220, -292), 4.5], [Vector2(188, -316), 4.0]],
		"lakes": [],
		"trees": [[Vector2(194, -198), 3.2]],
		"road": [Vector2(-480, -165), Vector2(540, -165), 8.5],
		"buildings": [[Vector2(-92, -238), Vector2(24, 30), 74.0]],
		"mounds": [[Vector2(-6, -68), 9.0, 1.4], [Vector2(8, -112), 7.0, 1.0], [Vector2(216, -242), 8.0, 1.2]],
		"movers": [
			[Vector2(540, -161.5), Vector2(-480, -161.5), "carro", 0.0],
			[Vector2(540, -161.5), Vector2(-480, -161.5), "carro", 200.0],
			[Vector2(540, -161.5), Vector2(-480, -161.5), "carro", 410.0],
			[Vector2(540, -161.5), Vector2(-480, -161.5), "carro", 620.0],
			[Vector2(540, -161.5), Vector2(-480, -161.5), "carro", 830.0],
			[Vector2(-480, -168.5), Vector2(540, -168.5), "carro", 95.0],
			[Vector2(-480, -168.5), Vector2(540, -168.5), "carro", 300.0],
			[Vector2(-480, -168.5), Vector2(540, -168.5), "carro", 510.0],
			[Vector2(-480, -168.5), Vector2(540, -168.5), "carro", 720.0],
			[Vector2(-480, -168.5), Vector2(540, -168.5), "carro", 920.0],
		],
	},
	{
		# Urban park corridor curving gracefully past glass towers, crossing a
		# busy avenue and passing a reflecting pool to a bunker-guarded plaza green.
		"name": "Praça Central", "par": 4, "city": true,
		"path": [Vector2(0, 0), Vector2(-34, -145), Vector2(14, -295)], "heights": [2.5, 0.5, 1.5],
		"fairway_half": 13.0, "fairway_from": 0.14, "corridor_half": 26.0,
		"green_radius": 13.5, "green_slope": Vector2(0.025, -0.02),
		"bunkers": [[Vector2(-4, -282), 5.0], [Vector2(30, -302), 4.5]],
		"lakes": [[Vector2(18, -210), Vector2(13, 22)]],
		"trees": [[Vector2(-26, -72), 2.0], [Vector2(2, -168), 2.2], [Vector2(-18, -236), 2.1]],
		"road": [Vector2(-480, -110), Vector2(480, -110), 8.5],
		"buildings": [[Vector2(-82, -195), Vector2(22, 26), 68.0], [Vector2(56, -165), Vector2(24, 24), 56.0]],
		"mounds": [[Vector2(-22, -56), 8.0, 1.1], [Vector2(-8, -182), 7.5, 1.0]],
		"movers": [
			[Vector2(480, -106.5), Vector2(-480, -106.5), "carro", 30.0],
			[Vector2(480, -106.5), Vector2(-480, -106.5), "carro", 270.0],
			[Vector2(480, -106.5), Vector2(-480, -106.5), "carro", 520.0],
			[Vector2(480, -106.5), Vector2(-480, -106.5), "carro", 760.0],
			[Vector2(-480, -113.5), Vector2(480, -113.5), "carro", 120.0],
			[Vector2(-480, -113.5), Vector2(480, -113.5), "carro", 380.0],
			[Vector2(-480, -113.5), Vector2(480, -113.5), "carro", 640.0],
			[Vector2(-480, -113.5), Vector2(480, -113.5), "carro", 880.0],
		],
	},
	{
		# Iconic downtown boulevard: boost down the promenade, dogleg left along
		# the two-way avenue, then turn into a quiet courtyard green.
		"name": "Avenida Paulista", "par": 4, "city": true,
		"path": [Vector2(0, 0), Vector2(0, -165), Vector2(-135, -165), Vector2(-135, -310)], "heights": [1.5, 0.5, 0.5, 1.5],
		"fairway_half": 12.5, "fairway_from": 0.1, "corridor_half": 24.0,
		"green_radius": 13.0, "green_slope": Vector2(-0.025, 0.025),
		"bunkers": [[Vector2(-150, -298), 4.8], [Vector2(-120, -320), 4.5], [Vector2(14, -142), 5.0]],
		"lakes": [],
		"trees": [[Vector2(-120, -210), 2.2], [Vector2(14, -102), 1.9]],
		"pads": [[Vector2(0, -64), Vector2(0, -1), 18.0, 6.5]],
		"road": [Vector2(-520, -165), Vector2(460, -165), 8.5],
		"buildings": [[Vector2(62, -230), Vector2(24, 28), 78.0], [Vector2(-78, -96), Vector2(22, 24), 48.0]],
		"mounds": [[Vector2(-10, -44), 8.0, 1.2], [Vector2(-148, -252), 7.5, 1.1]],
		"movers": [
			[Vector2(460, -161.5), Vector2(-520, -161.5), "carro", 45.0],
			[Vector2(460, -161.5), Vector2(-520, -161.5), "carro", 240.0],
			[Vector2(460, -161.5), Vector2(-520, -161.5), "carro", 455.0],
			[Vector2(460, -161.5), Vector2(-520, -161.5), "carro", 690.0],
			[Vector2(-520, -168.5), Vector2(460, -168.5), "carro", 110.0],
			[Vector2(-520, -168.5), Vector2(460, -168.5), "carro", 340.0],
			[Vector2(-520, -168.5), Vector2(460, -168.5), "carro", 580.0],
			[Vector2(-520, -168.5), Vector2(460, -168.5), "carro", 810.0],
		],
	},
	{
		# Elevated urban ramp curving in an S over a bustling avenue with a wind arch.
		"name": "Viaduto", "par": 4, "city": true,
		"path": [Vector2(0, 0), Vector2(18, -110), Vector2(-24, -230), Vector2(12, -372)], "heights": [6.0, 1.0, 2.0, 1.5],
		"fairway_half": 13.0, "fairway_from": 0.12, "corridor_half": 25.0,
		"green_radius": 13.5, "green_slope": Vector2(0.03, -0.02),
		"bunkers": [[Vector2(-6, -360), 5.0], [Vector2(28, -380), 4.5], [Vector2(-38, -232), 5.5]],
		"lakes": [[Vector2(-30, -300), Vector2(14, 22)]],
		"rings": [[Vector2(6, -145), 8.5, Vector2(-0.24, -0.97), 7.0]],
		"trees": [[Vector2(-12, -80), 2.0], [Vector2(24, -278), 2.2]],
		"road": [Vector2(-480, -145), Vector2(480, -145), 8.5],
		"buildings": [[Vector2(66, -210), Vector2(24, 28), 72.0], [Vector2(-78, -195), Vector2(22, 24), 62.0]],
		"mounds": [[Vector2(10, -56), 9.0, 1.3], [Vector2(-14, -195), 8.5, 1.2], [Vector2(22, -322), 8.0, 1.1]],
		"movers": [
			[Vector2(480, -141.5), Vector2(-480, -141.5), "carro", 20.0],
			[Vector2(480, -141.5), Vector2(-480, -141.5), "carro", 250.0],
			[Vector2(480, -141.5), Vector2(-480, -141.5), "carro", 490.0],
			[Vector2(480, -141.5), Vector2(-480, -141.5), "carro", 730.0],
			[Vector2(-480, -148.5), Vector2(480, -148.5), "carro", 130.0],
			[Vector2(-480, -148.5), Vector2(480, -148.5), "carro", 370.0],
			[Vector2(-480, -148.5), Vector2(480, -148.5), "carro", 610.0],
			[Vector2(-480, -148.5), Vector2(480, -148.5), "carro", 850.0],
		],
	},
	{
		# Long downtown pedestrian promenade zigzagging across the avenue into a boost canyon.
		"name": "Calçadão", "par": 5, "city": true,
		"path": [Vector2(0, 0), Vector2(-8, -140), Vector2(165, -140), Vector2(165, -315)], "heights": [1.0, 0.0, 1.0, 2.0],
		"fairway_half": 13.0, "fairway_from": 0.1, "corridor_half": 24.0,
		"green_radius": 14.0, "green_slope": Vector2(-0.02, -0.03),
		"bunkers": [[Vector2(182, -302), 5.0], [Vector2(148, -326), 4.5], [Vector2(82, -122), 5.0]],
		"lakes": [[Vector2(138, -264), Vector2(12, 20)]],
		"pads": [[Vector2(165, -220), Vector2(0, -1), 22.0, 6.5]],
		"trees": [[Vector2(14, -76), 2.1], [Vector2(180, -196), 2.3]],
		"road": [Vector2(-460, -140), Vector2(540, -140), 8.5],
		"buildings": [[Vector2(82, -210), Vector2(26, 26), 80.0], [Vector2(-68, -215), Vector2(22, 28), 64.0]],
		"mounds": [[Vector2(-14, -64), 8.5, 1.2], [Vector2(174, -268), 8.0, 1.2]],
		"movers": [
			[Vector2(540, -136.5), Vector2(-460, -136.5), "carro", 10.0],
			[Vector2(540, -136.5), Vector2(-460, -136.5), "carro", 230.0],
			[Vector2(540, -136.5), Vector2(-460, -136.5), "carro", 470.0],
			[Vector2(540, -136.5), Vector2(-460, -136.5), "carro", 710.0],
			[Vector2(-460, -143.5), Vector2(540, -143.5), "carro", 105.0],
			[Vector2(-460, -143.5), Vector2(540, -143.5), "carro", 345.0],
			[Vector2(-460, -143.5), Vector2(540, -143.5), "carro", 590.0],
			[Vector2(-460, -143.5), Vector2(540, -143.5), "carro", 830.0],
		],
	},
	{
		# Grand skyline finale: elevated terrace tee down a skyscraper canyon,
		# across traffic, through a wind arch and boost strip past twin reflecting pools.
		"name": "Arranha-Céus", "par": 5, "city": true,
		"path": [Vector2(0, 0), Vector2(0, -155), Vector2(-115, -230), Vector2(-115, -438)], "heights": [8.0, 2.0, 0.5, 2.0],
		"fairway_half": 13.5, "fairway_from": 0.1, "corridor_half": 25.0,
		"green_radius": 14.5, "green_slope": Vector2(0.025, 0.03),
		"bunkers": [[Vector2(-132, -424), 5.0], [Vector2(-98, -448), 4.5], [Vector2(-16, -130), 5.0]],
		"lakes": [[Vector2(-144, -366), Vector2(13, 24)], [Vector2(-86, -366), Vector2(13, 24)]],
		"rings": [[Vector2(-56, -192), 8.0, Vector2(-0.84, -0.54), 7.5]],
		"pads": [[Vector2(-115, -318), Vector2(0, -1), 24.0, 7.0]],
		"trees": [[Vector2(14, -84), 2.1], [Vector2(-130, -274), 2.2], [Vector2(-98, -280), 2.0]],
		"road": [Vector2(-520, -155), Vector2(460, -155), 8.5],
		"buildings": [[Vector2(-56, -86), Vector2(24, 28), 86.0], [Vector2(56, -236), Vector2(26, 26), 82.0]],
		"mounds": [[Vector2(-10, -68), 9.0, 1.3], [Vector2(-124, -270), 8.5, 1.2]],
		"movers": [
			[Vector2(460, -151.5), Vector2(-520, -151.5), "carro", 15.0],
			[Vector2(460, -151.5), Vector2(-520, -151.5), "carro", 235.0],
			[Vector2(460, -151.5), Vector2(-520, -151.5), "carro", 460.0],
			[Vector2(460, -151.5), Vector2(-520, -151.5), "carro", 695.0],
			[Vector2(-520, -158.5), Vector2(460, -158.5), "carro", 125.0],
			[Vector2(-520, -158.5), Vector2(460, -158.5), "carro", 360.0],
			[Vector2(-520, -158.5), Vector2(460, -158.5), "carro", 600.0],
			[Vector2(-520, -158.5), Vector2(460, -158.5), "carro", 845.0],
		],
	},
]

## Vulcão do Recanto: 6 dramatic volcanic caldera holes with glowing molten lava pools,
## obsidian cliffs, volcanic sinkhole pits, boost strips and roaming animals.
const VULCAO := [
	{
		"name": "Cratera", "par": 4,
		"path": [Vector2(0, 0), Vector2(-24, -108), Vector2(18, -222)], "heights": [7.0, 2.5, 4.0],
		"fairway_half": 15.0, "fairway_from": 0.14, "corridor_half": 46.0,
		"green_radius": 14.0, "green_slope": Vector2(0.03, -0.02),
		"bunkers": [[Vector2(2, -210), 5.0], [Vector2(34, -228), 4.5]],
		"lakes": [],
		"lava": [[Vector2(22, -110), Vector2(16, 28)], [Vector2(-48, -162), Vector2(18, 26)]],
		"pits": [[Vector2(-24, -155), 5.5]],
		"rocks": [[Vector2(-4, -84), 2.2, 2.5], [Vector2(10, -168), 2.0, 2.2]],
		"pads": [[Vector2(-18, -72), Vector2(-0.18, -0.98), 20.0, 6.5]],
		"mounds": [[Vector2(-32, -60), 11.0, 2.0], [Vector2(26, -172), 10.0, 1.8]],
		"movers": [[Vector2(-50, -134), Vector2(46, -142), "capivara"]],
	},
	{
		"name": "Rio de Magma", "par": 4,
		"path": [Vector2(0, 0), Vector2(28, -112), Vector2(-18, -240)], "heights": [5.0, 1.5, 3.0],
		"fairway_half": 15.0, "fairway_from": 0.12, "corridor_half": 46.0,
		"green_radius": 14.0, "green_slope": Vector2(-0.025, 0.03),
		"bunkers": [[Vector2(-34, -230), 5.0], [Vector2(-4, -250), 4.5]],
		"lakes": [],
		"lava": [[Vector2(-12, -124), Vector2(18, 32)], [Vector2(38, -190), Vector2(20, 32)]],
		"pits": [[Vector2(18, -165), 6.0], [Vector2(-32, -78), 5.0]],
		"rings": [[Vector2(12, -138), 7.5, Vector2(-0.32, -0.95), 7.0]],
		"rocks": [[Vector2(-6, -180), 2.4, 2.6], [Vector2(32, -74), 2.0, 2.4]],
		"mounds": [[Vector2(-22, -52), 10.0, 1.8], [Vector2(16, -210), 10.0, 1.6]],
		"movers": [[Vector2(-46, -86), Vector2(54, -92), "caramelo"]],
	},
	{
		"name": "Obsidiana", "par": 5,
		"path": [Vector2(0, 0), Vector2(-18, -104), Vector2(36, -214), Vector2(8, -342)], "heights": [9.0, 4.0, 2.0, 4.5],
		"fairway_half": 15.5, "fairway_from": 0.1, "corridor_half": 48.0,
		"green_radius": 15.0, "green_slope": Vector2(0.025, 0.025),
		"bunkers": [[Vector2(-10, -330), 5.5], [Vector2(26, -352), 5.0]],
		"lakes": [],
		"lava": [[Vector2(28, -102), Vector2(22, 34)], [Vector2(-24, -242), Vector2(22, 36)]],
		"pits": [[Vector2(-14, -174), 6.0], [Vector2(42, -278), 6.0]],
		"pads": [[Vector2(28, -254), Vector2(-0.22, -0.97), 22.0, 7.0]],
		"rocks": [[Vector2(-14, -148), 2.6, 3.0], [Vector2(28, -172), 2.2, 2.6]],
		"mounds": [[Vector2(-28, -58), 11.0, 2.0], [Vector2(48, -188), 11.0, 2.2]],
		"movers": [[Vector2(-48, -296), Vector2(52, -304), "capivara"]],
	},
	{
		"name": "Ponte de Basalto", "par": 4,
		"path": [Vector2(0, 0), Vector2(24, -96), Vector2(24, -196), Vector2(-22, -272)], "heights": [4.0, 2.0, 2.5, 5.0],
		"fairway_half": 14.0, "fairway_from": 0.14, "corridor_half": 44.0,
		"green_radius": 13.5, "green_slope": Vector2(-0.03, -0.02),
		"bunkers": [[Vector2(-38, -264), 5.0], [Vector2(-8, -284), 4.5]],
		"lakes": [],
		"lava": [[Vector2(-24, -148), Vector2(24, 42)], [Vector2(70, -148), Vector2(24, 42)]],
		"pits": [[Vector2(-18, -214), 5.5]],
		"pads": [[Vector2(24, -144), Vector2(0, -1), 22.0, 6.5]],
		"rocks": [[Vector2(-6, -78), 2.0, 2.2], [Vector2(40, -214), 2.4, 2.8]],
		"mounds": [[Vector2(-16, -42), 9.0, 1.6]],
		"movers": [[Vector2(-44, -66), Vector2(52, -74), "tatu"]],
	},
	{
		"name": "Caldeira", "par": 5,
		"path": [Vector2(0, 0), Vector2(-30, -110), Vector2(-26, -236), Vector2(28, -356)], "heights": [10.0, 5.0, 1.5, 3.0],
		"fairway_half": 15.5, "fairway_from": 0.1, "corridor_half": 48.0,
		"green_radius": 15.0, "green_slope": Vector2(0.02, -0.035),
		"bunkers": [[Vector2(10, -346), 5.5], [Vector2(46, -366), 5.0]],
		"lakes": [],
		"lava": [[Vector2(24, -172), Vector2(24, 44)], [Vector2(-74, -210), Vector2(22, 42)]],
		"pits": [[Vector2(-52, -142), 6.0], [Vector2(-34, -296), 6.0]],
		"rings": [[Vector2(-2, -288), 7.5, Vector2(0.42, -0.91), 7.5]],
		"rocks": [[Vector2(-42, -162), 2.5, 2.8], [Vector2(14, -310), 2.2, 2.4]],
		"mounds": [[Vector2(16, -64), 10.0, 1.8], [Vector2(-44, -278), 11.0, 2.0]],
		"movers": [[Vector2(-64, -196), Vector2(26, -204), "capivara"]],
	},
	{
		"name": "Pico do Vulcão", "par": 5,
		"path": [Vector2(0, 0), Vector2(22, -118), Vector2(-28, -248), Vector2(12, -372)], "heights": [12.0, 6.0, 2.5, 6.5],
		"fairway_half": 15.5, "fairway_from": 0.1, "corridor_half": 48.0,
		"green_radius": 15.0, "green_slope": Vector2(-0.025, 0.03),
		"bunkers": [[Vector2(-6, -360), 5.5], [Vector2(30, -382), 5.0]],
		"lakes": [],
		"lava": [[Vector2(-28, -124), Vector2(22, 34)], [Vector2(26, -242), Vector2(22, 38)], [Vector2(-30, -330), Vector2(18, 28)]],
		"pits": [[Vector2(26, -184), 6.5], [Vector2(-34, -304), 6.0]],
		"pads": [[Vector2(-18, -286), Vector2(0.32, -0.95), 22.0, 7.0]],
		"rings": [[Vector2(10, -166), 8.0, Vector2(-0.36, -0.93), 7.5]],
		"rocks": [[Vector2(36, -152), 2.6, 3.0], [Vector2(-44, -220), 2.4, 2.8]],
		"mounds": [[Vector2(-18, -58), 11.0, 2.0]],
		"movers": [[Vector2(-52, -82), Vector2(54, -90), "caramelo"]],
	},
]

## Ilha do Abismo: 6 dramatic sea-cliff & sinkhole canyon holes surrounded by lethal ocean drops
## and deep chasms, with wind arches, narrow ridges, boost strips and abundant Chaos items.
const ABISMO := [
	{
		"name": "Precipício", "par": 4,
		"path": [Vector2(0, 0), Vector2(24, -108), Vector2(-16, -226)], "heights": [9.0, 5.0, 3.0],
		"fairway_half": 14.5, "fairway_from": 0.14, "corridor_half": 44.0,
		"green_radius": 14.0, "green_slope": Vector2(0.03, 0.02),
		"bunkers": [[Vector2(-32, -216), 5.0], [Vector2(0, -236), 4.5]],
		"lakes": [[Vector2(-48, -118), Vector2(22, 32)], [Vector2(48, -172), Vector2(22, 34)]],
		"pits": [[Vector2(-10, -138), 7.0], [Vector2(28, -184), 6.5]],
		"rings": [[Vector2(8, -142), 7.5, Vector2(-0.30, -0.95), 7.0]],
		"rocks": [[Vector2(-24, -84), 2.2, 2.4], [Vector2(22, -158), 2.0, 2.2]],
		"mounds": [[Vector2(28, -56), 10.0, 1.8]],
		"movers": [[Vector2(-42, -74), Vector2(48, -80), "capivara"]],
	},
	{
		"name": "Ponte Estreita", "par": 4,
		"path": [Vector2(0, 0), Vector2(-18, -110), Vector2(22, -242)], "heights": [7.0, 3.5, 5.5],
		"fairway_half": 13.5, "fairway_from": 0.12, "corridor_half": 42.0,
		"green_radius": 13.5, "green_slope": Vector2(-0.025, -0.025),
		"bunkers": [[Vector2(6, -232), 5.0], [Vector2(38, -250), 4.5]],
		"lakes": [[Vector2(-56, -150), Vector2(22, 34)], [Vector2(54, -120), Vector2(22, 34)]],
		"pits": [[Vector2(18, -112), 7.0], [Vector2(-22, -188), 7.0]],
		"pads": [[Vector2(-8, -146), Vector2(0.28, -0.96), 22.0, 6.5]],
		"rocks": [[Vector2(-28, -68), 2.0, 2.2], [Vector2(32, -186), 2.4, 2.6]],
		"mounds": [[Vector2(16, -54), 9.5, 1.6]],
		"movers": [[Vector2(-40, -172), Vector2(46, -180), "caramelo"]],
	},
	{
		"name": "Fenda", "par": 5,
		"path": [Vector2(0, 0), Vector2(30, -118), Vector2(-24, -234), Vector2(18, -352)], "heights": [11.0, 6.0, 3.0, 5.0],
		"fairway_half": 15.0, "fairway_from": 0.1, "corridor_half": 46.0,
		"green_radius": 15.0, "green_slope": Vector2(0.02, -0.03),
		"bunkers": [[Vector2(0, -342), 5.5], [Vector2(36, -362), 5.0]],
		"lakes": [[Vector2(-56, -152), Vector2(24, 34)], [Vector2(54, -280), Vector2(24, 36)]],
		"pits": [[Vector2(-10, -146), 7.5], [Vector2(24, -242), 7.5], [Vector2(-22, -304), 6.5]],
		"rings": [[Vector2(4, -176), 8.0, Vector2(-0.42, -0.91), 7.5]],
		"pads": [[Vector2(-8, -278), Vector2(0.32, -0.95), 22.0, 7.0]],
		"rocks": [[Vector2(42, -148), 2.4, 2.8], [Vector2(-38, -260), 2.2, 2.4]],
		"mounds": [[Vector2(-20, -56), 10.0, 1.8]],
		"movers": [[Vector2(-48, -86), Vector2(54, -94), "capivara"]],
	},
	{
		"name": "Ilhéus", "par": 4,
		"path": [Vector2(0, 0), Vector2(-28, -112), Vector2(-10, -252)], "heights": [8.0, 4.0, 2.0],
		"fairway_half": 14.5, "fairway_from": 0.14, "corridor_half": 44.0,
		"green_radius": 14.0, "green_slope": Vector2(-0.03, 0.02),
		"bunkers": [[Vector2(-26, -242), 5.0], [Vector2(6, -262), 4.5]],
		"lakes": [[Vector2(34, -146), Vector2(22, 34)], [Vector2(-66, -156), Vector2(22, 34)]],
		"pits": [[Vector2(10, -104), 6.5], [Vector2(-46, -206), 6.5]],
		"rings": [[Vector2(-22, -162), 7.5, Vector2(0.14, -0.99), 7.0]],
		"rocks": [[Vector2(-40, -80), 2.2, 2.4], [Vector2(10, -196), 2.2, 2.4]],
		"mounds": [[Vector2(12, -52), 9.0, 1.5]],
		"movers": [[Vector2(-52, -184), Vector2(36, -192), "tatu"]],
	},
	{
		"name": "Cânion", "par": 5,
		"path": [Vector2(0, 0), Vector2(-24, -116), Vector2(32, -238), Vector2(-12, -362)], "heights": [10.0, 4.5, 2.0, 4.0],
		"fairway_half": 15.0, "fairway_from": 0.1, "corridor_half": 46.0,
		"green_radius": 15.0, "green_slope": Vector2(0.025, 0.025),
		"bunkers": [[Vector2(-30, -352), 5.5], [Vector2(6, -372), 5.0]],
		"lakes": [[Vector2(56, -156), Vector2(24, 36)], [Vector2(-54, -278), Vector2(24, 36)]],
		"pits": [[Vector2(14, -126), 7.5], [Vector2(-18, -228), 7.5], [Vector2(24, -304), 7.0]],
		"pads": [[Vector2(14, -284), Vector2(-0.34, -0.94), 22.0, 7.0]],
		"rocks": [[Vector2(-38, -158), 2.4, 2.8], [Vector2(44, -206), 2.4, 2.6]],
		"mounds": [[Vector2(20, -64), 10.0, 1.8]],
		"movers": [[Vector2(-48, -172), Vector2(52, -180), "capivara"]],
	},
	{
		"name": "Farol do Abismo", "par": 5,
		"path": [Vector2(0, 0), Vector2(26, -116), Vector2(-22, -244), Vector2(20, -376)], "heights": [12.0, 7.0, 3.0, 6.0],
		"fairway_half": 15.5, "fairway_from": 0.1, "corridor_half": 48.0,
		"green_radius": 15.0, "green_slope": Vector2(-0.025, -0.03),
		"bunkers": [[Vector2(2, -366), 5.5], [Vector2(38, -386), 5.0]],
		"lakes": [[Vector2(-56, -148), Vector2(24, 36)], [Vector2(58, -264), Vector2(24, 36)]],
		"pits": [[Vector2(-14, -138), 7.5], [Vector2(22, -242), 7.5], [Vector2(-20, -312), 7.0]],
		"rings": [[Vector2(2, -180), 8.0, Vector2(-0.36, -0.93), 7.5]],
		"pads": [[Vector2(-2, -304), Vector2(0.30, -0.95), 24.0, 7.0]],
		"rocks": [[Vector2(38, -148), 2.4, 2.8], [Vector2(-36, -264), 2.4, 2.8]],
		"mounds": [[Vector2(-18, -56), 11.0, 2.0]],
		"movers": [[Vector2(-48, -86), Vector2(54, -92), "caramelo"]],
	},
]

## The courses: {id, name, theme, holes}.
const COURSES := [
	{"id": "morro", "name": "Morro do Recanto", "theme": "morro", "holes": MORRO},
	{"id": "orla", "name": "Orla do Recanto", "theme": "orla", "holes": ORLA},
	{"id": "centro", "name": "Centro do Recanto", "theme": "centro", "holes": CENTRO},
	{"id": "vulcao", "name": "Vulcão do Recanto", "theme": "vulcao", "holes": VULCAO},
	{"id": "abismo", "name": "Ilha do Abismo", "theme": "abismo", "holes": ABISMO},
]

## The course being played (use()); the functions below read its holes.
static var _course := 0
static var _grids := {}
## The course clock (s): where the movers are. golfe.gd runs it; a LAN guest
## takes the host's.
static var clock := 0.0
## Golfe Caos: city holes get the rooftop hole (golfe.gd sets it before a
## hole is built; design/gdd/golfe-caos.md, fase 3).
static var roof := false
## Golfe Caos Corrida: ascending separated mountains crossed only by bridges
## and jump pads over deep lethal rivers/seas.
static var race_mode := false
## Heights (m) the rooftop building may have.
const ROOF_TALL := Vector2(16.0, 34.0)

static func _mode_tag() -> String:
	if race_mode:
		return "/corrida"
	return "/caos" if roof else ""


static func course_count() -> int:
	return COURSES.size()

static func use(course_index: int) -> void:
	_course = clampi(course_index, 0, COURSES.size() - 1)

static func current_course() -> int:
	return _course

static func course_name(course_index := -1) -> String:
	return String(COURSES[_course if course_index < 0 else clampi(course_index, 0, COURSES.size() - 1)].name)

static func theme() -> String:
	return String(COURSES[_course].theme)

static func count() -> int:
	return _course_holes().size()

static func hole(index: int) -> Dictionary:
	var holes := _course_holes()
	return holes[clampi(index, 0, holes.size() - 1)]

# ------------------------------------------------------------ shaping ---
## The Morro and Orla holes were laid out short and nearly straight; they
## are played longer (stretched SHAPE_SCALE along their length) and bent:
## per hole [amplitude m (+ right of the way to the cup), waves (1: one
## dogleg, 2: an S), stretch (default SHAPE_SCALE)]. Everything on the hole
## (bunkers, water, trees, rocks, mounds, mud, pads, arches, what passes)
## goes through the same warp, so it keeps its place beside the path; bends
## go away from the big waters by the sea. Holes not listed (the Centro) are
## played as laid out. The par grows with the length when it must.
const SHAPE_SCALE := 1.78
const CURVES := {
	"Mirante": [36.0, 2, 1.72], "Ladeira": [62.0, 1, 1.72], "Terraços": [68.0, 2, 1.45], "Varanda": [-64.0, 1, 1.72],
	"Caixa d'Água": [-62.0, 1, 1.92], "Beco": [64.0, 1, 1.65], "Laje": [-72.0, 2, 1.38], "Ribanceira": [54.0, 1, 2.20],
	"Volta pra Casa": [-64.0, 1, 1.62],
	"Quiosque": [-64.0, 1, 1.72], "Duna": [62.0, 1, 1.92], "Píer": [62.0, 1, 1.72], "Esquina": [0.0, 0, 1.15],
	"Coqueiral": [-68.0, 2, 1.52], "Pôr do Sol": [68.0, 1, 1.30],
	"Cratera": [64.0, 1, 1.54], "Rio de Magma": [-58.0, 1, 1.56], "Obsidiana": [62.0, 2, 1.50],
	"Ponte de Basalto": [-52.0, 1, 1.52], "Caldeira": [60.0, 1, 1.48], "Pico do Vulcão": [-62.0, 2, 1.48],
	"Precipício": [56.0, 1, 1.58], "Ponte Estreita": [-54.0, 1, 1.56], "Fenda": [62.0, 2, 1.50],
	"Ilhéus": [-52.0, 1, 1.56], "Cânion": [60.0, 2, 1.48], "Farol do Abismo": [-62.0, 2, 1.48],
}
## A lake this long (m, as played) is the sea or a bay beside the hole: it
## only stretches, it does not shift across (an ellipse cannot bend with the
## path; the bends of those holes go away from it).
const SEA_LAKE := 120.0
## Longest hole (m along its path) for each par, when the par must grow.
const PAR_REACH := [[250.0, 3], [470.0, 4], [650.0, 5]]
## Spacing (m, as laid out) of the points added along a bent path.
const SHAPE_STEP := 25.0
static var _shaped_holes := {}

## The current course's holes as played (shaped once per mode).
static func _course_holes() -> Array:
	var id := String(COURSES[_course].id)
	var key := "%s%s" % [id, _mode_tag()]
	if not _shaped_holes.has(key):
		var list: Array = []
		for h in COURSES[_course].holes:
			list.append(_with_course_props(shaped(h), list.size(), id, roof or race_mode))
		_shaped_holes[key] = list
	return _shaped_holes[key]

## Place hazards along the final course path so the layouts stay consistent
## in local matches and on LAN, including the bent holes. In Chaos mode
## ([param chaos_on]), adds denser fairway bumpers, extra movers/capybaras,
## mud traps and mid-air wind arches so full-power drives cannot skip events.
static func _with_course_props(h: Dictionary, index: int, course_id: String, chaos_on := false) -> Dictionary:
	var out := h.duplicate(true)
	# Bigger, wider playable corridors + dramatic mountainous climbs on EVERY course!
	if not bool(out.get("city", false)):
		out["corridor_half"] = float(out.get("corridor_half", 36.0)) * 1.22
		out["fairway_half"] = float(out.get("fairway_half", 13.0)) * 1.12
	_mountains(out)
	out["props"] = []
	if not chaos_on:
		# Golfe Normal: the course as laid out (mountains, rivers, bunkers,
		# trees, rocks and what the hole's own data has passing); the extra
		# props, movers, pits, pads and arches are the Caos'.
		return out
	out["movers"] = (out.get("movers", []) as Array).duplicate(true)
	out["pits"] = (out.get("pits", []) as Array).duplicate(true)
	var tee_pt: Vector2 = out.path[0]
	var pin_pt: Vector2 = out.path[out.path.size() - 1]
	var green_clear := float(out.green_radius) + 5.0
	if chaos_on:
		# Add deadly sinkhole pits beside the fairway in Chaos mode (away from tee, green, road & pads).
		var pit_side := -1.0 if index % 2 == 0 else 1.0
		for frac in [0.34, 0.66]:
			var section := _path_section(out.path, float(frac))
			var pspot: Vector2 = section[0] + section[1] * pit_side * (float(out.fairway_half) + 5.5)
			var pit_ok := pspot.distance_to(tee_pt) > 28.0 and pspot.distance_to(pin_pt) > green_clear + 14.0
			if pit_ok and out.has("road") and road_distance(out, pspot.x, pspot.y) < float((out.road as Array)[2]) + 8.0:
				pit_ok = false
			if pit_ok and lie(out, pspot.x, pspot.y) in ["fairway", "rough"]:
				out.pits.append([pspot, 5.2])
			pit_side *= -1.0
	var side_sign := 1.0 if index % 2 == 0 else -1.0
	var prop_fracs: Array = [0.14, 0.23, 0.32, 0.41, 0.50, 0.59, 0.68, 0.77, 0.86] if chaos_on else [0.22, 0.42, 0.62, 0.80]
	var kinds := ["rebatedor", "barris", "fardos"] if chaos_on else ["fardos", "barris", "rebatedor"]
	for i in prop_fracs.size():
		var section := _path_section(out.path, float(prop_fracs[i]))
		var offset := (2.0 + float(i % 3) * 1.6) if chaos_on else (6.5 + float(i % 3) * 2.0)
		for side in [side_sign, -side_sign]:
			var spot: Vector2 = section[0] + section[1] * side * offset
			if _prop_spot_open(out, spot):
				out.props.append([spot, kinds[(i + index) % kinds.size()]])
				break
		side_sign *= -1.0
	var mover_fracs: Array = [0.18, 0.30, 0.44, 0.56, 0.70, 0.82] if chaos_on else [0.28, 0.52, 0.72]
	var mover_span := 15.5 if chaos_on else 12.0
	var chaos_roster := ["capivara", "caramelo", "tatu", "capivara", "caramelo", "varredeira"]
	var city_chaos_roster := ["capivara", "caramelo", "varredeira", "bicicleta", "capivara", "varredeira"]
	for i in mover_fracs.size():
		var placed_mover := false
		for try_span: float in [mover_span, 8.5]:
			if placed_mover:
				break
			for shift: float in [0.0, -0.04, 0.04, -0.08, 0.08, -0.14, 0.14]:
				var frac := clampf(float(mover_fracs[i]) + shift, 0.12, 0.88)
				var section := _path_section(out.path, frac)
				var a: Vector2 = section[0] - section[1] * try_span
				var b: Vector2 = section[0] + section[1] * try_span
				var clear := true
				for step in 9:
					var sample := a.lerp(b, step / 8.0)
					if not _prop_spot_open(out, sample) or sample.distance_to(tee_pt) <= 13.0 or sample.distance_to(pin_pt) <= green_clear:
						clear = false
						break
				if clear:
					var kind := "varredeira"
					if chaos_on:
						var pool: Array = city_chaos_roster if course_id == "centro" else chaos_roster
						kind = String(pool[i % pool.size()])
					else:
						if i == 0:
							kind = "capivara" if index % 2 == 0 else "caramelo"
						elif i == 1:
							kind = "varredeira" if course_id == "centro" else "cortador"
						else:
							kind = "varredeira"
					out.movers.append([a, b, kind, float((index * 7 + i * 11) % 24)])
					placed_mover = true
					break
	if chaos_on:
		# Extra boost strips along the fairway so players constantly ride acceleration pads!
		out["pads"] = (out.get("pads", []) as Array).duplicate(true)
		for frac in [0.24, 0.54, 0.76]:
			var section := _path_section(out.path, float(frac))
			var center: Vector2 = section[0]
			var across: Vector2 = section[1]
			var forward := Vector2(across.y, -across.x).normalized()
			var near_pad := false
			for existing in out.pads:
				if center.distance_to(existing[0]) < 26.0:
					near_pad = true
					break
			var dry := not near_pad and center.distance_to(tee_pt) > 26.0 and center.distance_to(pin_pt) > green_clear + 16.0
			if dry:
				for s: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					var q: Vector2 = center + forward * (s * 9.5)
					if lie(out, q.x, q.y) not in ["fairway", "rough", "calcada"]:
						dry = false
						break
					if out.has("road") and road_distance(out, q.x, q.y) < float((out.road as Array)[2]) + 2.5:
						dry = false
						break
			if dry:
				for prop in out.props:
					var rel: Vector2 = (prop[0] as Vector2) - center
					if absf(rel.dot(forward)) < 12.5 and absf(rel.dot(across)) < 6.0:
						dry = false
						break
			if dry:
				out.pads.append([center, forward, 20.0, 7.0])
		out["rings"] = (out.get("rings", []) as Array).duplicate(true)
		var ring_side := 1.0 if index % 2 == 0 else -1.0
		for frac in [0.24, 0.50, 0.74]:
			var section := _path_section(out.path, float(frac))
			var center: Vector2 = section[0]
			var across: Vector2 = section[1]
			var forward := Vector2(across.y, -across.x).normalized()
			var near_existing := false
			for existing in out.rings:
				if center.distance_to(existing[0]) < 22.0:
					near_existing = true
					break
			if not near_existing and center.distance_to(tee_pt) > 24.0 and center.distance_to(pin_pt) > 24.0:
				# Wide crosswind aerial ring: bends even high full-power drives!
				var gust := (across * ring_side * 0.85 - forward * 0.45).normalized()
				out.rings.append([center, 7.5, gust, 10.5])
				ring_side *= -1.0
		# City holes: elevated aerial guide rings over the buildings toward the rooftop!
		if bool(out.get("city", false)):
			var top_block := roof_block(out)
			if not top_block.is_empty():
				var tee_p: Vector2 = out.path[0]
				var roof_p: Vector2 = top_block.c
				var to_roof := (roof_p - tee_p).normalized()
				var roof_y := height(out, roof_p.x, roof_p.y) + float(top_block.tall)
				for frac in [0.38, 0.72]:
					var p := tee_p.lerp(roof_p, float(frac))
					var local_h := height(out, p.x, p.y)
					var ring_h := maxf(12.0, roof_y - local_h + 3.5)
					out.rings.append([p, ring_h, to_roof, 10.0])
		# Extra mud traps in landing zones (away from tee, green, water and road).
		out["mud"] = (out.get("mud", []) as Array).duplicate(true)
		var mud_side := -1.0 if index % 2 == 0 else 1.0
		for frac in [0.42, 0.74]:
			var section := _path_section(out.path, float(frac))
			var spot: Vector2 = section[0] + section[1] * mud_side * 6.5
			if _prop_spot_open(out, spot) and spot.distance_to(out.path[0]) > 35.0 and spot.distance_to(out.path[out.path.size() - 1]) > 30.0:
				out.mud.append([spot, 5.5])
			mud_side *= -1.0
	return out

# --------------------------------------------------------- mountains ---
## Every hole crosses the land: the tee on a mountain top, then down into a
## valley with a river running right across it, up the next mountain (a
## landing plateau on top), and so on to the green on its own plateau.
## Heights (m) a mountain may have over the valleys (the city's are hills).
const PEAK := Vector2(26.0, 46.0)
const CITY_PEAK := Vector2(9.0, 16.0)
## Half length (m) of a plateau on a middle mountain (the landing zone) and
## of the flat valley floor the river runs through.
const PLATEAU := 32.0
const VALLEY := 14.0
## Steepest a mountain face may get (rise / run, at its middle): gentle
## enough for a ball to stop on it (bola_golfe.gd, grip against the slope),
## so a short approach rests on the face instead of rolling into the river.
const MAX_FACE := 0.5
## One valley (and river) per this many m of hole.
const VALLEY_EVERY := 240.0
## Height (m) of the valley floors.
const VALLEY_FLOOR := 2.0
## Rivers: half width (m; a canal in the city), how far down the water sits
## below the valley floor, how far each runs off the path (m) and the gap it
## keeps from the tee and the green.
const RIVER_HALF := 7.0
const CANAL_HALF := 5.0
const RIVER_DROP := 0.5
const RIVER_REACH := 150.0
const RIVER_CLEAR := 14.0
## The bridge over a river on the path: width (m) and how high its deck
## stands over the water.
const BRIDGE_WIDTH := 3.6
const BRIDGE_DECK := 1.3
## Samples of the height profile along the path (it is smooth already: the
## path's height is interpolated linearly between them).
const PROFILE_SAMPLES := 64
## The banks around water (lakes, rivers, lava): how steep (rise / run) the
## ground climbs from the water, and how deep the bed is.
const BANK_SLOPE := 0.45
const BED_DEPTH := 1.3
## Past the shore the bank climbs at most this steep (rise / run) to the
## land around: a valley a ball can rest on, not a gorge.
const BANK_CLIMB := 0.5
## How far (m) from the water the bank still cuts the land (past it the
## bank stands above the tallest mountain).
const BANK_REACH := 120.0
## How far (m) the height of one leg of a bent path reaches into the next
## (_soft_path_y()).
const PATH_BLEND := 10.0

## Gives hole [param out] its mountains (its "heights", dense) and rivers
## ("rivers": [[Vector2 a, Vector2 b, half width, water level, Vector2
## bridge centre, Vector2 bridge direction, bridge half length]]), and the water level of its
## lakes and lava pools (their 3rd value). Deterministic per hole name.
static func _mountains(out: Dictionary) -> void:
	if race_mode:
		_mountains_race(out)
		return
	var total := maxf(length(out), 1.0)
	var city := bool(out.get("city", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(out.name) + "montanhas")
	var valleys := clampi(roundi(total / VALLEY_EVERY), 1, 3)
	var seg := 1.0 / valleys
	var tee_flat := (TEE_RADIUS + 20.0) / total
	var green_flat := (float(out.green_radius) + 14.0) / total
	var valley_half := VALLEY / total
	var peaks := CITY_PEAK if city else PEAK
	# Keypoints [t, height], in order along the path.
	var keys: Array = []
	for i in valleys + 1:
		var tm := i * seg
		var half := PLATEAU / total
		if i == 0:
			half = tee_flat
		elif i == valleys:
			half = green_flat
		# Room for the faces down to the valleys beside it.
		var run := (seg * 0.5 - half - valley_half) * total
		var top := rng.randf_range(peaks.x, peaks.y)
		top = minf(top, maxf(4.0, run * MAX_FACE / 1.5))
		var y := VALLEY_FLOOR + top
		if i == 0:
			keys.append([0.0, y])
			keys.append([tee_flat, y])
		elif i == valleys:
			keys.append([1.0 - green_flat, y])
			keys.append([1.0, y])
		else:
			keys.append([tm - half, y])
			keys.append([tm + half, y])
		if i < valleys:
			var tv := tm + seg * 0.5
			keys.append([tv - valley_half, VALLEY_FLOOR])
			keys.append([tv + valley_half, VALLEY_FLOOR])
	var heights: Array = []
	for n in PROFILE_SAMPLES + 1:
		var t := float(n) / PROFILE_SAMPLES
		heights.append(_profile_at(keys, t))
	out["heights"] = heights
	# The rivers, one in each valley (a canal in the city, clear of the street).
	var rivers: Array = []
	var half_w := CANAL_HALF if city else RIVER_HALF
	for j in valleys:
		var tv := j * seg + seg * 0.5
		for shift: float in [0.0, 0.05, -0.05, 0.1, -0.1]:
			var t := clampf(tv + shift, 0.1, 0.9)
			var section := _path_section(out.path, t)
			var centre: Vector2 = section[0]
			if out.has("road") and road_distance_raw(out, centre) < float((out.road as Array)[2]) + half_w + 8.0:
				continue
			var across: Vector2 = section[1]
			var ends: Array = []
			for side: float in [-1.0, 1.0]:
				var reach := 0.0
				while reach < RIVER_REACH:
					var p: Vector2 = centre + across * side * (reach + 4.0)
					if p.distance_to(out.path[0]) < TEE_RADIUS + RIVER_CLEAR + half_w:
						break
					if p.distance_to(out.path[out.path.size() - 1]) < float(out.green_radius) + RIVER_CLEAR + half_w:
						break
					if out.has("road") and road_distance_raw(out, p) < float((out.road as Array)[2]) + half_w + 3.0:
						break
					# Never across another stretch of the same fairway.
					var near := _path_t(out.path, p)
					if near.x < float(out.fairway_half) + half_w + 6.0 and absf(near.y - t) > 0.12:
						break
					reach += 4.0
				ends.append(centre + across * side * reach)
			var way := Vector2(across.y, -across.x)
			rivers.append([ends[0], ends[1], half_w, VALLEY_FLOOR - RIVER_DROP, centre, way])
			break
	out["rivers"] = rivers
	# Lakes and lava pools sit at the height of the path beside them; the
	# sea (a big lake) at the valleys'.
	var probe := Shape.new(out)
	for lake in out.get("lakes", []):
		var c: Vector2 = lake[0]
		var r: Vector2 = lake[1]
		var level := VALLEY_FLOOR - 0.35
		if maxf(r.x, r.y) < SEA_LAKE * 0.4:
			level = _path_y(probe, _along(probe, c.x, c.y).y) - 0.35
		if lake.size() > 2:
			lake[2] = level
		else:
			lake.append(level)
	for lava in out.get("lava", []):
		var c: Vector2 = lava[0]
		var level := _path_y(probe, _along(probe, c.x, c.y).y) - 0.55
		if lava.size() > 2:
			lava[2] = level
		else:
			lava.append(level)
	# Each bridge spans all the water on the path (a river crossing a lake
	# gets a long one), to dry ground past both shores.
	for river: Array in rivers:
		var centre: Vector2 = river[4]
		var way: Vector2 = river[5]
		var half := float(river[2]) + 3.0
		for side: float in [-1.0, 1.0]:
			var reach := 0.0
			while reach < 120.0 and _lake_in(probe, centre.x + way.x * side * reach, centre.y + way.y * side * reach) < 1.0:
				reach += 1.0
			half = maxf(half, reach + 3.0)
		river.append(half)

## Race-mode terrain across all 5 courses:
## - Ascending mountains (climbing up toward the cup, never descending overall) with accessible peaks;
## - Separated by wide deep rivers/seas spanning the full map width so mountains cannot be walked around;
## - Bridges and jump pads (trampolines) are the only way across from one mountain to the next;
## - The cup is always on a later mountain, never on the starting accessible mountain.
const RACE_RIVER_HALF := 11.5
const RACE_CANAL_HALF := 8.0
const RACE_RIVER_REACH := 260.0
const RACE_WATER_LEVEL := 0.2

static func _mountains_race(out: Dictionary) -> void:
	var total := maxf(length(out), 1.0)
	var city := bool(out.get("city", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(out.name) + "corrida_montanhas")
	var valleys := clampi(roundi(total / 205.0), 1, 3)
	var seg := 1.0 / valleys
	var tee_flat := (TEE_RADIUS + 18.0) / total
	var green_flat := (float(out.green_radius) + 14.0) / total
	var valley_half := (18.0 if not city else 14.0) / total
	# Progressive climb: mountain 0 (tee) starts low, every subsequent mountain climbs higher,
	# and the final mountain (cup) is always the highest accessible peak.
	var base_start := 6.0 if city else 8.0
	var climb_step := (5.0 if city else 11.0)
	var keys: Array = []
	var prev_y := base_start
	for i in valleys + 1:
		var tm := i * seg
		var half := (26.0 if not city else 20.0) / total
		if i == 0:
			half = tee_flat
		elif i == valleys:
			half = green_flat
		var run := maxf(18.0, (seg * 0.5 - half - valley_half) * total)
		var max_accessible := VALLEY_FLOOR + maxf(6.0, run * MAX_FACE / 1.45)
		var target_y := base_start if i == 0 else (prev_y + climb_step * rng.randf_range(0.85, 1.15))
		var y := minf(target_y, max_accessible)
		if i > 0 and y <= prev_y + 2.0:
			y = minf(prev_y + 4.5, max_accessible + 6.0)
		prev_y = y
		if i == 0:
			keys.append([0.0, y])
			keys.append([tee_flat, y])
		elif i == valleys:
			keys.append([1.0 - green_flat, y])
			keys.append([1.0, y])
		else:
			keys.append([tm - half, y])
			keys.append([tm + half, y])
		if i < valleys:
			var tv := tm + seg * 0.5
			keys.append([tv - valley_half, VALLEY_FLOOR])
			keys.append([tv + valley_half, VALLEY_FLOOR])
	var heights: Array = []
	for n in PROFILE_SAMPLES + 1:
		var t := float(n) / PROFILE_SAMPLES
		heights.append(_profile_at(keys, t))
	out["heights"] = heights
	# Wide deep lethal rivers/seas cutting completely across every valley between mountains.
	var rivers: Array = []
	var jumps: Array = []
	var half_w := RACE_CANAL_HALF if city else RACE_RIVER_HALF
	for j in valleys:
		var tv := j * seg + seg * 0.5
		for shift: float in [0.0, 0.04, -0.04, 0.08, -0.08]:
			var t := clampf(tv + shift, 0.14, 0.86)
			var section := _path_section(out.path, t)
			var centre: Vector2 = section[0]
			if out.has("road") and road_distance_raw(out, centre) < float((out.road as Array)[2]) + half_w + 6.0:
				continue
			var across: Vector2 = section[1]
			var ends: Array = []
			for side: float in [-1.0, 1.0]:
				var reach := 0.0
				while reach < RACE_RIVER_REACH:
					var p: Vector2 = centre + across * side * (reach + 4.0)
					if p.distance_to(out.path[0]) < TEE_RADIUS + RIVER_CLEAR + half_w:
						break
					if p.distance_to(out.path[out.path.size() - 1]) < float(out.green_radius) + RIVER_CLEAR + half_w:
						break
					if out.has("road") and road_distance_raw(out, p) < float((out.road as Array)[2]) + half_w + 3.0:
						break
					var near := _path_t(out.path, p)
					if near.x < float(out.fairway_half) + half_w + 6.0 and absf(near.y - t) > 0.12:
						break
					reach += 4.0
				ends.append(centre + across * side * reach)
			var way := Vector2(across.y, -across.x)
			# Ensure way points forward along the path (toward the cup).
			var ahead_pt := _path_section(out.path, minf(1.0, t + 0.04))[0]
			if (ahead_pt - centre).dot(way) < 0.0:
				way = -way
			# 8th entry = true marks this river/sea as deep & lethal on foot in Race mode.
			rivers.append([ends[0], ends[1], half_w, RACE_WATER_LEVEL, centre, way])
			break
	out["rivers"] = rivers
	var probe := Shape.new(out)
	for lake in out.get("lakes", []):
		var c: Vector2 = lake[0]
		var r: Vector2 = lake[1]
		var level := RACE_WATER_LEVEL
		if maxf(r.x, r.y) < SEA_LAKE * 0.4:
			level = minf(_path_y(probe, _along(probe, c.x, c.y).y) - 0.4, RACE_WATER_LEVEL + 1.0)
		if lake.size() > 2:
			lake[2] = level
		else:
			lake.append(level)
	for lava in out.get("lava", []):
		var c: Vector2 = lava[0]
		var level := _path_y(probe, _along(probe, c.x, c.y).y) - 0.55
		if lava.size() > 2:
			lava[2] = level
		else:
			lava.append(level)
	for k in rivers.size():
		var river: Array = rivers[k]
		var centre: Vector2 = river[4]
		var way: Vector2 = river[5]
		var across := Vector2(-way.y, way.x)
		var half := float(river[2]) + 3.5
		for side: float in [-1.0, 1.0]:
			var reach := 0.0
			while reach < 120.0 and _lake_in(probe, centre.x + way.x * side * reach, centre.y + way.y * side * reach) < 1.0:
				reach += 1.0
			half = maxf(half, reach + 3.5)
		river.append(half)
		river.append(true)
		# Place a jump pad (trampoline) beside the bridge on the near bank launching to the next mountain,
		# plus a return jump pad on the far bank.
		var side_sign := 1.0 if k % 2 == 0 else -1.0
		var lateral := across * side_sign * (BRIDGE_WIDTH * 0.5 + 6.0)
		var span := half * 2.0 + 8.0
		var launch_v := 15.5
		var flight_t := 2.0 * launch_v / 18.0
		var launch_h := clampf(span / maxf(flight_t, 0.8), 18.0, 32.0)
		var from_pad: Vector2 = centre - way * (half + 2.5) + lateral
		var back_pad: Vector2 = centre + way * (half + 2.5) - lateral
		jumps.append([from_pad, way, 3.2, launch_h, launch_v])
		jumps.append([back_pad, -way, 3.2, launch_h, launch_v])
	out["jumps"] = jumps

## The profile through [param keys] ([t, height] in order) at [param t]:
## flat on each key pair, an S between them.
static func _profile_at(keys: Array, t: float) -> float:
	if t <= float(keys[0][0]):
		return float(keys[0][1])
	for k in range(1, keys.size()):
		var t1 := float(keys[k][0])
		if t <= t1:
			var t0 := float(keys[k - 1][0])
			var u := (t - t0) / maxf(t1 - t0, 0.00001)
			return lerpf(float(keys[k - 1][1]), float(keys[k][1]), smoothstep(0.0, 1.0, u))
	return float(keys[keys.size() - 1][1])

## Distance from [param p] to the path of [param path] and the t (0..1)
## there: Vector2(d, t).
static func _path_t(path: Array, p: Vector2) -> Vector2:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i - 1] as Vector2).distance_to(path[i])
	var best := INF
	var best_t := 0.0
	var walked := 0.0
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(q)
		if d < best:
			best = d
			best_t = (walked + a.distance_to(q)) / maxf(total, 0.001)
		walked += a.distance_to(b)
	return Vector2(best, best_t)

## Distance from [param p] to a hole's street (before its shape is built).
static func road_distance_raw(h: Dictionary, p: Vector2) -> float:
	var road: Array = h.get("road", [])
	if road.is_empty():
		return INF
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, road[0], road[1]))

## The rivers of [param h] (see _mountains()).
static func rivers(h: Dictionary) -> Array:
	return h.get("rivers", [])

## The jump pads (trampolines) of [param h] in Race mode:
## [[Vector2 pos, Vector2 dir, float radius, float speed_h, float speed_v]].
static func jumps(h: Dictionary) -> Array:
	return h.get("jumps", [])

## Returns the jump pad dict {pos, dir, speed_h, speed_v} if (x, z) stands on one, else {}.
static func jump_at(h: Dictionary, x: float, z: float) -> Dictionary:
	var p := Vector2(x, z)
	for j in jumps(h):
		var c: Vector2 = j[0]
		if p.distance_to(c) <= float(j[2]):
			return {"pos": c, "dir": j[1], "speed_h": float(j[3]), "speed_v": float(j[4])}
	return {}

## Whether (x, z) is in a deep lethal river/sea (Race mode, off any bridge).
static func is_deep_water(h: Dictionary, x: float, z: float) -> bool:
	if on_bridge(h, x, z):
		return false
	var p := Vector2(x, z)
	for river in rivers(h):
		if river.size() > 7 and bool(river[7]):
			var q := Geometry2D.get_closest_point_to_segment(p, river[0], river[1])
			if p.distance_to(q) < float(river[2]):
				return true
	# In Race mode, any lake is also deep lethal water.
	if not jumps(h).is_empty() and _lake_value(h, x, z) < 1.0:
		return true
	return false

## Where an athlete on foot stands at (x, z): the ground, the deck of a
## bridge, or wading in a river or a lake (the water's surface less
## [param wade] m).
static func walk_height(h: Dictionary, x: float, z: float, wade := 0.0) -> float:
	var ground := height(h, x, z)
	var p := Vector2(x, z)
	for river in rivers(h):
		var deck := _bridge_deck(river, p)
		if is_finite(deck):
			return maxf(ground, deck)
	if wade > 0.0 and _lake_value(h, x, z) < 1.0:
		return maxf(ground, water_surface(h, x, z) - wade)
	return ground

## Whether (x, z) is on a bridge's deck.
static func on_bridge(h: Dictionary, x: float, z: float) -> bool:
	for river in rivers(h):
		if is_finite(_bridge_deck(river, Vector2(x, z))):
			return true
	return false

## The deck height of [param river]'s bridge at [param p] (INF off it).
static func _bridge_deck(river: Array, p: Vector2) -> float:
	var c: Vector2 = river[4]
	var way: Vector2 = river[5]
	var rel := p - c
	var along_deck := absf(rel.dot(way))
	var across := absf(rel.dot(Vector2(-way.y, way.x)))
	if across > BRIDGE_WIDTH * 0.5 or along_deck > bridge_half(river):
		return INF
	return float(river[3]) + BRIDGE_DECK

## Half the length of [param river]'s bridge (m): the water and its banks.
static func bridge_half(river: Array) -> float:
	return float(river[6]) if river.size() > 6 else float(river[2]) + 7.0

static func _path_section(path: Array, fraction: float) -> Array[Vector2]:
	var length := 0.0
	for i in range(1, path.size()):
		length += (path[i - 1] as Vector2).distance_to(path[i])
	var remaining := length * fraction
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var span := a.distance_to(b)
		if span > 0.0 and remaining <= span:
			var direction := (b - a) / span
			return [a.lerp(b, remaining / span), direction.orthogonal()]
		remaining -= span
	return [path.back(), Vector2.RIGHT]

static func _prop_spot_open(h: Dictionary, spot: Vector2) -> bool:
	if lie(h, spot.x, spot.y) not in ["fairway", "rough", "mato", "calcada"]:
		return false
	for key in ["bunkers", "trees", "rocks"]:
		for item in h.get(key, []):
			if spot.distance_to(item[0]) < float(item[1]) + 3.0:
				return false
	for block in h.get("buildings", []):
		if spot.distance_to(block[0]) < (block[1] as Vector2).length() * 0.5 + 3.0:
			return false
	for prop in h.props:
		if spot.distance_to(prop[0]) < 4.0:
			return false
	for mover in h.movers:
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, mover[0], mover[1])) < 4.0:
			return false
	for pad in h.get("pads", []):
		var pc: Vector2 = pad[0]
		var pdir: Vector2 = (pad[1] as Vector2).normalized()
		var pside := Vector2(-pdir.y, pdir.x)
		var rel := spot - pc
		if absf(rel.dot(pdir)) < float(pad[2]) * 0.5 + 2.5 and absf(rel.dot(pside)) < float(pad[3]) * 0.5 + 2.5:
			return false
	if h.has("road"):
		var road: Array = h.road
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, road[0], road[1])) < float(road[2]) + 2.0:
			return false
	return true

## Hole [param h] as played: stretched and bent by CURVES (itself if it
## has no curve).
static func shaped(h: Dictionary) -> Dictionary:
	var curve: Array = CURVES.get(String(h.name), [])
	if curve.is_empty():
		return h
	var amp := float(curve[0])
	var waves := float(curve[1])
	var stretch := float(curve[2]) if curve.size() > 2 else SHAPE_SCALE
	var depth := 1.0
	for p in h.path:
		depth = maxf(depth, -(p as Vector2).y)
	var reach := depth * stretch
	# Along the hole (z, toward -z) it stretches; across it shifts by a sine
	# of the way along (zero at the tee and, for whole waves, at the cup).
	var warp := func(p: Vector2) -> Vector2:
		var d := clampf(-p.y * stretch / reach, 0.0, 1.0)
		return Vector2(p.x + amp * sin(PI * waves * d), p.y * stretch)
	# A direction at p through the same warp (its derivative).
	var turn := func(p: Vector2, dir: Vector2) -> Vector2:
		var d := -p.y * stretch / reach
		var slope := 0.0
		if d > 0.0 and d < 1.0:
			slope = -amp * PI * waves * stretch / reach * cos(PI * waves * d)
		return Vector2(dir.x + slope * dir.y, dir.y * stretch).normalized()
	var out := h.duplicate(true)
	var dense: Array = []
	for i in h.path.size():
		if i > 0:
			var a: Vector2 = h.path[i - 1]
			var b: Vector2 = h.path[i]
			# (Points in between only where it bends.)
			var n := maxi(1, int(a.distance_to(b) / SHAPE_STEP)) if amp != 0.0 else 1
			for k in range(1, n):
				dense.append(warp.call(a.lerp(b, float(k) / n)))
		dense.append(warp.call(h.path[i]))
	out.path = dense
	for key in ["bunkers", "trees", "rocks", "mounds", "mud", "pits"]:
		for item in out.get(key, []):
			item[0] = warp.call(item[0])
	for lake in out.get("lakes", []):
		var r: Vector2 = lake[1]
		var c: Vector2 = lake[0]
		lake[0] = Vector2(c.x, c.y * stretch) if r.y * stretch > SEA_LAKE else warp.call(c)
		lake[1] = Vector2(r.x, r.y * stretch)
	for lava in out.get("lava", []):
		var r: Vector2 = lava[1]
		var c: Vector2 = lava[0]
		lava[0] = warp.call(c)
		lava[1] = Vector2(r.x, r.y * stretch)
	for pad in out.get("pads", []):
		pad[1] = turn.call(pad[0], pad[1])
		pad[0] = warp.call(pad[0])
	for ring in out.get("rings", []):
		ring[2] = turn.call(ring[0], ring[2])
		ring[0] = warp.call(ring[0])
	for mover in out.get("movers", []):
		mover[0] = warp.call(mover[0])
		mover[1] = warp.call(mover[1])
	var walked := 0.0
	for i in range(1, dense.size()):
		walked += (dense[i - 1] as Vector2).distance_to(dense[i])
	var par := int(out.par)
	var needed := 6
	for step in PAR_REACH:
		if walked <= float(step[0]):
			needed = int(step[1])
			break
	out.par = maxi(par, needed)
	return out

## Par of the first [param holes] holes of the course.
static func par(holes := -1) -> int:
	var total := 0
	for i in (count() if holes < 0 else mini(holes, count())):
		total += int(hole(i).par)
	return total

static func tee(h: Dictionary) -> Vector3:
	var p: Vector2 = h.path[0]
	return Vector3(p.x, height(h, p.x, p.y), p.y)

static func pin(h: Dictionary) -> Vector3:
	var p: Vector2 = h.path[h.path.size() - 1]
	return Vector3(p.x, height(h, p.x, p.y), p.y)

## Length of the hole along its path (m).
static func length(h: Dictionary) -> float:
	var total := 0.0
	for i in range(1, h.path.size()):
		total += (h.path[i] - h.path[i - 1]).length()
	return total

## The hole the ground was last asked about and its ready data (_grid()):
## [hole, data], swapped in one assignment (the bots plan on a worker).
static var _last: Array = [{}, {}, false]
## The same for the hole's shape (_shape()).
static var _last_shape: Array = [{}, null]
static var _shapes := {}

## A hole's data as typed fields, for the ground's sums: the ball asks for
## the ground hundreds of thousands of times per round (more when a bot
## plans), and looking each value up by name in the hole's Dictionary was
## most of its cost — worse with two threads at it (the names are shared).
class Shape:
	var path := PackedVector2Array()
	var total := 0.0
	var heights := PackedFloat32Array()
	var corridor := 0.0
	var fairway := 0.0
	var fairway_from := 0.0
	var green_radius := 0.0
	var green_slope := Vector2.ZERO
	var tee := Vector2.ZERO
	var pin := Vector2.ZERO
	var lake_c := PackedVector2Array()
	var lake_r := PackedVector2Array()
	var lava_c := PackedVector2Array()
	var lava_r := PackedVector2Array()
	var pit_c := PackedVector2Array()
	var pit_r := PackedFloat32Array()
	var mound_c := PackedVector2Array()
	var mound_r := PackedFloat32Array()
	var mound_h := PackedFloat32Array()
	var bunker_c := PackedVector2Array()
	var bunker_r := PackedFloat32Array()
	var mud_c := PackedVector2Array()
	var mud_r := PackedFloat32Array()
	var lake_level := PackedFloat32Array()
	var lava_level := PackedFloat32Array()
	var river_a := PackedVector2Array()
	var river_b := PackedVector2Array()
	var river_w := PackedFloat32Array()
	var river_level := PackedFloat32Array()
	## Heights sampled densely along the path (_mountains()): linear between.
	var dense := false
	var city := false
	var has_road := false
	var road_a := Vector2.ZERO
	var road_b := Vector2.ZERO
	var road_half := 0.0

	func _init(h: Dictionary) -> void:
		for p in h.path:
			path.append(p)
		for i in range(1, path.size()):
			total += path[i - 1].distance_to(path[i])
		for y in h.heights:
			heights.append(float(y))
		dense = heights.size() > 12
		corridor = float(h.corridor_half)
		fairway = float(h.fairway_half)
		fairway_from = float(h.fairway_from)
		green_radius = float(h.green_radius)
		green_slope = h.green_slope
		tee = path[0]
		pin = path[path.size() - 1]
		for lake in h.get("lakes", []):
			lake_c.append(lake[0])
			lake_r.append(lake[1])
			lake_level.append(float(lake[2]) if lake.size() > 2 else NAN)
		for lava in h.get("lava", []):
			lava_c.append(lava[0])
			lava_r.append(lava[1])
			lava_level.append(float(lava[2]) if lava.size() > 2 else NAN)
		for river in h.get("rivers", []):
			river_a.append(river[0])
			river_b.append(river[1])
			river_w.append(float(river[2]))
			river_level.append(float(river[3]))
		for pit in h.get("pits", []):
			pit_c.append(pit[0])
			pit_r.append(float(pit[1]))
		for m in h.get("mounds", []):
			mound_c.append(m[0])
			mound_r.append(float(m[1]))
			mound_h.append(float(m[2]))
		for b in h.bunkers:
			bunker_c.append(b[0])
			bunker_r.append(float(b[1]))
		for m in h.get("mud", []):
			mud_c.append(m[0])
			mud_r.append(float(m[1]))
		city = bool(h.get("city", false))
		var road: Array = h.get("road", [])
		has_road = not road.is_empty()
		if has_road:
			road_a = road[0]
			road_b = road[1]
			road_half = float(road[2])

## The typed shape of [param h] (built once per hole).
static func _shape(h: Dictionary) -> Shape:
	var last: Array = _last_shape
	if is_same(last[0], h):
		return last[1]
	var key := "%s/%s%s" % [String(COURSES[_course].id), String(h.name), _mode_tag()]
	var s: Shape = _shapes.get(key)
	# A hole made up by a caller (tests) under a known name: its own shape.
	if s == null or s.path.size() != (h.path as Array).size() or s.path[s.path.size() - 1] != h.path[h.path.size() - 1] \
			or s.heights.size() != (h.heights as Array).size() or s.river_a.size() != (h.get("rivers", []) as Array).size() \
			or s.pit_c.size() != (h.get("pits", []) as Array).size():
		s = Shape.new(h)
		_shapes[key] = s
	_last_shape = [h, s]
	return s


# ---------------------------------------------------------------- ground ---
## Nearest point of the path to (x, z): {d: distance, t: 0 tee .. 1 pin}.
static func along(h: Dictionary, x: float, z: float) -> Dictionary:
	var w := _along(_shape(h), x, z)
	return {"d": w.x, "t": w.y}

## along() as Vector2(d, t).
static func _along(s: Shape, x: float, z: float) -> Vector2:
	var p := Vector2(x, z)
	var best := INF
	var best_t := 0.0
	var walked := 0.0
	var path := s.path
	var total := maxf(s.total, 0.001)
	for i in range(1, path.size()):
		var a := path[i - 1]
		var seg := path[i] - a
		var long := seg.length()
		var u := clampf((p - a).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_to(a + seg * u)
		if d < best:
			best = d
			best_t = (walked + long * u) / total
		walked += long
	return Vector2(best, best_t)

## The way the hole runs at (x, z): the direction (tee to cup) of the path
## segment nearest to it (the later one at a corner).
static func direction(h: Dictionary, x: float, z: float) -> Vector2:
	var p := Vector2(x, z)
	var best := INF
	var way := Vector2(0, -1)
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var seg := b - a
		var u := clampf((p - a).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_to(a + seg * u)
		# At a corner (as near one leg as the next) the next leg wins.
		if d <= best + 0.01:
			best = minf(best, d)
			way = seg.normalized()
	return way

## Height of the path at [param t] (smooth between the data's heights).
static func _path_height(h: Dictionary, t: float) -> float:
	return _path_y(_shape(h), t)

## The path's height felt at [param p] (off the path): every leg's nearest
## point counts, the nearer ones far more (within ~PATH_BLEND m of the
## nearest). The nearest point alone jumps from one leg to the next on the
## inside of a bend, and with mountains on the path that jump is a cliff.
static func _soft_path_y(s: Shape, p: Vector2, nearest: float) -> float:
	var path := s.path
	if path.size() < 3:
		return _path_y(s, _along(s, p.x, p.y).y)
	var total := maxf(s.total, 0.001)
	var walked := 0.0
	var sum := 0.0
	var weight := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var seg := path[i] - a
		var long := seg.length()
		var u := clampf((p - a).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_to(a + seg * u)
		var k := exp(-(d - nearest) / PATH_BLEND)
		if k > 0.001:
			sum += _path_y(s, (walked + long * u) / total) * k
			weight += k
		walked += long
	return sum / maxf(weight, 0.001)

static func _path_y(s: Shape, t: float) -> float:
	var hs := s.heights
	var f := clampf(t, 0.0, 1.0) * (hs.size() - 1)
	var i := mini(int(f), hs.size() - 2)
	if s.dense:
		return lerpf(hs[i], hs[i + 1], f - i)
	return lerpf(hs[i], hs[i + 1], smoothstep(0.0, 1.0, f - i))

static func _lakes(h: Dictionary) -> Array:
	return h.get("lakes", [])

## How deep inside the nearest lake (x, z) is: < 1 is water.
static func _lake_value(h: Dictionary, x: float, z: float) -> float:
	return _lake_in(_shape(h), x, z)

static func _lake_in(s: Shape, x: float, z: float) -> float:
	var best := INF
	for k in s.lake_c.size():
		var c := s.lake_c[k]
		var r := s.lake_r[k]
		var u := (x - c.x) / r.x
		var v := (z - c.y) / r.y
		best = minf(best, u * u + v * v)
	# A river counts as a lake: (distance from its middle / half width)².
	for k in s.river_a.size():
		var p := Vector2(x, z)
		var q := Geometry2D.get_closest_point_to_segment(p, s.river_a[k], s.river_b[k])
		var w := p.distance_to(q) / s.river_w[k]
		best = minf(best, w * w)
	return best

## How far (m) (x, z) is past the edge of the nearest water (lake or river)
## — negative inside — and that water's level: Vector2(edge, level);
## Vector2(INF, 0) without any with a level.
static func _water_edge(s: Shape, x: float, z: float) -> Vector2:
	var best := Vector2(INF, 0.0)
	var p := Vector2(x, z)
	for k in s.lake_c.size():
		if is_nan(s.lake_level[k]):
			continue
		var c := s.lake_c[k]
		var r := s.lake_r[k]
		var u := (x - c.x) / r.x
		var v := (z - c.y) / r.y
		var edge := (sqrt(u * u + v * v) - 1.0) * minf(r.x, r.y)
		if edge < best.x:
			best = Vector2(edge, s.lake_level[k])
	for k in s.river_a.size():
		var q := Geometry2D.get_closest_point_to_segment(p, s.river_a[k], s.river_b[k])
		var edge := p.distance_to(q) - s.river_w[k]
		if edge < best.x:
			best = Vector2(edge, s.river_level[k])
	return best

## _lake_in() and _water_edge() together (the ground's sums ask for both):
## Vector3(lake value, edge m, level).
static func _waters(s: Shape, x: float, z: float) -> Vector3:
	var best := INF
	var edge_best := INF
	var level := 0.0
	for k in s.lake_c.size():
		var c := s.lake_c[k]
		var r := s.lake_r[k]
		var u := (x - c.x) / r.x
		var v := (z - c.y) / r.y
		var value := u * u + v * v
		best = minf(best, value)
		if not is_nan(s.lake_level[k]) and value < 36.0:
			var edge := (sqrt(value) - 1.0) * minf(r.x, r.y)
			if edge < edge_best:
				edge_best = edge
				level = s.lake_level[k]
	for k in s.river_a.size():
		var a := s.river_a[k]
		var seg := s.river_b[k] - a
		var u := clampf(((x - a.x) * seg.x + (z - a.y) * seg.y) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
		var dx := x - (a.x + seg.x * u)
		var dz := z - (a.y + seg.y * u)
		var d := sqrt(dx * dx + dz * dz)
		var w := d / s.river_w[k]
		best = minf(best, w * w)
		var edge := d - s.river_w[k]
		if edge < edge_best:
			edge_best = edge
			level = s.river_level[k]
	return Vector3(best, edge_best, level)

## The ground a bank allows [param edge] m from water at [param level]:
## the bed under it, rising from the shore at BANK_SLOPE, then at BANK_CLIMB
## (the land around keeps its own shape: only the shore is cut down).
static func _bank(edge: float, level: float) -> float:
	return level - BED_DEPTH + maxf(0.0, edge + 2.0) * BANK_SLOPE + maxf(0.0, edge - 6.0) * (BANK_CLIMB - BANK_SLOPE)

static func _lava_in(s: Shape, x: float, z: float) -> float:
	var best := INF
	for k in s.lava_c.size():
		var c := s.lava_c[k]
		var r := s.lava_r[k]
		var u := (x - c.x) / r.x
		var v := (z - c.y) / r.y
		best = minf(best, u * u + v * v)
	return best

static func _pit_in(s: Shape, x: float, z: float) -> float:
	var best := INF
	var p := Vector2(x, z)
	for k in s.pit_c.size():
		var r := s.pit_r[k]
		if r > 0.01:
			best = minf(best, p.distance_to(s.pit_c[k]) / r)
	return best

## Where a ball resting in the water at (x, z) floats: the surface of the
## lake it is in (the ground, a flooded bunker, when none).
static func water_surface(h: Dictionary, x: float, z: float) -> float:
	var lakes := _lakes(h)
	for k in lakes.size():
		var c: Vector2 = lakes[k][0]
		var r: Vector2 = lakes[k][1]
		if pow((x - c.x) / r.x, 2) + pow((z - c.y) / r.y, 2) < 1.05:
			return water_level(h, k)
	var p := Vector2(x, z)
	for river in rivers(h):
		var q := Geometry2D.get_closest_point_to_segment(p, river[0], river[1])
		if p.distance_to(q) < float(river[2]) * 1.03:
			return float(river[3])
	return height(h, x, z)

## Height of the ground at (x, z).
static func height(h: Dictionary, x: float, z: float) -> float:
	var s := _shape(h)
	return _height(s, x, z, _along(s, x, z))

## Height of the triangles drawn by _ground(), which can differ from the
## analytical terrain between vertices, particularly on a bunker rim.
static func visible_height(h: Dictionary, x: float, z: float, mesh: Dictionary = {}) -> float:
	var rect: Rect2 = mesh.rect if not mesh.is_empty() else _bounds(h)
	var cell := (Vector2(x, z) - rect.position) / CELL
	var base := cell.floor()
	var uv := cell - base
	if not mesh.is_empty() and base.x >= 0 and base.y >= 0 and base.x < int(mesh.nx) and base.y < int(mesh.nz):
		var ys: PackedFloat32Array = mesh.ys
		var stride := int(mesh.nx) + 1
		var i := int(base.y) * stride + int(base.x)
		var east := ys[i + 1]
		var south := ys[i + stride]
		if uv.x + uv.y <= 1.0:
			return ys[i] * (1.0 - uv.x - uv.y) + east * uv.x + south * uv.y
		return ys[i + stride + 1] * (uv.x + uv.y - 1.0) + east * (1.0 - uv.y) + south * (1.0 - uv.x)
	var corner := rect.position + base * CELL
	var east := height(h, corner.x + CELL, corner.y)
	var south := height(h, corner.x, corner.y + CELL)
	if uv.x + uv.y <= 1.0:
		var north_west := height(h, corner.x, corner.y)
		return north_west * (1.0 - uv.x - uv.y) + east * uv.x + south * uv.y
	var south_east := height(h, corner.x + CELL, corner.y + CELL)
	return south_east * (uv.x + uv.y - 1.0) + east * (1.0 - uv.y) + south * (1.0 - uv.x)

## height() on the shape, with the point's _along() [param w] (d, t).
static func _height(s: Shape, x: float, z: float, w: Vector2) -> float:
	var p := Vector2(x, z)
	var y := _soft_path_y(s, p, w.x)
	# Rolling swells (flattened around the water, so lakes stay bowls), the
	# hole's mounds, and the land rising past the rough (the hill, the dunes).
	# The water around (lakes and rivers) in one pass: how deep inside the
	# nearest (< 1 is water), and the shore of the nearest one with a level.
	var waters := _waters(s, x, z)
	var lake := waters.x
	# In the city the swells stay on the lawns: the street and the sidewalks
	# past the rough are flat.
	var lawn := 1.0
	if s.city:
		lawn = 1.0 - smoothstep(s.corridor, s.corridor + 8.0, w.x)
		if s.has_road:
			lawn *= smoothstep(s.road_half + 1.0, s.road_half + 9.0, _road_from(s, p))
	var rough_boost := 1.0 + ROUGH_SWELL * smoothstep(s.fairway, s.corridor + 15.0, w.x)
	y += relief(x, z) * rough_boost * smoothstep(1.0, 2.6, lake) * lawn
	# (Only past the rough: _height() is asked for a lot while a hole is built.)
	if not s.city and w.x > s.corridor:
		y += hummocks(x, z) * smoothstep(s.corridor, s.corridor + 10.0, w.x) * smoothstep(1.2, 2.6, lake)
	for k in s.mound_c.size():
		var d := p.distance_to(s.mound_c[k])
		if d < s.mound_r[k]:
			y += s.mound_h[k] * (0.5 + 0.5 * cos(PI * d / s.mound_r[k]))
	# Steep mountainous flanks on EVERY course: gentle inside the playable rough,
	# then soaring into dramatic climbable mountain walls right past the corridor!
	if not s.city:
		y += maxf(0.0, w.x - s.corridor * 0.7) * 0.16
	var road_clear := 1.0 if (not s.city or not s.has_road) else smoothstep(s.road_half + 4.0, s.road_half + 16.0, _road_from(s, p))
	var green_clear := smoothstep(s.green_radius + 6.0, s.green_radius + 22.0, p.distance_to(s.pin))
	var tee_clear := smoothstep(TEE_RADIUS + 8.0, TEE_RADIUS + 24.0, p.distance_to(s.tee))
	var flank_start := s.corridor + 2.5
	if w.x > flank_start:
		var edge := w.x - flank_start
		var ridge_wave := 1.0 + 0.34 * sin(w.y * 14.0 + x * 0.03)
		var climb := (edge * (0.34 if s.city else 0.52) + pow(minf(edge, 42.0) / 20.0, 1.55) * (6.0 if s.city else 12.5)) * ridge_wave
		y += climb * smoothstep(1.2, 2.4, lake) * road_clear * green_clear * tee_clear
	# The tee box is flat.
	var tee_w := 1.0 - smoothstep(TEE_RADIUS, TEE_RADIUS + GREEN_BLEND, p.distance_to(s.tee))
	y = lerpf(y, s.heights[0], tee_w)
	# The green: a tilted plane, blended into the ground around it.
	var to_pin := p - s.pin
	var green_w := 1.0 - smoothstep(s.green_radius, s.green_radius + GREEN_BLEND, to_pin.length())
	var green_y := s.heights[s.heights.size() - 1] + s.green_slope.dot(to_pin)
	y = lerpf(y, green_y, green_w)
	# Lakes and lava pools are bowls; deadly pits drop steeply into dark chasms.
	if lake < 1.6:
		y -= 1.4 * (1.0 - smoothstep(0.6, 1.6, lake))
	# The shore: the ground comes down to every lake's and river's water.
	if waters.y < BANK_REACH:
		y = minf(y, _bank(waters.y, waters.z))
	var lava := _lava_in(s, x, z)
	if lava < 1.6:
		y -= 1.5 * (1.0 - smoothstep(0.6, 1.6, lava))
	for k in s.lava_c.size():
		if is_nan(s.lava_level[k]):
			continue
		var r := s.lava_r[k]
		var u := (x - s.lava_c[k].x) / r.x
		var v := (z - s.lava_c[k].y) / r.y
		var edge := (sqrt(u * u + v * v) - 1.0) * minf(r.x, r.y)
		if edge < BANK_REACH:
			y = minf(y, _bank(edge, s.lava_level[k]))
	# Bunkers sink, with a little lip; mud sits in a shallow dip (after the
	# banks: a bunker by a river keeps its hollow).
	for k in s.bunker_c.size():
		var d := p.distance_to(s.bunker_c[k])
		var r := s.bunker_r[k]
		y -= BUNKER_DEPTH * (1.0 - smoothstep(r - 2.8, r + 0.8, d))
		var lip := absf(d - r - 1.2)
		if lip < 1.6:
			y += BUNKER_LIP * (0.5 + 0.5 * cos(PI * lip / 1.6))
	for k in s.mud_c.size():
		var d := p.distance_to(s.mud_c[k])
		y -= 0.15 * (1.0 - smoothstep(s.mud_r[k] - 1.0, s.mud_r[k] + 0.5, d))
	var pit := _pit_in(s, x, z)
	if pit < 1.35:
		y -= 7.5 * (1.0 - smoothstep(0.55, 1.25, pit))
	return y

## Distance (m) from (x, z) to the middle of a city hole's street (INF
## without one).
static func road_distance(h: Dictionary, x: float, z: float) -> float:
	return _road_from(_shape(h), Vector2(x, z))

static func _road_from(s: Shape, p: Vector2) -> float:
	if not s.has_road:
		return INF
	var seg := s.road_b - s.road_a
	var u := clampf((p - s.road_a).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(s.road_a + seg * u)

## The rolling swells of every hole (m, about ±SWELL): three waves of
## different lengths, so the ground never repeats in a line.
static func relief(x: float, z: float) -> float:
	return SWELL * (0.55 * sin(x * 0.045 + 1.3) * cos(z * 0.037)
		+ 0.3 * sin(x * 0.083 - z * 0.061 + 0.7) + 0.18 * cos(x * 0.13 + z * 0.11 + 2.1))

## Little hummocks past the rough (m, about ±HUMMOCK, a few meters
## across).
static func hummocks(x: float, z: float) -> float:
	return HUMMOCK * (0.6 * sin(x * 0.21 + z * 0.07) * cos(z * 0.19 - 0.8) + 0.4 * sin(x * 0.13 - z * 0.23 + 1.9))

## Returns a guaranteed playable/hittable spot near [param at]: if the ball landed
## trapped inside/against a solid obstacle, on an unclimbably steep cliff face, or
## in an unplayable hazard, moves it smoothly to the closest open, hittable terrain
## with room for the golfer to stand and swing.
static func playable_spot(h: Dictionary, at: Vector3) -> Dictionary:
	if _is_hittable_spot(h, at.x, at.z):
		return {"pos": Vector3(at.x, height(h, at.x, at.z), at.z), "lie": lie(h, at.x, at.z), "moved": false}
	for radius: float in [2.2, 3.8, 5.8, 8.5, 12.0, 16.5, 22.0]:
		for k in 12:
			var ang := float(k) * (TAU / 12.0)
			var cx := at.x + cos(ang) * radius
			var cz := at.z + sin(ang) * radius
			if _is_hittable_spot(h, cx, cz):
				return {"pos": Vector3(cx, height(h, cx, cz), cz), "lie": lie(h, cx, cz), "moved": true}
	# Last-resort fallback: nearest clear point along the hole's fairway centerline.
	var best_p: Vector2 = h.path[0]
	var best_d := INF
	var p2 := Vector2(at.x, at.z)
	for i in range(1, (h.path as Array).size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var q := Geometry2D.get_closest_point_to_segment(p2, a, b)
		var d := p2.distance_to(q)
		if d < best_d and lie(h, q.x, q.y) not in ["agua", "lava", "abismo", "fora"]:
			best_d = d
			best_p = q
	return {"pos": Vector3(best_p.x, height(h, best_p.x, best_p.y), best_p.y), "lie": lie(h, best_p.x, best_p.y), "moved": true}

static func _is_hittable_spot(h: Dictionary, x: float, z: float) -> bool:
	var surface := lie(h, x, z)
	if surface in ["lava", "abismo", "fora", "agua"]:
		return false
	if query(h, x, z, true).has("solid"):
		return false
	if slope(h, x, z).length() > 0.48:
		return false
	# Ensure clearance around the ball so the golfer and club swing aren't blocked by a tree/rock/wall.
	for k in 8:
		var ang := float(k) * (TAU / 8.0)
		var sx := x + cos(ang) * 1.45
		var sz := z + sin(ang) * 1.45
		if query(h, sx, sz, true).has("solid"):
			return false
	return true

## Ground normal at (x, z) (from the height's slope).
static func normal(h: Dictionary, x: float, z: float) -> Vector3:
	var e := 0.25
	var dx := height(h, x + e, z) - height(h, x - e, z)
	var dz := height(h, x, z + e) - height(h, x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()

## Water level of a lake (the first one if not given).
static func water_level(h: Dictionary, lake_index := 0) -> float:
	var lakes := _lakes(h)
	if lakes.is_empty():
		return -INF
	var lake: Array = lakes[clampi(lake_index, 0, lakes.size() - 1)]
	if lake.size() > 2:
		return float(lake[2])
	var c: Vector2 = lake[0]
	return _path_height(h, along(h, c.x, c.y).t) - 0.35

## The lie the ball plays from: past the rough but inside the drawn ground
## it is "mato" ("calcada" in the city), playable; only past the drawn ground
## is it "fora" (out of bounds).
static func _play_lie(h: Dictionary, s: Shape, x: float, z: float, kind: String) -> String:
	if kind != "fora" or not _bounds(h).has_point(Vector2(x, z)):
		return kind
	if s.city:
		return "calcada"
	return "duna" if theme() == "orla" else "mato"

## What the ground is at (x, z) (the look: "fora" is everything past the
## rough; the ball's lie there comes from query()).
static func lie(h: Dictionary, x: float, z: float) -> String:
	var s := _shape(h)
	return _lie(s, x, z, _along(s, x, z))

## lie() on the shape, with the point's _along() [param w] (d, t).
static func _lie(s: Shape, x: float, z: float, w: Vector2) -> String:
	var p := Vector2(x, z)
	if p.distance_to(s.pin) <= s.green_radius:
		return "green"
	if p.distance_to(s.tee) <= TEE_RADIUS:
		return "tee"
	if _pit_in(s, x, z) < 0.92:
		return "abismo"
	if _lava_in(s, x, z) < 1.0:
		return "lava"
	for k in s.bunker_c.size():
		if p.distance_to(s.bunker_c[k]) <= s.bunker_r[k]:
			return "bunker"
	for k in s.mud_c.size():
		if p.distance_to(s.mud_c[k]) <= s.mud_r[k]:
			return "lama"
	if _lake_in(s, x, z) < 1.0:
		return "agua"
	if w.x <= s.fairway and w.y >= s.fairway_from:
		return "fairway"
	if w.x <= s.corridor:
		return "rough"
	return "fora"

## The ground as the ball asks for it: {h, n, lie} and, where there is one,
## the obstacle (solid, push, ring) — see the header. A mover where it is now
## (clock) is a solid with its speed "v"; [param still] leaves the movers out
## (the bots' planning and the aim line, which cannot know where they will be).
static func query(h: Dictionary, x: float, z: float, still := false) -> Dictionary:
	# The normal from two extra samples beside this one (the ball asks for the
	# ground thousands of times per planned shot: half the cost of normal()).
	var s := _shape(h)
	var where := _along(s, x, z)
	var y := _height(s, x, z, where)
	var e := 0.25
	var n := Vector3(y - _height(s, x + e, z, _along(s, x + e, z)), e, y - _height(s, x, z + e, _along(s, x, z + e))).normalized()
	var grid := _grid(h)
	var result := {"h": visible_height(h, x, z, grid.mesh), "n": n, "lie": _play_lie(h, s, x, z, _lie(s, x, z, where))}
	var p := Vector2(x, z)
	var cell := _cell(p)
	var rooftop: Dictionary = grid.rooftop
	var on_roof := false
	if not rooftop.is_empty():
		var local: Vector2 = p - rooftop.c
		var front: Vector2 = rooftop.front
		on_roof = absf(local.dot(front)) <= float(rooftop.d) * 0.5 and absf(local.dot(Vector2(front.y, -front.x))) <= float(rooftop.w) * 0.5
	# The highest anything gets (ground, obstacles, arches, what passes)
	# within a cell of here: a ball flying above it needs no ground there.
	result["ceiling"] = grid.ceilings.get(cell, INF)
	for solid in grid.solids.get(cell, []):
		if (not solid.has("roof") or on_roof) and p.distance_to(solid.c) < float(solid.r):
			result["solid"] = {"c": solid.c, "r": solid.r, "top": y + float(solid.top)}
			if solid.has("rebound"):
				result.solid["rebound"] = solid.rebound
			if solid.has("roof"):
				result.solid["roof"] = true
				result.solid.top = grid.roof_height
			break
	if not still and not result.has("solid"):
		for k in (h.get("movers", []) as Array).size():
			var now := mover_at(h, k, clock)
			if p.distance_to(now.p) < float(now.r):
				result["solid"] = {"c": now.p, "r": now.r, "top": height(h, now.p.x, now.p.y) + float(now.top), "v": now.v}
				break
	for pad in grid.pads:
		var local: Vector2 = p - pad.c
		if absf(local.dot(pad.dir)) <= float(pad.length) * 0.5 and absf(local.dot(Vector2(-pad.dir.y, pad.dir.x))) <= float(pad.width) * 0.5:
			result["push"] = Vector3(pad.dir.x, 0.0, pad.dir.y) * float(pad.push)
			break
	for ring in grid.rings:
		var local: Vector2 = p - ring.c
		if absf(local.dot(ring.dir)) <= 1.5 and absf(local.dot(Vector2(-ring.dir.y, ring.dir.x))) <= float(ring.r):
			var mid := float(ring.y)
			result["ring"] = {"low": mid - float(ring.r), "high": mid + float(ring.r),
				"push": Vector3(ring.dir.x, 0.22, ring.dir.y).normalized() * float(ring.push)}
			break
	return result

## Downhill direction and steepness of the green at (x, z) (for the grid).
static func slope(h: Dictionary, x: float, z: float) -> Vector2:
	var n := normal(h, x, z)
	return Vector2(n.x, n.z)


# ------------------------------------------------------------- obstacles ---
## Mover [param k] of [param h] at [param time]: {p: where (x, z), dir: the
## way it goes, v: its velocity, r, top}. Back and forth on its track, each
## mover with its own start.
static func mover_at(h: Dictionary, k: int, time: float) -> Dictionary:
	var mover: Array = h.movers[k]
	var a: Vector2 = mover[0]
	var b: Vector2 = mover[1]
	var info: Dictionary = MOVERS.get(String(mover[2]), MOVERS.carrinho)
	var spd := float(info.speed) * (1.35 if roof else 1.0)
	var span := maxf(a.distance_to(b), 0.1)
	var run := time * spd + (float(mover[3]) if mover.size() > 3 else k * 37.0)
	if bool(info.get("loop", false)):
		# One way only: at the far end it starts again (out of sight, past
		# the hole).
		var ahead := (b - a) / span
		return {"p": a.lerp(b, fmod(run, span) / span), "dir": ahead, "v": ahead * spd,
			"r": float(info.r), "top": float(info.top)}
	var going := fmod(run, span * 2.0) < span
	var dir := (b - a) / span * (1.0 if going else -1.0)
	return {"p": a.lerp(b, pingpong(run, span) / span), "dir": dir, "v": dir * spd,
		"r": float(info.r), "top": float(info.top)}

static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.y / GRID))

static func _tuning_push(key: String, fallback: float) -> float:
	var data: Variant = preload("res://game/golf/bola_golfe.gd").tuning().get("obstaculos", {})
	return float((data as Dictionary).get(key, fallback)) if data is Dictionary else fallback

## The hole's obstacles, ready for query(): solids in lookup cells, pads and
## rings with their pushes (built once per hole).
static func _grid(h: Dictionary) -> Dictionary:
	var mode_sig := _mode_tag()
	var last: Array = _last
	if is_same(last[0], h) and last.size() > 2 and String(last[2]) == mode_sig:
		return last[1]
	var key := "%s/%s%s" % [String(COURSES[_course].id), String(h.name), mode_sig]
	if _grids.has(key):
		_last = [h, _grids[key], mode_sig]
		return _grids[key]
	var solids := {}
	var add := func(c: Vector2, r: float, top: float, on_top := false, rebound := -1.0) -> void:
		var low := _cell(c - Vector2(r, r))
		var high := _cell(c + Vector2(r, r))
		for i in range(low.x, high.x + 1):
			for j in range(low.y, high.y + 1):
				var cell := Vector2i(i, j)
				if not solids.has(cell):
					solids[cell] = []
				var solid := {"c": c, "r": r, "top": top}
				if on_top:
					solid["roof"] = true
				if rebound >= 0.0:
					solid["rebound"] = rebound
				solids[cell].append(solid)
	for rock in h.get("rocks", []):
		add.call(rock[0], float(rock[1]), float(rock[2]))
	for prop in h.get("props", []):
		var info: Dictionary = COURSE_PROPS[prop[1]]
		add.call(prop[0], info.r, info.top, false, info.rebound)
	for tree in all_trees(h):
		add.call(tree.p, 1.5 * float(tree.size), 5.6 * float(tree.size))
	# The low hedges along the rough's edge: a rolling ball bounces off them.
	for hedge in _hedges(h):
		var at: Vector2 = hedge[0]
		var dir: Vector2 = hedge[1]
		for k in HEDGE_POSTS:
			var u := (k + 0.5) / HEDGE_POSTS - 0.5
			add.call(at + dir * u * HEDGE_LENGTH, 0.8, HEDGE_TOP)
	# Buildings: their footprint filled with posts the ball bounces off (on
	# the rooftop building's, a ball coming from above lands instead).
	var top_block := roof_block(h)
	for block in blocks(h):
		var on_top := not top_block.is_empty() and is_same(block, top_block)
		var c: Vector2 = block.c
		var ahead: Vector2 = block.front
		var across := Vector2(ahead.y, -ahead.x)
		var nx := maxi(1, ceili(float(block.w) / 6.0))
		var nz := maxi(1, ceili(float(block.d) / 6.0))
		for i in nx:
			for j in nz:
				var u := (i + 0.5) / nx - 0.5
				var v := (j + 0.5) / nz - 0.5
				add.call(c + across * u * float(block.w) + ahead * v * float(block.d), 4.3, float(block.tall), on_top)
	var pads: Array = []
	for pad in h.get("pads", []):
		pads.append({"c": pad[0], "dir": (pad[1] as Vector2).normalized(), "length": pad[2], "width": pad[3],
			"push": _tuning_push("impulso", PAD_PUSH_DEFAULT)})
	var rings: Array = []
	for ring in h.get("rings", []):
		var c: Vector2 = ring[0]
		rings.append({"c": c, "y": height(h, c.x, c.y) + float(ring[1]), "dir": (ring[2] as Vector2).normalized(),
			"r": ring[3], "push": _tuning_push("arco", RING_PUSH_DEFAULT)})
	var mesh: Dictionary = _drawn_heights if is_same(_drawn_heights.get("h"), h) else {}
	var grid := {"solids": solids, "pads": pads, "rings": rings, "total": _shape(h).total, "mesh": mesh,
		"rooftop": top_block, "roof_height": roof_cup(h).y, "ceilings": _ceilings(h, solids, rings)}
	_grids[key] = grid
	_last = [h, grid, mode_sig]
	return grid

## Per lookup cell, the highest anything reaches in it or the cells around
## it (m): the ground (sampled, plus a margin for the curve between samples),
## solids' tops, arches, and the tracks of what passes. A ball above it
## within a cell of where it was asked meets nothing (bola_golfe.gd).
static func _ceilings(h: Dictionary, solids: Dictionary, rings: Array) -> Dictionary:
	var rect := _bounds(h).grow(GRID)
	var low := _cell(rect.position)
	var high := _cell(rect.end)
	var own := {}
	# The ground mesh's own heights when it was just built (every CELL m),
	# else a few samples per cell.
	var mesh: Dictionary = _drawn_heights if is_same(_drawn_heights.get("h"), h) else {}
	for i in range(low.x, high.x + 1):
		for j in range(low.y, high.y + 1):
			var top := _drawn_top(mesh, i, j)
			if top == -INF:
				for u in [0.0, 0.5, 1.0]:
					for v in [0.0, 0.5, 1.0]:
						top = maxf(top, height(h, (i + u) * GRID, (j + v) * GRID))
			own[Vector2i(i, j)] = top + 0.8
	var raise := func(c: Vector2, r: float, top: float) -> void:
		var a := _cell(c - Vector2(r, r))
		var b := _cell(c + Vector2(r, r))
		for i in range(a.x, b.x + 1):
			for j in range(a.y, b.y + 1):
				var cell := Vector2i(i, j)
				own[cell] = maxf(float(own.get(cell, -INF)), top)
	for m in h.get("mounds", []):
		var c: Vector2 = m[0]
		raise.call(c, 0.0, height(h, c.x, c.y) + 0.8)
	for cell in solids:
		for solid in solids[cell]:
			var c: Vector2 = solid.c
			own[cell] = maxf(float(own.get(cell, -INF)), height(h, c.x, c.y) + float(solid.top) + 0.8)
	for ring in rings:
		raise.call(ring.c, float(ring.r), float(ring.y) + float(ring.r) + 0.5)
	for mover in h.get("movers", []):
		var info: Dictionary = MOVERS.get(String(mover[2]), MOVERS.carrinho)
		var a: Vector2 = mover[0]
		var b: Vector2 = mover[1]
		var steps := maxi(1, int(a.distance_to(b) / GRID))
		for s in steps + 1:
			var p := a.lerp(b, float(s) / steps)
			if rect.has_point(p):
				raise.call(p, float(info.r), height(h, p.x, p.y) + float(info.top) + 0.8)
	_drawn_heights = {}
	# Each cell takes the highest of itself and its neighbours.
	var out := {}
	for cell in own:
		var top := -INF
		for di in [-1, 0, 1]:
			for dj in [-1, 0, 1]:
				top = maxf(top, float(own.get(cell + Vector2i(di, dj), INF)))
		out[cell] = top
	return out

## Every tree of the hole: the ones in its data (in the rough) and the
## ones lining it, past the rough (always the same): [{p, size, kind}].
static func all_trees(h: Dictionary) -> Array:
	var trees: Array = []
	for tree in h.get("trees", []):
		trees.append({"p": tree[0], "size": float(tree[1]), "kind": 0})
	if bool(h.get("city", false)):
		# In the city the hole is lined with buildings (blocks()).
		return trees
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name))
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var steps := int((b - a).length() / TREE_STEP)
		for s in steps:
			for sign in [-1.0, 1.0]:
				var out := float(h.corridor_half) + rng.randf_range(2.0, 12.0)
				var p: Vector2 = a + dir * (s * TREE_STEP + rng.randf_range(0.0, 7.0)) + side * float(sign) * out
				var size := rng.randf_range(0.8, 1.3)
				var kind := rng.randi() % 3
				if lie(h, p.x, p.y) != "fora":
					continue
				trees.append({"p": p, "size": size, "kind": kind})
	return trees


## The heights of the ground mesh just built (_ground()): {h, rect, nx, nz,
## ys}, for _ceilings(); cleared once used.
static var _drawn_heights := {}

## The highest ground mesh vertex inside lookup cell (i, j), or -INF when the
## cell is not wholly inside the mesh (or there is none).
static func _drawn_top(mesh: Dictionary, i: int, j: int) -> float:
	if mesh.is_empty():
		return -INF
	var rect: Rect2 = mesh.rect
	var nx := int(mesh.nx)
	var nz := int(mesh.nz)
	var ia := ceili((i * GRID - rect.position.x) / CELL)
	var ib := floori(((i + 1) * GRID - rect.position.x) / CELL)
	var ja := ceili((j * GRID - rect.position.y) / CELL)
	var jb := floori(((j + 1) * GRID - rect.position.y) / CELL)
	if ia < 0 or ja < 0 or ib > nx or jb > nz or ia > ib or ja > jb:
		return -INF
	var ys: PackedFloat32Array = mesh.ys
	var top := -INF
	for jj in range(ja, jb + 1):
		for ii in range(ia, ib + 1):
			top = maxf(top, ys[jj * (nx + 1) + ii])
	return top

static var _blocks := {}

## The buildings of a city hole, past its rough and its street (always the
## same): [{c, w (along its front), d (deep), tall, front (the way its front
## faces: to the hole or the street)}]. Rows along every leg and along the
## street, then the gaps filled, all inside the hole's drawn ground.
static func blocks(h: Dictionary) -> Array:
	if not bool(h.get("city", false)):
		return []
	var key := "%s/%s" % [String(COURSES[_course].id), String(h.name)]
	if _blocks.has(key):
		return _blocks[key]
	var rect := _bounds(h)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "predios")
	var list: Array = []
	var half := float(h.corridor_half)
	var road: Array = h.get("road", [])
	var road_half := float(road[2]) if not road.is_empty() else 0.0
	var fits := func(c: Vector2, w: float, d: float, front: Vector2) -> bool:
		var across := Vector2(front.y, -front.x)
		for u in [-0.5, 0.0, 0.5]:
			for v in [-0.5, 0.0, 0.5]:
				var p: Vector2 = c + across * u * w + front * v * d
				if not rect.has_point(p) or float(along(h, p.x, p.y).d) < half + 3.0 or road_distance(h, p.x, p.y) < road_half + 5.0:
					return false
		for other in list:
			if c.distance_to(other.c) < (maxf(w, d) + maxf(float(other.w), float(other.d))) * 0.5 - 1.5:
				return false
		return true
	for b in h.get("buildings", []):
		var size: Vector2 = b[1]
		list.append({"c": b[0], "w": size.x, "d": size.y, "tall": float(b[2]), "front": _facing(h, b[0])})
	# Rows facing each leg and the street, across their sidewalks.
	var lines: Array = []
	for i in range(1, h.path.size()):
		lines.append([h.path[i - 1], h.path[i], half + 5.0, 1.0])
	if not road.is_empty():
		lines.append([road[0], road[1], road_half + 6.0, 1.3])
	for line in lines:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		for sign in [-1.0, 1.0]:
			var s := -60.0
			while s < a.distance_to(b) + 60.0:
				var w := rng.randf_range(16.0, 22.0)
				var d := rng.randf_range(16.0, 24.0)
				var c: Vector2 = a + dir * (s + w * 0.5) + side * float(sign) * (float(line[2]) + d * 0.5)
				var front: Vector2 = -side * float(sign)
				if fits.call(c, w, d, front):
					list.append({"c": c, "w": w, "d": d, "tall": rng.randf_range(18.0, 52.0) * float(line[3]), "front": front})
				s += w + rng.randf_range(1.5, 4.0)
	# The gaps behind.
	var step := 23.0
	var x := rect.position.x + step * 0.5
	while x < rect.end.x:
		var z := rect.position.y + step * 0.5
		while z < rect.end.y:
			var c := Vector2(x + rng.randf_range(-3, 3), z + rng.randf_range(-3, 3))
			var w := rng.randf_range(15.0, 20.0)
			var d := rng.randf_range(15.0, 20.0)
			var front := _facing(h, c)
			if fits.call(c, w, d, front):
				list.append({"c": c, "w": w, "d": d, "tall": rng.randf_range(12.0, 40.0), "front": front})
			z += step
		x += step
	_blocks[key] = list
	return list

## The rooftop building of a city hole (with [member roof] on): of the
## buildings ROOF_TALL high, the one nearest the straight line from the tee
## to the cup (the short cut); {} when there is none.
static func roof_block(h: Dictionary) -> Dictionary:
	if not roof or not bool(h.get("city", false)):
		return {}
	var tee: Vector2 = h.path[0]
	var cup: Vector2 = h.path[h.path.size() - 1]
	var best := {}
	var nearest := INF
	for block in blocks(h):
		var tall := float(block.tall)
		if tall < ROOF_TALL.x or tall > ROOF_TALL.y:
			continue
		var c: Vector2 = block.c
		var ab := cup - tee
		var q := tee + ab * clampf((c - tee).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if c.distance_to(q) < nearest:
			nearest = c.distance_to(q)
			best = block
	return best

## The rooftop cup (Vector3.INF when the hole has none).
static func roof_cup(h: Dictionary) -> Vector3:
	var block := roof_block(h)
	if block.is_empty():
		return Vector3.INF
	var c: Vector2 = block.c
	return Vector3(c.x, height(h, c.x, c.y) + float(block.tall), c.y)

## The way a building at [param c] faces: toward the nearest of the hole's
## legs and its street, square to them.
static func _facing(h: Dictionary, c: Vector2) -> Vector2:
	var segs: Array = []
	for i in range(1, h.path.size()):
		segs.append([h.path[i - 1], h.path[i]])
	var road: Array = h.get("road", [])
	if not road.is_empty():
		segs.append([road[0], road[1]])
	var best := INF
	var to := Vector2(0, -1)
	for seg in segs:
		var a: Vector2 = seg[0]
		var ab: Vector2 = seg[1] - a
		var q: Vector2 = a + ab * clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if c.distance_to(q) < best:
			best = c.distance_to(q)
			to = q - c
	if absf(to.x) > absf(to.y):
		return Vector2(signf(to.x), 0.0)
	return Vector2(0.0, signf(to.y) if to.y != 0.0 else -1.0)


# ---------------------------------------------------------------- meshes ---
## sRGB tints of each ground kind (the terrain shader adds the grain).
## Each reads apart at a glance: the bright short fairway (two mowing
## tones), the darker long rough, the olive mato past it, the pale sand,
## the bright smooth green.
const COLORS := {
	"tee": Color("#6fb24e"), "fairway": Color("#6ab64a"), "fairway_b": Color("#559c3a"),
	"rough": Color("#36692d"), "fora": Color("#4b5d2f"), "bunker": Color("#ecd9a4"),
	"green": Color("#8fd468"), "franja": Color("#74b850"), "lama": Color("#6b5236"), "agua": Color("#3d6f5c"),
	"lava": Color("#5c1c0c"), "abismo": Color("#140d16"),
	"asfalto": Color("#4b4d53"), "calcada": Color("#b3ada0"),
}
## Volcanic course palette: charcoal basalt rough/ash with bright emerald oasis fairways.
const VULCAO_COLORS := {
	"rough": Color("#3e3836"), "fora": Color("#2a2423"), "bunker": Color("#5c524b"),
	"fairway": Color("#659c44"), "fairway_b": Color("#518236"),
}
## Abyss cliff island palette: coastal slate cliffs with vivid sunlit grass.
const ABISMO_COLORS := {
	"rough": Color("#3e7040"), "fora": Color("#4a514c"), "bunker": Color("#dfd0a6"),
}
## What the terrain shader blends per kind: [fine cut, sand, mud, wild,
## paving] (spatial_env_golf_terrain.gdshader).
const SURFACES := {
	"tee": [0.55, 0.0, 0.0, 0.0], "fairway": [0.45, 0.0, 0.0, 0.0], "fairway_b": [0.45, 0.0, 0.0, 0.0],
	"rough": [0.0, 0.0, 0.0, 0.0], "fora": [0.0, 0.0, 0.0, 1.0], "bunker": [0.0, 1.0, 0.0, 0.0],
	"green": [1.0, 0.0, 0.0, 0.0], "franja": [0.7, 0.0, 0.0, 0.0], "lama": [0.0, 0.0, 1.0, 0.0], "agua": [0.0, 0.0, 0.7, 0.0],
	"lava": [0.0, 0.0, 0.9, 0.0], "abismo": [0.0, 0.0, 0.0, 0.8],
	"asfalto": [0.0, 0.0, 0.0, 0.0], "calcada": [0.0, 0.0, 0.0, 0.0, 1.0],
}
## The orla: past the rough the ground is dune sand (out of play, looks
## only), the rough a paler beach grass.
const ORLA_COLORS := {"fora": Color("#dccb9c"), "rough": Color("#5f9140")}
## (wild 0.5: scrub patches of the terrain shader on the sand.)
const ORLA_SURFACES := {"fora": [0.0, 0.85, 0.0, 0.5]}
## Grass tufts on the orla's dunes (the sand's own tint would hide them).
const DUNE_GRASS := Color("#a3a95f")

static func _color(kind: String) -> Color:
	var t := theme()
	if t == "orla" and ORLA_COLORS.has(kind):
		return ORLA_COLORS[kind]
	if t == "vulcao" and VULCAO_COLORS.has(kind):
		return VULCAO_COLORS[kind]
	if t == "abismo" and ABISMO_COLORS.has(kind):
		return ABISMO_COLORS[kind]
	return COLORS.get(kind, COLORS.rough)

## What the terrain shader blends for [param kind] (SURFACES, per theme).
static func _surface(kind: String) -> Array:
	if theme() == "orla" and ORLA_SURFACES.has(kind):
		return ORLA_SURFACES[kind]
	return SURFACES.get(kind, SURFACES.rough)

## Builds hole [param index] under [param parent]: ground, water, trees and
## rocks, grass tufts, the out-of-bounds line, obstacles, tee markers, the
## flag and the surroundings. Returns the node.
static func build(parent: Node3D, index: int) -> Node3D:
	var h := hole(index)
	var root := Node3D.new()
	root.name = "Buraco%d" % (index + 1)
	parent.add_child(root)
	root.add_child(_ground(h))
	# The ground's lookup data now, on this thread (the bots' planning on a
	# worker only reads it), from the heights the mesh just took.
	_grid(h)
	_water(root, h)
	_lava(root, h)
	_pits(root, h)
	_trees(root, h)
	_rocks(root, h)
	_course_props(root, h)
	_tufts(root, h)
	_boundary(root, h)
	_pads(root, h)
	_jumps(root, h)
	_rings(root, h)
	_movers(root, h)
	if bool(h.get("city", false)):
		_downtown(root, h)
	_tee_markers(root, h)
	_flag(root, h)
	SCENERY.build(root, _scenery_info(h))
	# The trees the scenery planted in the hole's own ground stand for the
	# ball too.
	_add_solids(h, SCENERY.wild_spots)
	return root

## Adds trees ([Vector2 where, size]) to the hole's obstacles after the grid
## was built (cells and their ceilings).
static func _add_solids(h: Dictionary, trees: Array) -> void:
	var grid := _grid(h)
	# (The grid is kept between builds of the same hole: added once.)
	if grid.get("wild", false):
		return
	grid["wild"] = true
	var solids: Dictionary = grid.solids
	var ceilings: Dictionary = grid.ceilings
	for tree in trees:
		var c: Vector2 = tree[0]
		var size := float(tree[1])
		var r := 1.5 * size
		var top := 5.6 * size
		var low := _cell(c - Vector2(r, r))
		var high := _cell(c + Vector2(r, r))
		var peak := height(h, c.x, c.y) + top
		for i in range(low.x - 1, high.x + 2):
			for j in range(low.y - 1, high.y + 2):
				var cell := Vector2i(i, j)
				if i >= low.x and i <= high.x and j >= low.y and j <= high.y:
					if not solids.has(cell):
						solids[cell] = []
					solids[cell].append({"c": c, "r": r, "top": top})
				# A ceiling is the highest in the cell and the ones around it.
				ceilings[cell] = maxf(float(ceilings.get(cell, -INF)), peak)

## What cenario_golfe.gd needs to dress the land around hole [param h]: the
## exact extent of the ground mesh (its edge vertices), the ground and its
## look there, where the hole's wild ground is, the lakes.
static func _scenery_info(h: Dictionary) -> Dictionary:
	var rect := _bounds(h)
	var drawn := Rect2(rect.position, Vector2((int(rect.size.x / CELL) + 1) * CELL, (int(rect.size.y / CELL) + 1) * CELL))
	var total := length(h)
	var lakes: Array = []
	for k in _lakes(h).size():
		lakes.append([_lakes(h)[k][0], _lakes(h)[k][1], water_level(h, k)])
	return {
		"theme": theme(), "rect": drawn, "cell": CELL, "seed": String(h.name), "noise": _noise_texture(), "lakes": lakes,
		"height": func(x: float, z: float) -> float: return height(h, x, z),
		"look": func(x: float, z: float) -> Array:
			var kind := _look_kind(h, x, z, total)
			var surface: Array = _surface(kind)
			var tint := _color(kind)
			tint.a = float(surface[3])
			return [tint, Vector2(float(surface[0]), float(surface[1])), float(surface[2])],
		"road": h.get("road", []),
		"wild": func(x: float, z: float) -> bool:
			return not bool(h.get("city", false)) and lie(h, x, z) == "fora" and float(along(h, x, z).d) > float(h.corridor_half) + 14.0,
	}

## The area drawn for a hole (x, z): the path and its rough, plus a margin.
static func bounds(h: Dictionary) -> Rect2:
	return _bounds(h)

static func _bounds(h: Dictionary) -> Rect2:
	var rect := Rect2(h.path[0], Vector2.ZERO)
	for p in h.path:
		rect = rect.expand(p)
	return rect.grow(float(h.corridor_half) + MARGIN)

## What a ground vertex shows: the lie, plus the mowing stripes and the
## fringe around the green.
static func _look_kind(h: Dictionary, x: float, z: float, total: float, where := Vector2(-1.0, 0.0)) -> String:
	var shape := _shape(h)
	if where.x < 0.0:
		where = _along(shape, x, z)
	var kind := _lie(shape, x, z, where)
	if bool(h.get("city", false)):
		# The street's asphalt across the hole, sidewalks past the rough.
		if kind in ["fairway", "rough", "fora"] and _road_from(shape, Vector2(x, z)) < shape.road_half:
			return "asfalto"
		if kind == "fora":
			return "calcada"
	if kind == "fairway":
		# Mowing stripes across the fairway, every 12 m along it.
		return "fairway" if int(where.y * total / 12.0) % 2 == 0 else "fairway_b"
	if kind in ["rough", "fairway"] and Vector2(x, z).distance_to(h.path[h.path.size() - 1]) <= float(h.green_radius) + FRINGE:
		return "franja"
	return kind

static func _ground(h: Dictionary) -> MeshInstance3D:
	var rect := _bounds(h)
	var nx := int(rect.size.x / CELL) + 1
	var nz := int(rect.size.y / CELL) + 1
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var codes := PackedVector2Array()
	var codes2 := PackedVector2Array()
	var total := length(h)
	var shape := _shape(h)
	var ys := PackedFloat32Array()
	for j in nz + 1:
		for i in nx + 1:
			var x := rect.position.x + i * CELL
			var z := rect.position.y + j * CELL
			var where := _along(shape, x, z)
			var y := _height(shape, x, z, where)
			points.append(Vector3(x, y, z))
			ys.append(y)
			var kind := _look_kind(h, x, z, total, where)
			var surface: Array = _surface(kind)
			var tint := _color(kind)
			tint.a = float(surface[3])
			colors.append(tint)
			codes.append(Vector2(float(surface[0]), float(surface[1])))
			codes2.append(Vector2(float(surface[2]), float(surface[4]) if surface.size() > 4 else 0.0))
	var indices := PackedInt32Array()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			# Clockwise seen from above: the face up is the front one.
			indices.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for k in range(0, indices.size(), 3):
		var p0 := points[indices[k]]
		var face := (points[indices[k + 2]] - p0).cross(points[indices[k + 1]] - p0)
		for m in 3:
			normals[indices[k + m]] += face
	for k in normals.size():
		normals[k] = normals[k].normalized() if normals[k].length() > 0.0001 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = codes
	arrays[Mesh.ARRAY_TEX_UV2] = codes2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_drawn_heights = {"h": h, "rect": rect, "nx": nx, "nz": nz, "ys": ys}
	var node := MeshInstance3D.new()
	node.name = "Gramado"
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("detail", _noise_texture())
	node.material_override = material
	return node

static var _plain := {}

## Base colour of each kind of solid surface (bark, leaves, stone); the tint
## multiplies it. Plain colours, no image files.
const SURFACE_COLORS := {"casca": "#6b5440", "grama": "#ffffff", "pedra": "#9c968c"}

## A plain material for a kind of surface, tinted, shared between callers.
static func _textured(name: String, _scale: float, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s/%s" % [name, tint.to_html()]
	if _plain.has(key):
		return _plain[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(SURFACE_COLORS.get(name, "#ffffff")) * tint
	m.roughness = 0.9
	_plain[key] = m
	return m

static var _noise: NoiseTexture2D

## A tileable grain shared by the ground and the water.
static func _noise_texture() -> NoiseTexture2D:
	if _noise == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.02
		noise.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = noise
	return _noise

static func _water(root: Node3D, h: Dictionary) -> void:
	var lakes := _lakes(h)
	for k in lakes.size():
		var c: Vector2 = lakes[k][0]
		var r: Vector2 = lakes[k][1]
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.05
		disc.radial_segments = 64
		var mesh := MeshInstance3D.new()
		mesh.name = "Lago%d" % k
		mesh.mesh = disc
		mesh.scale = Vector3(r.x, 1.0, r.y)
		mesh.position = Vector3(c.x, water_level(h, k), c.y)
		var material := ShaderMaterial.new()
		material.shader = WATER_SHADER
		material.set_shader_parameter("detail", _noise_texture())
		material.set_shader_parameter("deep", Color("#1f6f8f") if theme() == "orla" else Color("#245f74"))
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)
	_rivers(root, h)

## The rivers across the hole (a strip of water down its valley, past the
## ends where the banks rise over it) and the wooden bridge on the path.
static func _rivers(root: Node3D, h: Dictionary) -> void:
	var list := rivers(h)
	if list.is_empty():
		return
	var wood := _flat("#8a6440")
	var dark_wood := _flat("#5e4329")
	for k in list.size():
		var river: Array = list[k]
		var a: Vector2 = river[0]
		var b: Vector2 = river[1]
		var w := float(river[2])
		var level := float(river[3])
		var run := b - a
		var dir := run.normalized() if run.length() > 0.01 else Vector2(1, 0)
		var strip := PlaneMesh.new()
		strip.size = Vector2(w * 2.0, run.length() + w * 2.0)
		strip.subdivide_depth = 8
		var water := MeshInstance3D.new()
		water.name = "Rio%d" % k
		water.mesh = strip
		var mid := (a + b) * 0.5
		water.position = Vector3(mid.x, level, mid.y)
		water.rotation.y = atan2(dir.x, dir.y)
		var material := ShaderMaterial.new()
		material.shader = WATER_SHADER
		material.set_shader_parameter("detail", _noise_texture())
		material.set_shader_parameter("deep", Color("#2a6f86") if theme() != "vulcao" else Color("#3a6a70"))
		water.material_override = material
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(water)
		# The bridge: a deck along the path, rails, posts down into the water.
		var centre: Vector2 = river[4]
		var way: Vector2 = river[5]
		var half := bridge_half(river)
		var deck_y := level + BRIDGE_DECK
		var bridge := Node3D.new()
		bridge.name = "Ponte%d" % k
		bridge.position = Vector3(centre.x, deck_y, centre.y)
		bridge.rotation.y = atan2(way.x, way.y)
		root.add_child(bridge)
		_box(bridge, Vector3(BRIDGE_WIDTH, 0.22, half * 2.0), Vector3(0, -0.11, 0), wood)
		for side: float in [-1.0, 1.0]:
			var x := side * (BRIDGE_WIDTH * 0.5 - 0.08)
			_box(bridge, Vector3(0.1, 0.1, half * 2.0), Vector3(x, 0.95, 0), dark_wood)
			var posts := int(half * 2.0 / 2.5) + 1
			for n in posts:
				var z := -half + n * (half * 2.0 / maxf(posts - 1, 1))
				_box(bridge, Vector3(0.12, 1.0, 0.12), Vector3(x, 0.45, z), dark_wood)
			# Pillars down into the water, about every 8 m.
			var spans := maxi(1, int(ceil(half * 2.0 / 8.0)))
			for n in range(1, spans):
				var z := -half + n * (half * 2.0 / spans)
				_box(bridge, Vector3(0.3, BRIDGE_DECK + 1.4, 0.3), Vector3(side * (BRIDGE_WIDTH * 0.5 - 0.2), -(BRIDGE_DECK + 1.4) * 0.5, z), dark_wood)

## Glowing trampoline jump pads placed beside Race-mode deep rivers to launch
## athletes across separated mountains.
static func _jumps(root: Node3D, h: Dictionary) -> void:
	var list := jumps(h)
	if list.is_empty():
		return
	var base_mat := _flat("#1f2937", 0.5)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = VISUAL.MINT
	glow_mat.emission_enabled = true
	glow_mat.emission = VISUAL.MINT
	glow_mat.emission_energy_multiplier = 1.4
	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = VISUAL.YELLOW
	arrow_mat.emission_enabled = true
	arrow_mat.emission = VISUAL.YELLOW
	arrow_mat.emission_energy_multiplier = 1.6
	for k in list.size():
		var j: Array = list[k]
		var c: Vector2 = j[0]
		var dir: Vector2 = (j[1] as Vector2).normalized()
		var r := float(j[2])
		var y := height(h, c.x, c.y)
		var pad := Node3D.new()
		pad.name = "Jump%d" % k
		pad.position = Vector3(c.x, y + 0.14, c.y)
		pad.rotation.y = atan2(dir.x, dir.y)
		root.add_child(pad)
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r * 0.92
		cyl.bottom_radius = r
		cyl.height = 0.28
		cyl.radial_segments = 24
		disc.mesh = cyl
		disc.material_override = base_mat
		pad.add_child(disc)
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = r * 0.72
		tor.outer_radius = r * 0.90
		tor.rings = 24
		tor.ring_segments = 8
		ring.mesh = tor
		ring.position.y = 0.16
		ring.scale = Vector3(1.0, 0.4, 1.0)
		ring.material_override = glow_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(ring)
		# Two bright directional chevrons pointing toward the next mountain (+Z in pad local space).
		for s in [-0.6, 0.5]:
			for side: float in [-1.0, 1.0]:
				var bar := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.28, 0.08, 1.15)
				bar.mesh = bm
				bar.position = Vector3(side * 0.36, 0.2, s)
				bar.rotation.y = -side * 0.65
				bar.material_override = arrow_mat
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pad.add_child(bar)

## Molten glowing lava pools (Vulcão do Recanto): lethal to balls and athletes.
static func _lava(root: Node3D, h: Dictionary) -> void:
	var pools: Array = h.get("lava", [])
	for k in pools.size():
		var c: Vector2 = pools[k][0]
		var r: Vector2 = pools[k][1]
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.08
		disc.radial_segments = 48
		var mesh := MeshInstance3D.new()
		mesh.name = "Lava%d" % k
		mesh.mesh = disc
		mesh.scale = Vector3(r.x, 1.0, r.y)
		var y := float(pools[k][2]) if (pools[k] as Array).size() > 2 else _path_height(h, along(h, c.x, c.y).t) - 0.45
		mesh.position = Vector3(c.x, y, c.y)
		var material := ShaderMaterial.new()
		material.shader = LAVA_SHADER
		material.set_shader_parameter("detail", _noise_texture())
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mesh)

## Deep lethal sinkhole pits / chasms with warning basalt rims.
static func _pits(root: Node3D, h: Dictionary) -> void:
	var pits: Array = h.get("pits", [])
	if pits.is_empty():
		return
	var void_mat := StandardMaterial3D.new()
	void_mat.albedo_color = Color("#08050b")
	void_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("#3a2c2b")
	rim_mat.roughness = 0.92
	var warn_mat := StandardMaterial3D.new()
	warn_mat.albedo_color = Color("#ff5a36")
	warn_mat.emission_enabled = true
	warn_mat.emission = Color("#ff3b1f")
	warn_mat.emission_energy_multiplier = 0.75
	for k in pits.size():
		var c: Vector2 = pits[k][0]
		var r := float(pits[k][1])
		var y_rim := 0.25 * (height(h, c.x + r * 1.35, c.y) + height(h, c.x - r * 1.35, c.y) + height(h, c.x, c.y + r * 1.35) + height(h, c.x, c.y - r * 1.35))
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r * 0.86
		torus.outer_radius = r * 1.15
		torus.rings = 32
		torus.ring_segments = 10
		rim.mesh = torus
		rim.scale = Vector3(1.0, 0.55, 1.0)
		rim.position = Vector3(c.x, y_rim + 0.18, c.y)
		rim.material_override = rim_mat
		root.add_child(rim)
		var glow_ring := MeshInstance3D.new()
		var gt := TorusMesh.new()
		gt.inner_radius = r * 0.82
		gt.outer_radius = r * 0.92
		gt.rings = 32
		gt.ring_segments = 6
		glow_ring.mesh = gt
		glow_ring.scale = Vector3(1.0, 0.25, 1.0)
		glow_ring.position = Vector3(c.x, y_rim + 0.28, c.y)
		glow_ring.material_override = warn_mat
		glow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(glow_ring)
		var abyss := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = r * 0.90
		disc.bottom_radius = r * 0.90
		disc.height = 0.15
		disc.radial_segments = 32
		abyss.mesh = disc
		abyss.position = Vector3(c.x, y_rim - 1.35, c.y)
		abyss.material_override = void_mat
		abyss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(abyss)

static func _flat(tone: String, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tone)
	m.roughness = rough
	return m

## Trees: lush multi-cluster canopies, Brazilian Ipê blossoms (yellow & pink),
## pines, and coconut palms by the sea; solid for the ball.
static func _trees(root: Node3D, h: Dictionary) -> void:
	var trunk := _textured("casca", 0.9, Color("#7c5e44"))
	# Rich layered foliage canopies (shaded lower + vibrant sunlit upper).
	var leaves := [_textured("grama", 0.35, Color("#5f9a4b")), _textured("grama", 0.35, Color("#76b458")), _textured("grama", 0.35, Color("#497e3e"))]
	var ipe_yellow := [_textured("grama", 0.35, Color("#f2c229")), _textured("grama", 0.35, Color("#ffd84d")), _textured("grama", 0.35, Color("#d9a11b"))]
	var ipe_pink := [_textured("grama", 0.35, Color("#d95ca6")), _textured("grama", 0.35, Color("#f082c0")), _textured("grama", 0.35, Color("#b84388"))]
	var pine := _textured("grama", 0.5, Color("#3f6f4c"))
	var palm := _textured("grama", 0.6, Color("#7eb856"))
	var palm_trunk := _textured("casca", 1.2, Color("#cfa982"))
	var orla := theme() == "orla"
	for tree in all_trees(h):
		var p: Vector2 = tree.p
		var node := Node3D.new()
		node.position = Vector3(p.x, height(h, p.x, p.y), p.y)
		node.scale = Vector3.ONE * float(tree.size)
		node.rotation.y = fmod(p.x * 1.7 + p.y, TAU)
		var kind := int(tree.kind)
		var seed_i := absi(int(round(p.x * 13.0 + p.y * 7.0)))
		if orla:
			# By the sea: coconut palms only (no pines).
			_palm(node, palm_trunk, palm)
		elif kind == 1:
			_cylinder(node, trunk, 0.18, 0.34, 1.8, 0.9)
			for k in 4:
				var cone := MeshInstance3D.new()
				var shape := CylinderMesh.new()
				shape.top_radius = 0.0
				shape.bottom_radius = 2.15 - k * 0.42
				shape.height = 2.3
				cone.mesh = shape
				cone.position.y = 2.5 + k * 1.15
				cone.material_override = pine
				node.add_child(cone)
		else:
			_cylinder(node, trunk, 0.20, 0.36, 2.5, 1.25)
			var palette: Array = leaves
			if seed_i % 11 == 0:
				palette = ipe_yellow
			elif seed_i % 17 == 0:
				palette = ipe_pink
			var offsets := [
				[Vector3(0.0, 3.7, 0.0), 1.65],
				[Vector3(0.85, 3.1, 0.35), 1.25],
				[Vector3(-0.8, 3.2, -0.4), 1.25],
				[Vector3(0.15, 3.25, -0.85), 1.15],
				[Vector3(-0.25, 4.45, 0.2), 1.10],
			]
			for k in offsets.size():
				var crown := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				var r := float(offsets[k][1])
				sphere.radius = r
				sphere.height = r * 1.6
				sphere.radial_segments = 16
				sphere.rings = 8
				crown.mesh = sphere
				crown.position = offsets[k][0]
				crown.material_override = palette[(k + seed_i) % palette.size()]
				node.add_child(crown)
		root.add_child(node)

static func _cylinder(parent: Node3D, material: Material, top: float, bottom: float, tall: float, y: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = tall
	shape.radial_segments = 8
	mesh.mesh = shape
	mesh.position.y = y
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh

static func _palm(node: Node3D, trunk: Material, leaf: Material) -> void:
	# A leaning trunk of a few pieces, a crown of long leaves.
	var top := Vector3.ZERO
	for k in 4:
		var piece := _cylinder(node, trunk, 0.17, 0.22, 1.4, 0.0)
		piece.position = top + Vector3(0.12 * k, 0.7, 0)
		piece.rotation.z = -0.08 * k
		top += Vector3(0.18 * k * 0.5, 1.35, 0)
	for k in 7:
		var blade := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.5, 0.06, 2.6)
		blade.mesh = box
		blade.material_override = leaf
		var angle := k * TAU / 7.0
		blade.position = top + Vector3(sin(angle), -0.2, cos(angle)) * 1.1
		blade.rotation = Vector3(0.45, angle, 0)
		node.add_child(blade)

static func _rocks(root: Node3D, h: Dictionary) -> void:
	var stone := _textured("pedra", 0.35)
	var dark := _textured("pedra", 0.5, Color("#cfcac2"))
	for rock in h.get("rocks", []):
		var c: Vector2 = rock[0]
		var r := float(rock[1])
		var tall := float(rock[2])
		var node := Node3D.new()
		node.position = Vector3(c.x, height(h, c.x, c.y) - 0.3, c.y)
		for k in 3:
			var piece := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = r * (1.0 - k * 0.22)
			sphere.height = tall * (1.5 - k * 0.3)
			sphere.radial_segments = 10
			sphere.rings = 6
			piece.mesh = sphere
			piece.position = Vector3(0.35 * r * cos(k * 2.3), sphere.height * 0.4, 0.35 * r * sin(k * 2.3))
			piece.rotation.y = k * 1.1
			piece.material_override = stone if k % 2 == 0 else dark
			node.add_child(piece)
		root.add_child(node)

## Tufts of tall grass (and a few flowers) on the rough and past it.
static func _tufts(root: Node3D, h: Dictionary) -> void:
	var rect := _bounds(h)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "tufos")
	var blade := _clump_mesh()
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.use_custom_data = true
	grass.mesh = blade
	var spots: Array = []
	var flowers: Array = []
	# (Dense on the rough: it should look long and tufty next to the fairway.)
	var wanted := int(rect.get_area() / 7.0)
	var shape := _shape(h)
	for k in wanted:
		var x := rng.randf_range(rect.position.x, rect.end.x)
		var z := rng.randf_range(rect.position.y, rect.end.y)
		var where := _along(shape, x, z)
		var kind := _lie(shape, x, z, where)
		# Mostly on the rough; thinner past it, where they would only speckle.
		if kind != "rough" and not (kind == "fora" and rng.randf() < 0.25):
			continue
		# No grass on the city's street and sidewalks.
		if bool(h.get("city", false)) and (kind == "fora" or road_distance(h, x, z) < float((h.road as Array)[2]) + 1.0):
			continue
		var size := rng.randf_range(0.7, 1.4)
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(size, size * rng.randf_range(0.8, 1.5), size)), Vector3(x, _height(shape, x, z, where) - 0.02, z))
		var blade_tint := DUNE_GRASS if kind == "fora" and theme() == "orla" else _color(kind)
		spots.append([t, blade_tint.lightened(rng.randf_range(0.0, 0.15))])
		if kind == "fora" and rng.randf() < 0.12:
			flowers.append(Vector3(x, height(h, x, z) + 0.3, z))
	grass.instance_count = spots.size()
	for k in spots.size():
		grass.set_instance_transform(k, spots[k][0])
		grass.set_instance_custom_data(k, spots[k][1])
	var node := MultiMeshInstance3D.new()
	node.name = "Tufos"
	node.multimesh = grass
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	var petal := SphereMesh.new()
	petal.radius = 0.12
	petal.height = 0.2
	petal.radial_segments = 6
	petal.rings = 3
	var bloom := MultiMesh.new()
	bloom.transform_format = MultiMesh.TRANSFORM_3D
	bloom.use_colors = true
	bloom.mesh = petal
	bloom.instance_count = flowers.size()
	var tones := [Color("#f2d24b"), Color("#f08aa0"), Color("#f4f1e8"), Color("#b98ae0")]
	for k in flowers.size():
		bloom.set_instance_transform(k, Transform3D(Basis(), flowers[k]))
		bloom.set_instance_color(k, tones[k % tones.size()])
	var flower_node := MultiMeshInstance3D.new()
	flower_node.multimesh = bloom
	var petals := StandardMaterial3D.new()
	petals.vertex_color_use_as_albedo = true
	petals.vertex_color_is_srgb = true
	flower_node.material_override = petals
	root.add_child(flower_node)

static var _clump: ArrayMesh

## A clump of grass: a few thin, slightly bent blades around a centre (UV.y
## runs 0 at the root to 1 at the tip, for the wind shader).
static func _clump_mesh() -> ArrayMesh:
	if _clump != null:
		return _clump
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for k in 9:
		var angle := k * TAU / 9.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-out.z, 0, out.x)
		var root := out * rng.randf_range(0.0, 0.08)
		var tall := rng.randf_range(0.22, 0.42)
		var lean := out * rng.randf_range(0.04, 0.12)
		var wide := 0.025
		var a := root - across * wide
		var b := root + across * wide
		var c := root + lean + Vector3.UP * tall
		for v in [[a, 0.0], [c, 1.0], [b, 0.0]]:
			st.set_uv(Vector2(0.5, v[1]))
			st.set_normal((across.cross(Vector3.UP) * -1.0 + Vector3.UP).normalized())
			st.add_vertex(v[0])
	_clump = st.commit()
	return _clump

## The low hedges along the rough's edge: [Vector2 centre, Vector2 the way
## it runs], one every STAKE_STEP m where that really is the edge (not inside
## another leg, never across a street). Always the same.
static func _hedges(h: Dictionary) -> Array:
	var list: Array = []
	var half := float(h.corridor_half)
	for i in range(1, h.path.size()):
		var a: Vector2 = h.path[i - 1]
		var b: Vector2 = h.path[i]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var steps := int((b - a).length() / STAKE_STEP) + 1
		for s in steps:
			for sign in [-1.0, 1.0]:
				var p: Vector2 = a + dir * (s * STAKE_STEP) + side * float(sign) * (half + 0.4)
				# Only where this really is the edge (not inside another leg).
				if lie(h, p.x, p.y) != "fora" or float(along(h, p.x, p.y).d) > half + 2.0:
					continue
				# Never across a street.
				if road_distance(h, p.x, p.y) < float((h.get("road", [0, 0, 0.0]) as Array)[2]) + 3.0:
					continue
				list.append([p + side * float(sign) * 1.6, dir])
	return list

## The edge of the rough: a low hedge (solid for a rolling ball, see
## _grid()). Past it the ground is "mato" (playable); out of bounds is only
## past the drawn ground, so there are no white stakes.
static func _boundary(root: Node3D, h: Dictionary) -> void:
	var hedge := BoxMesh.new()
	hedge.size = Vector3(1.0, 0.9, 1.0)
	var bushes: Array = []
	for piece in _hedges(h):
		var q: Vector2 = piece[0]
		var dir: Vector2 = piece[1]
		bushes.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled(Vector3(1.4, 1.0, HEDGE_LENGTH)), Vector3(q.x, height(h, q.x, q.y) + 0.35, q.y)))
	var hedge_mm := MultiMesh.new()
	hedge_mm.transform_format = MultiMesh.TRANSFORM_3D
	hedge_mm.mesh = hedge
	hedge_mm.instance_count = bushes.size()
	for k in bushes.size():
		hedge_mm.set_instance_transform(k, bushes[k])
	var hedge_node := MultiMeshInstance3D.new()
	hedge_node.name = "CercaViva"
	hedge_node.multimesh = hedge_mm
	hedge_node.material_override = _flat("#6f7d45" if theme() == "orla" else "#2c5a2e")
	root.add_child(hedge_node)

## Ground height guaranteed above the rendered terrain triangle at ([param x], [param z]).
static func _pad_y(h: Dictionary, x: float, z: float, lift: float) -> float:
	return maxf(height(h, x, z), visible_height(h, x, z)) + lift

## Terrain-hugging quad strip helper for boost pads and chevrons.
static func _add_ground_quad(st: SurfaceTool, h: Dictionary, a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2, lift: float) -> void:
	var v0 := Vector3(a0.x, _pad_y(h, a0.x, a0.y, lift), a0.y)
	var v1 := Vector3(a1.x, _pad_y(h, a1.x, a1.y, lift), a1.y)
	var v2 := Vector3(b0.x, _pad_y(h, b0.x, b0.y, lift), b0.y)
	var v3 := Vector3(b1.x, _pad_y(h, b1.x, b1.y, lift), b1.y)
	var n := (v2 - v0).cross(v1 - v0)
	if n.y < 0.0:
		n = -n
	n = n.normalized() if n.length_squared() > 0.00001 else Vector3.UP
	# Ensure CCW upward facing winding in Godot (v0 -> v1 -> v2 or swapped).
	var tri := (v1 - v0).cross(v2 - v0)
	if tri.y >= 0.0:
		for v in [v0, v1, v2, v2, v1, v3]:
			st.set_normal(n)
			st.add_vertex(v)
	else:
		for v in [v0, v2, v1, v1, v2, v3]:
			st.set_normal(n)
			st.add_vertex(v)

## Boost strips: terrain-conforming dark track with glowing yellow chevrons and side rails
## that hug every hill and slope without ever sinking into the ground.
static func _pads(root: Node3D, h: Dictionary) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffd94a")
	glow.emission_enabled = true
	glow.emission = Color("#ffb21f")
	glow.emission_energy_multiplier = 0.85
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var base := _flat("#2c3342", 0.65)
	base.cull_mode = BaseMaterial3D.CULL_DISABLED
	for pad in h.get("pads", []):
		var c: Vector2 = pad[0]
		var dir: Vector2 = (pad[1] as Vector2).normalized()
		var side := Vector2(-dir.y, dir.x)
		var long := float(pad[2])
		var wide := float(pad[3])
		var half_w := wide * 0.5
		var half_l := long * 0.5

		# 1. Terrain-conforming dark deck mesh (sampled every ~0.9m x 4 lanes).
		var deck_st := SurfaceTool.new()
		deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs_l := maxi(8, int(ceil(long / 0.9)))
		var segs_w := 4
		for i in segs_l:
			var l0 := lerpf(-half_l, half_l, float(i) / segs_l)
			var l1 := lerpf(-half_l, half_l, float(i + 1) / segs_l)
			for j in segs_w:
				var w0 := lerpf(-half_w, half_w, float(j) / segs_w)
				var w1 := lerpf(-half_w, half_w, float(j + 1) / segs_w)
				_add_ground_quad(deck_st, h,
					c + dir * l0 + side * w0, c + dir * l0 + side * w1,
					c + dir * l1 + side * w0, c + dir * l1 + side * w1, 0.08)
		var plate := MeshInstance3D.new()
		plate.name = "PistaAceleracao"
		plate.mesh = deck_st.commit()
		plate.material_override = base
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(plate)

		# 2. Glowing yellow side rails + chevrons pointing along dir, hugging the terrain.
		var glow_st := SurfaceTool.new()
		glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rail_w := maxf(0.22, wide * 0.055)
		for edge_sign: float in [-1.0, 1.0]:
			var inner_x: float = edge_sign * (half_w - rail_w)
			var outer_x: float = edge_sign * half_w
			for i in segs_l:
				var l0 := lerpf(-half_l, half_l, float(i) / segs_l)
				var l1 := lerpf(-half_l, half_l, float(i + 1) / segs_l)
				_add_ground_quad(glow_st, h,
					c + dir * l0 + side * inner_x, c + dir * l0 + side * outer_x,
					c + dir * l1 + side * inner_x, c + dir * l1 + side * outer_x, 0.13)

		var arrows := maxi(3, int(long / 2.6))
		var wing_w := wide * 0.36
		var sweep := minf(1.35, wide * 0.24)
		var bar_thick := 0.52
		for k in arrows:
			var tip_l := lerpf(-half_l + 1.8, half_l - 1.2, float(k) / maxf(1.0, float(arrows - 1)))
			for wing_sign: float in [-1.0, 1.0]:
				# Subdivide each chevron wing in 2 steps so it bends over curved crests cleanly.
				for s in 2:
					var t0 := float(s) * 0.5
					var t1 := float(s + 1) * 0.5
					var p_front0: Vector2 = c + dir * (tip_l - sweep * t0) + side * (wing_sign * wing_w * t0)
					var p_front1: Vector2 = c + dir * (tip_l - sweep * t1) + side * (wing_sign * wing_w * t1)
					var p_back0: Vector2 = p_front0 - dir * bar_thick
					var p_back1: Vector2 = p_front1 - dir * bar_thick
					_add_ground_quad(glow_st, h, p_back0, p_back1, p_front0, p_front1, 0.14)
		var chevrons := MeshInstance3D.new()
		chevrons.name = "SetasAceleracao"
		chevrons.mesh = glow_st.commit()
		chevrons.material_override = glow
		chevrons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(chevrons)

## Wind arches: two posts and a hoop, with a soft glow inside it.
static func _rings(root: Node3D, h: Dictionary) -> void:
	var metal := _flat("#d9dde6", 0.35)
	var veil := StandardMaterial3D.new()
	veil.albedo_color = Color(0.65, 0.95, 1.0, 0.18)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	for ring in h.get("rings", []):
		var c: Vector2 = ring[0]
		var lift := float(ring[1])
		var dir: Vector2 = (ring[2] as Vector2).normalized()
		var r := float(ring[3])
		var ground := height(h, c.x, c.y)
		var node := Node3D.new()
		node.position = Vector3(c.x, ground, c.y)
		node.rotation.y = atan2(-dir.x, -dir.y)
		var hoop := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.35
		torus.outer_radius = r
		torus.rings = 48
		hoop.mesh = torus
		hoop.rotation.x = PI / 2.0
		hoop.position.y = lift
		hoop.material_override = metal
		node.add_child(hoop)
		var disc := MeshInstance3D.new()
		var fill := CylinderMesh.new()
		fill.top_radius = r - 0.35
		fill.bottom_radius = r - 0.35
		fill.height = 0.02
		disc.mesh = fill
		disc.rotation.x = PI / 2.0
		disc.position.y = lift
		disc.material_override = veil
		node.add_child(disc)
		for sign in [-1.0, 1.0]:
			var post := _cylinder(node, metal, 0.12, 0.15, lift, lift * 0.5)
			post.position.x = sign * r
		root.add_child(node)

static func _tee_markers(root: Node3D, h: Dictionary) -> void:
	var t := tee(h)
	var forward := Vector3((h.path[1] as Vector2).x - t.x, 0, (h.path[1] as Vector2).y - t.z).normalized()
	var right := forward.cross(Vector3.UP)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#f4c430")
	brass.metallic = 0.72
	brass.roughness = 0.28
	var plinth := _flat("#2b3240", 0.55)
	for sign: float in [-1.0, 1.0]:
		var holder := Node3D.new()
		holder.position = t + right * sign * 2.8
		_cylinder(holder, plinth, 0.16, 0.22, 0.18, 0.09)
		var orb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.17
		sp.height = 0.34
		orb.mesh = sp
		orb.position.y = 0.28
		orb.material_override = brass
		holder.add_child(orb)
		root.add_child(holder)

## The flag: a tall pole and cloth, a light column above the cup and a
## "BURACO" sign that shows through everything, so it reads from the tee.
static func _flag(root: Node3D, h: Dictionary, at := Vector3.INF, label := "▼ BURACO") -> void:
	var p := pin(h) if at == Vector3.INF else at
	var flag := Node3D.new()
	flag.name = "Bandeira" if at == Vector3.INF else "BandeiraTelhado"
	flag.position = p
	root.add_child(flag)
	var cup := MeshInstance3D.new()
	var hole_disc := CylinderMesh.new()
	hole_disc.top_radius = 0.16
	hole_disc.bottom_radius = 0.16
	hole_disc.height = 0.02
	cup.mesh = hole_disc
	cup.position.y = 0.012
	cup.material_override = _flat("#141414")
	flag.add_child(cup)
	var pole := _cylinder(flag, _flat("#f4f4f0", 0.4), 0.045, 0.045, 3.6, 1.8)
	pole.name = "Mastro"
	var cloth := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 0.85)
	cloth.mesh = quad
	cloth.position = Vector3(0.7, 3.15, 0)
	var red := StandardMaterial3D.new()
	red.albedo_color = VISUAL.CORAL
	red.emission_enabled = true
	red.emission = VISUAL.CORAL
	red.emission_energy_multiplier = 0.35
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = red
	cloth.name = "Pano"
	flag.add_child(cloth)
	var beam := MeshInstance3D.new()
	var column := CylinderMesh.new()
	column.top_radius = 0.6
	column.bottom_radius = 0.25
	column.height = 26.0
	column.radial_segments = 12
	beam.mesh = column
	beam.position.y = 16.0
	var light := StandardMaterial3D.new()
	light.albedo_color = Color(1.0, 0.86, 0.35, 0.16)
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = light
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.name = "Facho"
	flag.add_child(beam)
	var sign := Label3D.new()
	sign.name = "Placa"
	sign.text = label
	sign.font_size = 22
	sign.outline_size = 6
	VISUAL.world_label(sign, VISUAL.YELLOW)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.fixed_size = true
	sign.pixel_size = 0.0008
	sign.position.y = 4.6
	flag.add_child(sign)

## The rooftop building: walls with bands of windows, upward glowing markers,
## a bullseye lawn on its flat roof, a bright mint rim and sky beacon, and
## the rooftop cup with a big legible sign from the tee.
static func _rooftop(root: Node3D, h: Dictionary, block: Dictionary) -> void:
	var kit = SCENERY.Kit.new()
	var w := float(block.w)
	var d := float(block.d)
	var tall := float(block.tall)
	var wall := Color("#e9d9c4")
	var glass := Color("#2e4058")
	kit.box(Vector3(0, tall * 0.5 - 1.0, 0), Vector3(w, tall + 2.0, d), wall)
	var floors := int(tall / 3.2)
	for f in range(1, floors):
		var y := f * 3.2 + 0.6
		for face in [[Vector3.BACK, w, d], [Vector3.FORWARD, w, d], [Vector3.RIGHT, d, w], [Vector3.LEFT, d, w]]:
			var normal: Vector3 = face[0]
			kit.panel(normal * float(face[2]) * 0.5 + Vector3.UP * y, normal, float(face[1]) - 1.6, 1.4, glass, 1.0, 0.04)
	# Bright glowing mint/gold trim around the roof edge and a bullseye lawn on top.
	kit.box(Vector3(0, tall - 0.02, 0), Vector3(w + 0.6, 0.45, d + 0.6), VISUAL.MINT)
	kit.box(Vector3(0, tall + 0.24, 0), Vector3(w + 0.3, 0.16, d + 0.3), VISUAL.YELLOW)
	kit.box(Vector3(0, tall + 0.08, 0), Vector3(w - 0.5, 0.08, d - 0.5), Color("#6fd45a"))
	var node: MeshInstance3D = kit.node("PredioTelhado")
	var c: Vector2 = block.c
	var front: Vector2 = block.front
	node.position = Vector3(c.x, height(h, c.x, c.y), c.y)
	node.rotation.y = atan2(front.x, front.y)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(node)
	# Glowing vertical accent strips & roof target rings so it stands out from every angle.
	var glow_mint := StandardMaterial3D.new()
	glow_mint.albedo_color = VISUAL.MINT
	glow_mint.emission_enabled = true
	glow_mint.emission = VISUAL.MINT
	glow_mint.emission_energy_multiplier = 1.15
	var glow_gold := StandardMaterial3D.new()
	glow_gold.albedo_color = VISUAL.YELLOW
	glow_gold.emission_enabled = true
	glow_gold.emission = VISUAL.YELLOW
	glow_gold.emission_energy_multiplier = 1.0
	var pad_r := minf(w, d) * 0.38
	for ring_spec in [[pad_r, glow_gold], [pad_r * 0.62, glow_mint]]:
		var ring_mesh := TorusMesh.new()
		ring_mesh.outer_radius = float(ring_spec[0])
		ring_mesh.inner_radius = maxf(0.3, float(ring_spec[0]) - 0.45)
		ring_mesh.rings = 32
		ring_mesh.ring_segments = 8
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.position = Vector3(0.0, tall + 0.14, 0.0)
		ring.material_override = ring_spec[1]
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(ring)
	# Luminous vertical stripes along the four corners pointing straight up to the roof.
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var strip := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.45, tall, 0.45)
			strip.mesh = sm
			strip.position = Vector3(cx * (w * 0.5 + 0.06), tall * 0.5, cz * (d * 0.5 + 0.06))
			strip.material_override = glow_mint
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(strip)
	# Tall translucent mint sky beacon visible above surrounding skyscrapers from the tee.
	var beacon := MeshInstance3D.new()
	var col := CylinderMesh.new()
	col.top_radius = 1.4
	col.bottom_radius = 0.55
	col.height = 42.0
	col.radial_segments = 16
	beacon.mesh = col
	beacon.position = Vector3(0.0, tall + 21.0, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(VISUAL.MINT.r, VISUAL.MINT.g, VISUAL.MINT.b, 0.22)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beacon.material_override = bmat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(beacon)
	var cup_at := roof_cup(h)
	_flag(root, h, cup_at, "★ TELHADO · JOGUE POR CIMA! ▼")
	var roof_flag := root.get_child(root.get_child_count() - 1)
	var sign := roof_flag.get_node_or_null("Placa") as Label3D
	if sign != null:
		VISUAL.world_label(sign, VISUAL.MINT)
		sign.pixel_size = 0.0012
		sign.position.y = 6.8

## The things that pass across the hole: a paved track under the carts and
## bikes, and a model per mover (moved by place_movers() every frame).
static func _movers(root: Node3D, h: Dictionary) -> void:
	var nodes: Array = []
	var paving := _textured("pedra", 0.6, Color("#d8d2c4"))
	for k in (h.get("movers", []) as Array).size():
		var mover: Array = h.movers[k]
		var kind := String(mover[2])
		if bool(MOVERS.get(kind, MOVERS.carrinho).track):
			root.add_child(_track(h, mover[0], mover[1], paving))
		var node := Node3D.new()
		node.name = "Movel%d" % k
		match kind:
			"capivara":
				_capybara(node)
			"caramelo":
				_caramelo(node)
			"tatu":
				_tatu(node)
			"bicicleta":
				_bike(node)
			"carro":
				_car(node, k)
			"cortador", "varredeira":
				_maintenance_vehicle(node, kind == "varredeira")
			_:
				_cart(node)
		root.add_child(node)
		nodes.append(node)
	root.set_meta("movers", nodes)
	place_movers(root, h)

## Puts the movers of [param root] (a hole built by build()) where the clock
## says, facing the way they go, with a little bob.
static func place_movers(root: Node3D, h: Dictionary) -> void:
	var nodes: Array = root.get_meta("movers", [])
	for k in nodes.size():
		var now := mover_at(h, k, clock)
		var p: Vector2 = now.p
		var node: Node3D = nodes[k]
		var y := height(h, p.x, p.y)
		# Past the hole's ground (cars running on): on the street drawn there.
		var out := _bounds(h)
		if not out.has_point(p):
			var q := Vector2(clampf(p.x, out.position.x, out.end.x), clampf(p.y, out.position.y, out.end.y))
			y = SCENERY.ground(p) + 0.4 * smoothstep(0.0, 20.0, p.distance_to(q))
		node.position = Vector3(p.x, y, p.y)
		node.rotation.y = atan2(-now.dir.x, -now.dir.y)
		var body := node.get_node_or_null("Corpo") as Node3D
		if body != null:
			body.position.y = 0.04 * absf(sin(clock * 9.0 + k))
	SCENERY.animate(root, clock)

## A flat paved band from [param a] to [param b] that follows the ground.
static func _track(h: Dictionary, a: Vector2, b: Vector2, material: Material) -> MeshInstance3D:
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x) * 1.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(1, int(a.distance_to(b) / 1.0))
	var last: Array = []
	for s in steps + 1:
		var p := a.lerp(b, float(s) / steps)
		var row: Array = []
		for q in [p - side, p + side]:
			row.append(Vector3(q.x, height(h, q.x, q.y) + 0.07, q.y))
		if not last.is_empty():
			for v in [last[0], row[0], last[1], last[1], row[0], row[1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		last = row
	var mesh := MeshInstance3D.new()
	mesh.name = "Pista"
	mesh.mesh = st.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	mesh.material_override = material
	parent.add_child(mesh)
	return mesh

static func _wheel(parent: Node3D, at: Vector3, radius: float, material: Material) -> void:
	var wheel := _cylinder(parent, material, radius, radius, 0.14, 0.0)
	wheel.position = at
	wheel.rotation.z = PI / 2.0

## Static obstacles match the radius and height used by the ball query.
static func _course_props(root: Node3D, h: Dictionary) -> void:
	var straw := _flat("#c49a4f", 0.94)
	var strap := _flat("#705233", 0.85)
	var coral := _flat("#e46c52", 0.42)
	var white := _flat("#fff0d5", 0.56)
	var rubber := _flat("#273443", 0.8)
	var mint := _flat("#4dce9d", 0.4)
	for prop in h.get("props", []):
		var spot: Vector2 = prop[0]
		var kind: String = prop[1]
		var node := Node3D.new()
		root.add_child(node)
		node.position = Vector3(spot.x, height(h, spot.x, spot.y), spot.y)
		match kind:
			"fardos":
				_box(node, Vector3(2.25, 0.75, 1.65), Vector3(0, 0.375, 0), straw)
				_box(node, Vector3(1.75, 0.60, 1.55), Vector3(0, 1.05, 0), straw)
				for x in [-0.64, 0.64]:
					_box(node, Vector3(0.06, 0.61, 1.56), Vector3(x, 1.05, 0), strap)
			"barris":
				for x in [-0.53, 0.53]:
					_cylinder(node, coral, 0.54, 0.54, 1.65, 0.825).position.x = x
					_cylinder(node, white, 0.55, 0.55, 0.25, 1.07).position.x = x
			"rebatedor":
				_cylinder(node, rubber, 1.24, 1.24, 0.2, 0.10)
				_cylinder(node, rubber, 1.19, 1.19, 0.55, 0.46)
				_cylinder(node, mint, 1.25, 1.25, 0.16, 0.75)
				_cylinder(node, white, 0.63, 0.63, 0.09, 0.855)

static func _maintenance_vehicle(node: Node3D, sweeper: bool) -> void:
	var paint := _flat("#ed8755" if sweeper else "#76a53a", 0.52)
	var dark := _flat("#272b36", 0.76)
	var glass := _flat("#9fc0d2", 0.24)
	_box(node, Vector3(1.35, 0.48, 1.9), Vector3(0, 0.54, 0), paint)
	_box(node, Vector3(0.86, 0.56, 0.72), Vector3(0, 1.0, 0.28), glass if sweeper else dark)
	if sweeper:
		_box(node, Vector3(0.99, 0.12, 0.88), Vector3(0, 1.57, 0.28), paint)
		_cylinder(node, dark, 0.42, 0.42, 0.16, 0.16).position.z = -0.92
	else:
		_box(node, Vector3(1.5, 0.22, 0.70), Vector3(0, 0.23, -0.79), paint)
	for x in [-0.69, 0.69]:
		for z in [-0.62, 0.63]:
			_wheel(node, Vector3(x, 0.28, z), 0.28, dark)

## A golf cart: white body, green canopy on four posts, black wheels.
static func _cart(node: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Corpo"
	node.add_child(body)
	var white := _flat("#f1efe6", 0.5)
	var canopy := _flat("#2f8f5b", 0.7)
	var dark := _flat("#22252c", 0.8)
	_box(body, Vector3(1.3, 0.5, 2.4), Vector3(0, 0.55, 0), white)
	_box(body, Vector3(1.2, 0.35, 0.7), Vector3(0, 0.95, 0.25), _flat("#3a4660", 0.6))
	_box(body, Vector3(1.4, 0.08, 2.3), Vector3(0, 1.85, 0.05), canopy)
	for x in [-0.6, 0.6]:
		for z in [-0.9, 1.0]:
			_cylinder(body, white, 0.03, 0.03, 1.1, 1.3).position = Vector3(x, 1.3, z)
	_box(body, Vector3(1.1, 0.5, 0.06), Vector3(0, 1.3, -0.95), _flat("#bfe3ef", 0.1))
	for x in [-0.62, 0.62]:
		for z in [-0.8, 0.8]:
			_wheel(node, Vector3(x, 0.24, z), 0.24, dark)

## A capybara: a round brown body, a blocky head, small ears and legs.
static func _capybara(node: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Corpo"
	node.add_child(body)
	var fur := _flat("#8a5f3c", 1.0)
	var darker := _flat("#5e3f27", 1.0)
	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.32
	capsule.height = 1.15
	torso.mesh = capsule
	torso.rotation.x = PI / 2.0
	torso.position = Vector3(0, 0.5, 0.05)
	torso.material_override = fur
	body.add_child(torso)
	_box(body, Vector3(0.36, 0.34, 0.42), Vector3(0, 0.66, -0.62), fur)
	_box(body, Vector3(0.3, 0.2, 0.12), Vector3(0, 0.6, -0.86), darker)
	for x in [-0.13, 0.13]:
		_box(body, Vector3(0.08, 0.1, 0.06), Vector3(x, 0.88, -0.5), darker)
		_box(body, Vector3(0.05, 0.05, 0.02), Vector3(x * 1.2, 0.74, -0.84), _flat("#111111"))
		for z in [-0.3, 0.35]:
			_box(node, Vector3(0.1, 0.25, 0.1), Vector3(x * 1.6, 0.12, z), darker)

## Vira-lata caramelo: golden-tan Brazilian street dog with floppy ears, red collar and wagging tail.
static func _caramelo(node: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Corpo"
	node.add_child(body)
	var fur := _flat("#d48c3b", 0.92)
	var belly := _flat("#ecd0a1", 0.95)
	var dark := _flat("#4a2d18", 0.95)
	var collar := _flat("#e2483d", 0.5)
	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.22
	capsule.height = 0.92
	torso.mesh = capsule
	torso.rotation.x = PI / 2.0
	torso.position = Vector3(0, 0.48, 0.04)
	torso.material_override = fur
	body.add_child(torso)
	_box(body, Vector3(0.24, 0.14, 0.52), Vector3(0, 0.35, 0.04), belly)
	# Neck + collar + head + snout
	_box(body, Vector3(0.22, 0.24, 0.22), Vector3(0, 0.64, -0.34), fur)
	_box(body, Vector3(0.25, 0.07, 0.25), Vector3(0, 0.58, -0.34), collar)
	_box(body, Vector3(0.28, 0.26, 0.32), Vector3(0, 0.78, -0.44), fur)
	_box(body, Vector3(0.18, 0.14, 0.20), Vector3(0, 0.72, -0.66), fur)
	_box(body, Vector3(0.08, 0.06, 0.06), Vector3(0, 0.75, -0.76), _flat("#151518"))
	# Floppy ears & eyes
	for x in [-0.14, 0.14]:
		var ear := _box(body, Vector3(0.07, 0.18, 0.12), Vector3(x, 0.80, -0.38), dark)
		ear.rotation.z = x * 2.2
		_box(body, Vector3(0.05, 0.05, 0.02), Vector3(x * 0.65, 0.82, -0.61), _flat("#111111"))
	# Curled happy tail
	var tail := _box(body, Vector3(0.08, 0.34, 0.08), Vector3(0, 0.66, 0.48), fur)
	tail.rotation.x = 0.55
	for x in [-0.13, 0.13]:
		for z in [-0.26, 0.28]:
			_box(node, Vector3(0.09, 0.34, 0.09), Vector3(x, 0.17, z), fur)

## Tatu-bola: armored banded armadillo that trots across fairways and bounces balls off its shell.
static func _tatu(node: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Corpo"
	node.add_child(body)
	var shell := _flat("#6f6050", 0.78)
	var band := _flat("#4a3f34", 0.85)
	var skin := _flat("#a88b6e", 0.92)
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.36
	sphere.height = 0.60
	dome.mesh = sphere
	dome.scale = Vector3(1.0, 0.85, 1.35)
	dome.position = Vector3(0, 0.36, 0.04)
	dome.material_override = shell
	body.add_child(dome)
	for z: float in [-0.16, 0.02, 0.20]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.27
		torus.outer_radius = 0.34
		torus.rings = 16
		torus.ring_segments = 8
		ring.mesh = torus
		ring.rotation.x = PI * 0.5
		ring.scale = Vector3(1.06, 0.28, 0.88)
		ring.position = Vector3(0, 0.36, z)
		ring.material_override = band
		body.add_child(ring)
	# Pointed snout + ears + armored tail
	_box(body, Vector3(0.20, 0.18, 0.30), Vector3(0, 0.28, -0.48), skin)
	for x in [-0.10, 0.10]:
		_box(body, Vector3(0.06, 0.14, 0.06), Vector3(x, 0.42, -0.38), skin)
		for z in [-0.20, 0.24]:
			_box(node, Vector3(0.09, 0.18, 0.09), Vector3(x * 1.6, 0.09, z), band)
	var tail := _box(body, Vector3(0.10, 0.10, 0.42), Vector3(0, 0.18, 0.56), band)
	tail.rotation.x = -0.22

## A bicycle and its rider in a bright shirt.
static func _bike(node: Node3D) -> void:
	var body := Node3D.new()
	body.name = "Corpo"
	node.add_child(body)
	var frame := _flat("#e2483d", 0.4)
	var tyre := _flat("#1d1f24", 0.8)
	for z in [-0.55, 0.55]:
		var wheel := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.28
		torus.outer_radius = 0.34
		wheel.mesh = torus
		wheel.rotation.z = PI / 2.0
		wheel.position = Vector3(0, 0.34, z)
		wheel.material_override = tyre
		node.add_child(wheel)
	_box(body, Vector3(0.05, 0.05, 1.0), Vector3(0, 0.55, 0), frame)
	_box(body, Vector3(0.05, 0.4, 0.05), Vector3(0, 0.72, 0.25), frame)
	_box(body, Vector3(0.5, 0.04, 0.04), Vector3(0, 0.95, -0.45), _flat("#c9ccd3", 0.3))
	var shirt := _flat("#58b6c9", 0.8)
	var skin := _flat("#c98d62", 0.8)
	_box(body, Vector3(0.36, 0.55, 0.26), Vector3(0, 1.2, 0.08), shirt).rotation.x = -0.35
	var head := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.14
	ball.height = 0.28
	head.mesh = ball
	head.position = Vector3(0, 1.6, -0.08)
	head.material_override = skin
	body.add_child(head)
	_box(body, Vector3(0.3, 0.1, 0.3), Vector3(0, 1.72, -0.08), _flat("#f4d35e", 0.6))
	for x in [-0.12, 0.12]:
		_box(body, Vector3(0.1, 0.5, 0.1), Vector3(x, 0.72, 0.1), _flat("#2a2d36", 0.8))

## A car: a body in one of a few colours (by [param k]), the glass cabin,
## lights front (-z, the way it goes) and back, four wheels.
static func _car(node: Node3D, k: int) -> void:
	var body := Node3D.new()
	body.name = "Corpo"
	node.add_child(body)
	var paints := ["#d9352b", "#f4f1e8", "#2f78c4", "#f4d35e", "#3a3c42", "#7cc26a", "#c9ccd3"]
	var paint := _flat(paints[k % paints.size()], 0.35)
	var dark := _flat("#1d1f24", 0.8)
	_box(body, Vector3(1.8, 0.65, 4.3), Vector3(0, 0.62, 0), paint)
	_box(body, Vector3(1.6, 0.55, 2.2), Vector3(0, 1.22, 0.25), _flat("#1f2a36", 0.1))
	_box(body, Vector3(1.64, 0.08, 1.9), Vector3(0, 1.52, 0.3), paint)
	_box(body, Vector3(1.84, 0.12, 4.34), Vector3(0, 0.34, 0), dark)
	for x in [-0.6, 0.6]:
		_box(body, Vector3(0.38, 0.16, 0.05), Vector3(x, 0.78, -2.16), _flat("#fff6d0", 0.2))
		_box(body, Vector3(0.38, 0.14, 0.05), Vector3(x, 0.8, 2.16), _flat("#c8231b", 0.3))
	for x in [-0.9, 0.9]:
		for z in [-1.35, 1.35]:
			_wheel(node, Vector3(x, 0.33, z), 0.33, dark)

## The city of a city hole: its buildings (the scenery's towers, fitted to
## each footprint of blocks()), the street's lane marks and zebra crossings,
## street lights along it and traffic lights at the crossroads.
static func _downtown(root: Node3D, h: Dictionary) -> void:
	var placed := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(h.name) + "fachadas")
	var top_block := roof_block(h)
	for block in blocks(h):
		var tall := float(block.tall)
		var kind := "torre%d" % rng.randi_range(0, 7) if tall > 30.0 else "predio%d" % rng.randi_range(0, 3)
		if not top_block.is_empty() and is_same(block, top_block):
			_rooftop(root, h, block)
			continue
		var box: AABB = SCENERY._proto(kind).get_aabb()
		var front: Vector2 = block.front
		var c: Vector2 = block.c
		var size := Vector3(float(block.w) / maxf(box.size.x - 0.4, 1.0), tall / maxf(box.end.y, 1.0), float(block.d) / maxf(box.size.z - 1.6, 1.0))
		var basis := Basis(Vector3.UP, atan2(front.x, front.y)) * Basis.from_scale(size)
		var tint := Color(String(SCENERY.TOWER_TINTS[rng.randi_range(0, SCENERY.TOWER_TINTS.size() - 1)]))
		if not placed.has(kind):
			placed[kind] = []
		placed[kind].append([Transform3D(basis, Vector3(c.x, height(h, c.x, c.y) - 0.1, c.y)), tint])
	for kind in placed:
		var node: MultiMeshInstance3D = SCENERY._instances(kind, placed[kind])
		node.name = "Predios_%s" % kind
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(node)
	var road: Array = h.get("road", [])
	if road.is_empty():
		return
	var rect := _bounds(h)
	var half_play := float(h.corridor_half)
	var kit = SCENERY.Kit.new()
	var a: Vector2 = road[0]
	var b: Vector2 = road[1]
	var half := float(road[2])
	var dir := (b - a).normalized()
	var across := Vector2(-dir.y, dir.x)
	var white := Color("#eeeae0")
	var yellow := Color("#f2c230")
	var lift := 0.03
	# Lane marks: the dashed yellow middle, white edges (the scenery draws the
	# street on past the hole).
	var s := 0.0
	while s < a.distance_to(b):
		var p := a + dir * s
		var q := a + dir * (s + 3.0)
		if rect.has_point(p) and rect.has_point(q):
			var ya := height(h, p.x, p.y) + lift
			var yb := height(h, q.x, q.y) + lift
			if int(s / 3.0) % 2 == 0:
				kit.strip(p, q, ya, yb, across, -0.12, 0.12, yellow)
			kit.strip(p, q, ya, yb, across, half - 0.55, half - 0.3, white)
			kit.strip(p, q, ya, yb, across, -half + 0.3, -half + 0.55, white)
		s += 3.0
	# Zebra crossings beside each crossroads (where the street meets a leg),
	# and traffic lights at their corners, only out of play.
	var dark := Color("#2d2f35")
	for corner in h.path:
		var j: Vector2 = a + dir * clampf((corner - a).dot(dir), 0.0, a.distance_to(b))
		if j.distance_to(corner) > half + 2.0:
			continue
		for sign in [-1.0, 1.0]:
			var mid: Vector2 = j + dir * float(sign) * (half_play + 5.0)
			if float(along(h, mid.x, mid.y).d) < half_play + 2.0 or not rect.has_point(mid):
				continue
			var y := height(h, mid.x, mid.y) + lift
			var k := -half + 0.6
			while k < half - 0.6:
				kit.strip(mid - dir * 2.0, mid + dir * 2.0, y, y, across, k, k + 0.6, white)
				k += 1.2
			for side in [-1.0, 1.0]:
				var post: Vector2 = mid - dir * float(sign) * 2.6 + across * float(side) * (half + 1.2)
				var base := Vector3(post.x, height(h, post.x, post.y), post.y)
				kit.cylinder(base, 0.1, 3.6, 6, dark)
				var head := base + Vector3.UP * 3.3 + Vector3(-across.x, 0, -across.y) * float(side) * 0.1
				kit.box(head, Vector3(0.4, 1.2, 0.4), dark)
				var face := Vector3(dir.x, 0, dir.y) * float(sign)
				for l in 3:
					kit.panel(head + Vector3.UP * (0.38 - l * 0.38), face, 0.26, 0.26, [Color("#e0443a"), Color("#f2c230"), Color("#4ccf6a")][l], 1.0, 0.21)
	# Street lights, flowering stone planters, and urban benches along both sides, out of play.
	var planter_stone := Color("#c4bdb0")
	var bench_wood := Color("#9d6b3b")
	var blossom_tones := [Color("#f5c82e"), Color("#df62ab"), Color("#5ea04a")]
	s = 0.0
	var idx_lamp := 0
	while s < a.distance_to(b):
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = a + dir * (s + (15.0 if side > 0.0 else 0.0)) + across * side * (half + 2.2)
			if not rect.has_point(p) or float(along(h, p.x, p.y).d) < half_play + 3.0:
				continue
			var base := Vector3(p.x, height(h, p.x, p.y), p.y)
			var inward := Vector3(-across.x, 0, -across.y) * side
			kit.cylinder(base, 0.12, 8.0, 6, dark)
			kit.box(base + Vector3.UP * 8.0 + inward * 1.1, Vector3(0.18, 0.12, 0.18) + Vector3(absf(inward.x), 0, absf(inward.z)) * 2.0, dark)
			kit.box(base + Vector3.UP * 7.85 + inward * 2.0, Vector3(0.55, 0.14, 0.55), Color("#fff2cc"), 1.0)
			# Decorative planter with blooming urban shrub/tree beside alternate streetlights.
			var planter_p := p + dir * 7.0
			if rect.has_point(planter_p) and float(along(h, planter_p.x, planter_p.y).d) >= half_play + 3.5:
				var pb := Vector3(planter_p.x, height(h, planter_p.x, planter_p.y), planter_p.y)
				kit.box(pb + Vector3.UP * 0.35, Vector3(1.5, 0.7, 1.5), planter_stone)
				var bloom: Color = blossom_tones[(idx_lamp + (1 if side > 0.0 else 0)) % blossom_tones.size()]
				kit.cylinder(pb + Vector3.UP * 0.6, 0.14, 2.2, 6, Color("#6b5039"))
				kit.box(pb + Vector3.UP * 2.7, Vector3(2.2, 1.8, 2.2), bloom)
			# Park bench tucked along the sidewalk edge.
			var bench_p := p - dir * 6.5
			if idx_lamp % 2 == 0 and rect.has_point(bench_p) and float(along(h, bench_p.x, bench_p.y).d) >= half_play + 3.5:
				var bb := Vector3(bench_p.x, height(h, bench_p.x, bench_p.y), bench_p.y)
				kit.box(bb + Vector3.UP * 0.45, Vector3(2.0, 0.12, 0.65), bench_wood)
				kit.box(bb + Vector3.UP * 0.82 - inward * 0.28, Vector3(2.0, 0.42, 0.10), bench_wood)
		s += 30.0
		idx_lamp += 1
	root.add_child(kit.node("Rua"))
