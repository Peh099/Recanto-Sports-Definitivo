extends RefCounted
## The five volleyball venues (design/gdd/volei-caos.md): builder script,
## environment and court colours, as they render by default.

const SKY_DAY := 0
const SKY_EVENING := 1
const SKY_NIGHT := 2
const SKY_FLAT := 3
const SKY_SUNSET := 4

const VENUES := [
	{
		"id": "chaos_court", "title": "Modo Caos", "builder": "res://game/volleyball/venues/neon_rooftop.gd",
		"chaos": true, "sky": SKY_NIGHT, "sky_color": Color(0.10, 0.14, 0.28),
		"sun": 0.3, "sun_color": Color("#9ab6ff"), "ambient": Color("#778db9"), "ambient_energy": 0.66,
		"fog": Color(0.1, 0.14, 0.27), "fog_begin": 30.0, "fog_end": 95.0, "bloom": false,
		"floor": Color(0.22, 0.22, 0.35), "lines": Color(0.58, 0.96, 1.0), "body_tint": Color(0.36, 0.44, 0.74),
		"out_style": "rooftop",
	},
	{
		"id": "rooftop_night", "title": "Terraço Neon", "builder": "res://game/volleyball/venues/neon_rooftop.gd",
		"sky": SKY_NIGHT, "sky_color": Color(0.10, 0.14, 0.28),
		"sun": 0.3, "sun_color": Color("#9ab6ff"), "ambient": Color("#778db9"), "ambient_energy": 0.66,
		"fog": Color(0.1, 0.14, 0.27), "fog_begin": 30.0, "fog_end": 95.0, "bloom": false,
		"floor": Color(0.22, 0.22, 0.35), "lines": Color(0.58, 0.96, 1.0), "body_tint": Color(0.36, 0.44, 0.74),
		"out_style": "rooftop",
	},
	{
		"id": "garden_court", "title": "Jardim Murado", "builder": "res://game/volleyball/venues/walled_garden.gd",
		"sky": SKY_DAY, "sun": 1.2, "sun_color": Color("#fff2db"), "ambient": Color("#dbe9ff"), "ambient_energy": 0.8,
		"fog": Color(0.6, 0.75, 0.9), "fog_begin": 30.0, "fog_end": 95.0, "bloom": false,
		"floor": Color(0.41, 0.57, 0.31), "lines": Color(0.98, 0.84, 0.16), "out_style": "bounce",
	},
	{
		"id": "terminal_court", "title": "Terminal Neon", "builder": "res://game/volleyball/venues/bus_terminal.gd",
		"sky": SKY_FLAT, "sky_color": Color(0.085, 0.13, 0.24),
		"sun": 0.62, "sun_color": Color("#fff2db"), "ambient": Color("#9fb6d9"), "ambient_energy": 0.7,
		"fog": Color(0.13, 0.20, 0.31), "fog_begin": 25.0, "fog_end": 78.0, "bloom": true,
		"floor": Color(0.15, 0.31, 0.43), "lines": Color(0.84, 0.95, 1.0), "out_style": "bounce",
	},
	{
		"id": "beach_sunset", "title": "Praia do Pôr do Sol", "builder": "res://game/volleyball/venues/sunset_island.gd",
		"sky": SKY_SUNSET, "sky_color": Color(0.92, 0.55, 0.39),
		"sun": 0.95, "sun_color": Color("#ffb788"), "ambient": Color("#e0ad9a"), "ambient_energy": 0.8,
		"fog": Color(0.84, 0.59, 0.51), "fog_begin": 48.0, "fog_end": 130.0, "bloom": false,
		"floor": Color(0.89, 0.71, 0.49), "lines": Color(0.14, 0.29, 0.42), "body_tint": Color(1.06, 0.97, 0.88),
		"out_style": "beach", "beach_wind": true,
	},
]

## Venue by index (0 = Modo Caos), clamped.
static func venue(index: int) -> Dictionary:
	return VENUES[clampi(index, 0, VENUES.size() - 1)]
