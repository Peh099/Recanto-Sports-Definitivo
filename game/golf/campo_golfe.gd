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
	"capivara": {"r": 0.8, "top": 0.9, "speed": 1.3, "track": false},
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
]

## The courses: {id, name, theme, holes}.
const COURSES := [
	{"id": "morro", "name": "Morro do Recanto", "theme": "morro", "holes": MORRO},
	{"id": "orla", "name": "Orla do Recanto", "theme": "orla", "holes": ORLA},
	{"id": "centro", "name": "Centro do Recanto", "theme": "centro", "holes": CENTRO},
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
## Heights (m) the rooftop building may have.
const ROOF_TALL := Vector2(16.0, 34.0)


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
const SHAPE_SCALE := 1.50
const CURVES := {
	"Mirante": [38.0, 2, 1.78], "Ladeira": [55.0, 1, 1.45], "Terraços": [62.0, 2, 1.28], "Varanda": [-58.0, 1, 1.45],
	"Caixa d'Água": [-56.0, 1, 1.65], "Beco": [58.0, 1, 1.42], "Laje": [-66.0, 2, 1.20], "Ribanceira": [48.0, 1, 1.95],
	"Volta pra Casa": [-58.0, 1, 1.35],
	"Quiosque": [-58.0, 1, 1.45], "Duna": [56.0, 1, 1.65], "Píer": [55.0, 1, 1.45], "Esquina": [0.0, 0, 1.12],
	"Coqueiral": [-62.0, 2, 1.40], "Pôr do Sol": [62.0, 1, 1.24],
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
	var key := "%s%s" % [id, "/caos" if roof else ""]
	if not _shaped_holes.has(key):
		var list: Array = []
		for h in COURSES[_course].holes:
			list.append(_with_course_props(shaped(h), list.size(), id, roof))
		_shaped_holes[key] = list
	return _shaped_holes[key]

## Place hazards along the final course path so the layouts stay consistent
## in local matches and on LAN, including the bent holes. In Chaos mode
## ([param chaos_on]), adds denser fairway bumpers, extra movers/capybaras,
## mud traps and mid-air wind arches so full-power drives cannot skip events.
static func _with_course_props(h: Dictionary, index: int, course_id: String, chaos_on := false) -> Dictionary:
	var out := h.duplicate(true)
	out["props"] = []
	out["movers"] = (out.get("movers", []) as Array).duplicate(true)
	var side_sign := 1.0 if index % 2 == 0 else -1.0
	var prop_fracs: Array = [0.18, 0.30, 0.44, 0.58, 0.72, 0.84] if chaos_on else [0.24, 0.48, 0.75]
	var kinds := ["rebatedor", "barris", "fardos"] if chaos_on else ["fardos", "barris", "rebatedor"]
	for i in prop_fracs.size():
		var section := _path_section(out.path, float(prop_fracs[i]))
		var offset := (2.8 + float(i % 3) * 1.9) if chaos_on else (8.0 + float(i) * 2.0)
		for side in [side_sign, -side_sign]:
			var spot: Vector2 = section[0] + section[1] * side * offset
			if _prop_spot_open(out, spot):
				out.props.append([spot, kinds[(i + index) % kinds.size()]])
				break
		side_sign *= -1.0
	var mover_fracs: Array = [0.22, 0.40, 0.58, 0.76] if chaos_on else [0.35, 0.63]
	var mover_span := 14.5 if chaos_on else 12.0
	for i in mover_fracs.size():
		for shift in [0.0, -0.05, 0.05, -0.10, 0.10]:
			var section := _path_section(out.path, float(mover_fracs[i]) + shift)
			var a: Vector2 = section[0] - section[1] * mover_span
			var b: Vector2 = section[0] + section[1] * mover_span
			var clear := true
			for step in 9:
				if not _prop_spot_open(out, a.lerp(b, step / 8.0)):
					clear = false
					break
			if clear:
				var kind := "varredeira" if (i == 1 or course_id == "centro") else "cortador"
				if chaos_on:
					if course_id == "centro":
						kind = "varredeira" if i % 2 == 0 else "bicicleta"
					elif i == 2:
						kind = "capivara"
					elif i == 3:
						kind = "bicicleta" if course_id == "orla" else "carrinho"
				out.movers.append([a, b, kind, float((index * 7 + i * 13) % 24)])
				break
	if chaos_on:
		out["rings"] = (out.get("rings", []) as Array).duplicate(true)
		var ring_side := 1.0 if index % 2 == 0 else -1.0
		for frac in [0.32, 0.64]:
			var section := _path_section(out.path, float(frac))
			var center: Vector2 = section[0]
			var across: Vector2 = section[1]
			var forward := Vector2(across.y, -across.x).normalized()
			var near_existing := false
			for existing in out.rings:
				if center.distance_to(existing[0]) < 24.0:
					near_existing = true
					break
			if not near_existing and center.distance_to(out.path[0]) > 28.0 and center.distance_to(out.path[out.path.size() - 1]) > 28.0:
				# Crosswind aerial ring: bends even high full-power drives!
				var gust := (across * ring_side * 0.85 - forward * 0.45).normalized()
				out.rings.append([center, 7.5, gust, 9.5])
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
	for key in ["bunkers", "trees", "rocks", "mounds", "mud"]:
		for item in out.get(key, []):
			item[0] = warp.call(item[0])
	for lake in out.get("lakes", []):
		var r: Vector2 = lake[1]
		var c: Vector2 = lake[0]
		lake[0] = Vector2(c.x, c.y * stretch) if r.y * stretch > SEA_LAKE else warp.call(c)
		lake[1] = Vector2(r.x, r.y * stretch)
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
	var mound_c := PackedVector2Array()
	var mound_r := PackedFloat32Array()
	var mound_h := PackedFloat32Array()
	var bunker_c := PackedVector2Array()
	var bunker_r := PackedFloat32Array()
	var mud_c := PackedVector2Array()
	var mud_r := PackedFloat32Array()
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
	var key := "%s/%s" % [String(COURSES[_course].id), String(h.name)]
	var s: Shape = _shapes.get(key)
	# A hole made up by a caller (tests) under a known name: its own shape.
	if s == null or s.path.size() != (h.path as Array).size() or s.path[s.path.size() - 1] != h.path[h.path.size() - 1]:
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

static func _path_y(s: Shape, t: float) -> float:
	var hs := s.heights
	var f := clampf(t, 0.0, 1.0) * (hs.size() - 1)
	var i := mini(int(f), hs.size() - 2)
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
	var y := _path_y(s, w.y)
	# Rolling swells (flattened around the water, so lakes stay bowls), the
	# hole's mounds, and the land rising past the rough (the hill, the dunes).
	var lake := _lake_in(s, x, z)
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
	if not s.city:
		y += maxf(0.0, w.x - s.corridor * 0.7) * 0.16
	# The tee box is flat.
	var tee_w := 1.0 - smoothstep(TEE_RADIUS, TEE_RADIUS + GREEN_BLEND, p.distance_to(s.tee))
	y = lerpf(y, s.heights[0], tee_w)
	# The green: a tilted plane, blended into the ground around it.
	var to_pin := p - s.pin
	var green_w := 1.0 - smoothstep(s.green_radius, s.green_radius + GREEN_BLEND, to_pin.length())
	var green_y := s.heights[s.heights.size() - 1] + s.green_slope.dot(to_pin)
	y = lerpf(y, green_y, green_w)
	# Bunkers sink, with a little lip; mud sits in a shallow dip.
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
	# Lakes are bowls.
	if lake < 1.6:
		y -= 1.4 * (1.0 - smoothstep(0.6, 1.6, lake))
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
	var c: Vector2 = lakes[clampi(lake_index, 0, lakes.size() - 1)][0]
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
	for k in s.bunker_c.size():
		if p.distance_to(s.bunker_c[k]) <= s.bunker_r[k]:
			return "bunker"
	for k in s.mud_c.size():
		if p.distance_to(s.mud_c[k]) <= s.mud_r[k]:
			return "lama"
	if _lake_in(s, x, z) < 1.0:
		return "agua"
	if p.distance_to(s.tee) <= TEE_RADIUS:
		return "tee"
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
	var last: Array = _last
	if is_same(last[0], h) and last.size() > 2 and bool(last[2]) == roof:
		return last[1]
	var key := "%s/%s%s" % [String(COURSES[_course].id), String(h.name), "/telhado" if roof else ""]
	if _grids.has(key):
		_last = [h, _grids[key], roof]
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
	_last = [h, grid, roof]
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
	"asfalto": Color("#4b4d53"), "calcada": Color("#b3ada0"),
}
## What the terrain shader blends per kind: [fine cut, sand, mud, wild,
## paving] (spatial_env_golf_terrain.gdshader).
const SURFACES := {
	"tee": [0.55, 0.0, 0.0, 0.0], "fairway": [0.45, 0.0, 0.0, 0.0], "fairway_b": [0.45, 0.0, 0.0, 0.0],
	"rough": [0.0, 0.0, 0.0, 0.0], "fora": [0.0, 0.0, 0.0, 1.0], "bunker": [0.0, 1.0, 0.0, 0.0],
	"green": [1.0, 0.0, 0.0, 0.0], "franja": [0.7, 0.0, 0.0, 0.0], "lama": [0.0, 0.0, 1.0, 0.0], "agua": [0.0, 0.0, 0.7, 0.0],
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
	if theme() == "orla" and ORLA_COLORS.has(kind):
		return ORLA_COLORS[kind]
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
	_trees(root, h)
	_rocks(root, h)
	_course_props(root, h)
	_tufts(root, h)
	_boundary(root, h)
	_pads(root, h)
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

static func _flat(tone: String, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tone)
	m.roughness = rough
	return m

## Trees: round ones, pines and (by the sea) palms; solid for the ball.
static func _trees(root: Node3D, h: Dictionary) -> void:
	var trunk := _textured("casca", 0.9)
	# Leafy crowns, tinted per tree.
	var leaves := [_textured("grama", 0.35, Color("#7fae6a")), _textured("grama", 0.35, Color("#8fbf6f")), _textured("grama", 0.35, Color("#6a9a5c"))]
	var pine := _textured("grama", 0.5, Color("#557a5c"))
	var palm := _textured("grama", 0.6, Color("#a3c77a"))
	var palm_trunk := _textured("casca", 1.2, Color("#d6c2a0"))
	var orla := theme() == "orla"
	for tree in all_trees(h):
		var p: Vector2 = tree.p
		var node := Node3D.new()
		node.position = Vector3(p.x, height(h, p.x, p.y), p.y)
		node.scale = Vector3.ONE * float(tree.size)
		node.rotation.y = fmod(p.x * 1.7 + p.y, TAU)
		var kind := int(tree.kind)
		if orla:
			# By the sea: coconut palms only (no pines).
			_palm(node, palm_trunk, palm)
		elif kind == 1:
			_cylinder(node, trunk, 0.2, 0.28, 1.6, 0.8)
			for k in 3:
				var cone := MeshInstance3D.new()
				var shape := CylinderMesh.new()
				shape.top_radius = 0.0
				shape.bottom_radius = 2.0 - k * 0.5
				shape.height = 2.4
				cone.mesh = shape
				cone.position.y = 2.6 + k * 1.3
				cone.material_override = pine
				node.add_child(cone)
		else:
			_cylinder(node, trunk, 0.22, 0.3, 2.4, 1.2)
			for k in 3:
				var crown := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				sphere.radius = 1.6 - k * 0.3
				sphere.height = sphere.radius * 1.7
				sphere.radial_segments = 16
				sphere.rings = 8
				crown.mesh = sphere
				crown.position = Vector3(0.5 * cos(k * 2.1), 3.0 + k * 1.1, 0.5 * sin(k * 2.1))
				crown.material_override = leaves[(k + int(p.x)) % leaves.size()]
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

## Boost strips: yellow chevrons on the ground pointing along the push.
static func _pads(root: Node3D, h: Dictionary) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#ffd23f")
	glow.emission_enabled = true
	glow.emission = Color("#ffb21f")
	glow.emission_energy_multiplier = 0.6
	var base := _flat("#3b4152", 0.8)
	for pad in h.get("pads", []):
		var c: Vector2 = pad[0]
		var dir: Vector2 = (pad[1] as Vector2).normalized()
		var long := float(pad[2])
		var wide := float(pad[3])
		var node := Node3D.new()
		node.position = Vector3(c.x, height(h, c.x, c.y) + 0.03, c.y)
		node.rotation.y = atan2(-dir.x, -dir.y)
		var plate := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(wide, 0.04, long)
		plate.mesh = box
		plate.material_override = base
		node.add_child(plate)
		var arrows := int(long / 3.0)
		for k in arrows:
			for sign in [-1.0, 1.0]:
				var bar := MeshInstance3D.new()
				var piece := BoxMesh.new()
				piece.size = Vector3(wide * 0.42, 0.05, 0.45)
				bar.mesh = piece
				bar.material_override = glow
				bar.position = Vector3(sign * wide * 0.18, 0.03, long * 0.5 - 1.5 - k * 3.0 + wide * 0.12)
				bar.rotation.y = -sign * 0.55
				node.add_child(bar)
		# Each strip follows the ground's height along it.
		node.position.y = height(h, c.x, c.y) + 0.03
		root.add_child(node)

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
	var m := _flat("#ffd23f", 0.5)
	for sign in [-1.0, 1.0]:
		var marker := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = Vector3(0.35, 0.3, 0.35)
		marker.mesh = block
		marker.position = t + right * sign * 2.8 + Vector3.UP * 0.15
		marker.material_override = m
		root.add_child(marker)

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
	# Street lights along both sides, out of play.
	s = 0.0
	while s < a.distance_to(b):
		for side in [-1.0, 1.0]:
			var p: Vector2 = a + dir * (s + (15.0 if side > 0.0 else 0.0)) + across * float(side) * (half + 2.2)
			if not rect.has_point(p) or float(along(h, p.x, p.y).d) < half_play + 3.0:
				continue
			var base := Vector3(p.x, height(h, p.x, p.y), p.y)
			var inward := Vector3(-across.x, 0, -across.y) * float(side)
			kit.cylinder(base, 0.12, 8.0, 6, dark)
			kit.box(base + Vector3.UP * 8.0 + inward * 1.1, Vector3(0.18, 0.12, 0.18) + Vector3(absf(inward.x), 0, absf(inward.z)) * 2.0, dark)
			kit.box(base + Vector3.UP * 7.85 + inward * 2.0, Vector3(0.5, 0.12, 0.5), Color("#fff4d6"), 1.0)
		s += 30.0
	root.add_child(kit.node("Rua"))
