extends "res://game/basketball/bot_tactics.gd"
## Test tactics for the capture tools: the bot walks to [member hold] and
## stays there facing [member look_at] (a court point), doing nothing else.
## Install with court.bot_tactics[slot] = <this>.new() (and add it as a child
## of the court, as the court does with its own tactics).

var hold := Vector3.ZERO
var look_at := Vector3.ZERO

func plan(_dt: float) -> void:
	target = hold
	facing = look_at - hold
	speed = 3.45
	action = &""
	pass_to = -1
