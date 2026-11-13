extends SceneTree
## Data-only anatomy report over the baked clips. Run:
## Godot --headless --path . --script res://tools/analyze_animations.gd

const POINTS := 16

func _initialize() -> void:
	_run.call_deferred()

func _angle(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.normalized().angle_to(b.normalized()))

func _run() -> void:
	var motion: Script = load("res://game/avatar/athlete_motion.gd")
	var clips: Dictionary = motion._cleaned_clips() if OS.get_cmdline_user_args().has("--clean") else load("res://game/avatar/movimentos_recanto.res").get_meta("clips")
	var names := PackedStringArray(clips.keys())
	names.sort()
	print("clip | knee flex min/max | elbow min/max | arm_len ratio (min/max) | max pop deg/frame | wrap deg | min foot y")
	for name in names:
		var frames: PackedVector3Array = clips[name].frames
		var count := frames.size() / POINTS
		var knee_min := 999.0
		var knee_max := -999.0
		var elbow_min := 999.0
		var elbow_max := -999.0
		var len_min := 999.0
		var len_max := 0.0
		var pop := 0.0
		var foot_min := 999.0
		for f in count:
			var p := frames.slice(f * POINTS, f * POINTS + POINTS)
			var lateral := (p[8] - p[12]).normalized()
			for leg in 2:
				var i := 8 + leg * 4
				var t := (p[i + 1] - p[i]).normalized()
				var s := (p[i + 2] - p[i + 1]).normalized()
				var signed := rad_to_deg(atan2(t.cross(s).dot(lateral), t.dot(s)))
				knee_min = minf(knee_min, signed)
				knee_max = maxf(knee_max, signed)
				foot_min = minf(foot_min, minf(p[i + 2].y, p[i + 3].y))
			for arm in 2:
				var i := 2 + arm * 3
				var u := (p[i + 1] - p[i])
				var l := (p[i + 2] - p[i + 1])
				var e := _angle(u, l)
				elbow_min = minf(elbow_min, e)
				elbow_max = maxf(elbow_max, e)
				var ratio := (u.length() + l.length())
				len_min = minf(len_min, ratio)
				len_max = maxf(len_max, ratio)
			if f > 0:
				var q := frames.slice((f - 1) * POINTS, (f - 1) * POINTS + POINTS)
				for k in [3, 4, 6, 7, 9, 10, 13, 14]:
					var d0 := (q[k] - q[k - 1]).normalized()
					var d1 := (p[k] - p[k - 1]).normalized()
					var turned := _angle(d0, d1)
					if turned > 70.0 and OS.get_cmdline_user_args().has("--pops"):
						print("  POP ", name, " frame ", f, "/", count, " bone ", k, " ", "%.0f" % turned)
					pop = maxf(pop, turned)
		var wrap := 0.0
		for k in [3, 4, 6, 7, 9, 10, 13, 14]:
			var a := (frames[k] - frames[k - 1]).normalized()
			var b := (frames[(count - 1) * POINTS + k] - frames[(count - 1) * POINTS + k - 1]).normalized()
			wrap = maxf(wrap, _angle(a, b))
		print("%-18s knee %7.1f %7.1f | elbow %6.1f %6.1f | arm %.2f %.2f | pop %5.1f | wrap %5.1f | foot %.2f" % [name, knee_min, knee_max, elbow_min, elbow_max, len_min, len_max, pop, wrap, foot_min])
	quit()
