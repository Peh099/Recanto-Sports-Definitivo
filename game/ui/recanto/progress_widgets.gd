extends RefCounted
## Menu widgets for athlete progression (game/core/progresso_atleta.gd):
## the header chip (level badge, XP bar, credits), the daily reward card and
## the banner shown after a match.

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const FX := preload("res://game/ui/recanto/menu_fx.gd")
const PROGRESS := preload("res://game/core/progresso_atleta.gd")


## Level medallion drawn at the size of the current UI.
class LevelBadge extends Control:
	var level := 1:
		set(value):
			level = value
			queue_redraw()
	var flash := 0.0:
		set(value):
			flash = value
			queue_redraw()

	func _init(edge := 52.0) -> void:
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 2.0
		var c := size * 0.5
		var gold := VISUAL.YELLOW.lerp(VISUAL.CREAM, flash)
		draw_circle(c + Vector2(0, 2), r, Color("#090a13"), true, -1.0, true)
		draw_circle(c, r, Color("#a96825"), true, -1.0, true)
		draw_circle(c, r * 0.94, gold, true, -1.0, true)
		draw_circle(c, r * 0.76, Color("#755120"), true, -1.0, true)
		draw_circle(c, r * 0.69, gold.lightened(0.2), true, -1.0, true)
		draw_arc(c, r * 0.87, PI * 1.1, PI * 1.85, 24, Color("#fff0af"), 1.6, true)
		for side in [-1, 1]:
			var point := c + Vector2(r * 0.83 * side, 0)
			draw_circle(point, 1.3, Color("#fff0af"), true, -1.0, true)
		draw_string(VISUAL.NUMBERS, Vector2(0, c.y - r * 0.14), "NV", HORIZONTAL_ALIGNMENT_CENTER, size.x, maxi(8, int(r * 0.37)), VISUAL.NIGHT)
		var number_size := int(r * 1.03) if level < 100 else int(r * 0.81)
		draw_string(VISUAL.DISPLAY, Vector2(0, c.y + r * 0.59), str(level), HORIZONTAL_ALIGNMENT_CENTER, size.x, number_size, VISUAL.NIGHT)


## Gold credit token with a raised rim and stamped diamond.
class Coin extends Control:
	func _init(edge := 22.0) -> void:
		custom_minimum_size = Vector2(edge, edge)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 1.0
		var c := size * 0.5
		draw_circle(c + Vector2(0, 1), r, Color("#6e421c"), true, -1.0, true)
		draw_circle(c, r, Color("#d99134"), true, -1.0, true)
		draw_circle(c, r * 0.86, Color("#ffe39b"), true, -1.0, true)
		draw_circle(c, r * 0.63, Color("#b77429"), true, -1.0, true)
		draw_circle(c + Vector2(0, 0.6), r * 0.53, Color("#f5bc4c"), true, -1.0, true)
		draw_arc(c, r * 0.78, PI, PI * 1.75, 16, Color("#fff5cd"), 1.2, true)
		var stamp := PackedVector2Array([
			c + Vector2(0, -r * 0.38), c + Vector2(r * 0.29, 0),
			c + Vector2(0, r * 0.38), c - Vector2(r * 0.29, 0), c + Vector2(0, -r * 0.38),
		])
		draw_polyline(stamp, Color("#855422"), 1.2, true)

## Header chip: level badge, player name, XP bar and credits.
class PlayerChip extends HBoxContainer:
	var badge: LevelBadge
	var name_label: Label
	var xp_bar: ProgressBar
	var xp_text: Label
	var credits: Label
	var coin: Coin
	var shown_credits := 0

	func _init() -> void:
		add_theme_constant_override("separation", 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge = LevelBadge.new(50.0)
		add_child(badge)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.custom_minimum_size.x = 168
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(column)
		name_label = VISUAL.label("", 19, VISUAL.CREAM, VISUAL.DISPLAY)
		column.add_child(name_label)
		xp_bar = ProgressBar.new()
		VISUAL.meter(xp_bar, VISUAL.MINT, 9)
		column.add_child(xp_bar)
		xp_text = VISUAL.label("", 12, VISUAL.MUTED, VISUAL.NUMBERS)
		column.add_child(xp_text)
		var pill := PanelContainer.new()
		var style := VISUAL.surface(VISUAL.NIGHT, 20, 0, VISUAL.YELLOW.darkened(0.3))
		style.content_margin_left = 10
		style.content_margin_right = 14
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		pill.add_theme_stylebox_override("panel", style)
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(pill)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		pill.add_child(row)
		coin = Coin.new(24.0)
		coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(coin)
		credits = VISUAL.label("0", 20, VISUAL.YELLOW, VISUAL.NUMBERS)
		row.add_child(credits)

	## Shows the saved state at once.
	func refresh() -> void:
		var snap := PROGRESS.snapshot()
		var store := get_tree().root.get_node_or_null("ProfileStore") if is_inside_tree() else null
		var profile: Variant = store.call("active") if store != null else null
		var player_name := String(profile.name) if profile != null else ""
		name_label.text = player_name.to_upper() if not player_name.is_empty() else "ATLETA"
		badge.level = int(snap.level)
		xp_bar.max_value = float(snap.needed)
		xp_bar.value = float(snap.into)
		xp_text.text = "%d / %d XP" % [int(snap.into), int(snap.needed)]
		shown_credits = int(snap.credits)
		credits.text = str(shown_credits)

	## Shows the state from before [param reward] was granted, so
	## play_reward can animate from there.
	func show_before(reward: Dictionary) -> void:
		var snap := PROGRESS.snapshot()
		var before := PROGRESS.level_info(PROGRESS.tuning(), int(snap.xp) - int(reward.get("xp", 0)))
		badge.level = int(before.level)
		xp_bar.max_value = float(before.needed)
		xp_bar.value = float(before.into)
		xp_text.text = "%d / %d XP" % [int(before.into), int(before.needed)]
		shown_credits = int(snap.credits) - int(reward.get("credits", 0))
		credits.text = str(shown_credits)

	## Where credits fly to (global position of the coin).
	func coin_point() -> Vector2:
		return coin.global_position + coin.size * 0.5

	## Animates credits from the shown value to the saved one.
	func roll_credits() -> void:
		var target := int(PROGRESS.snapshot().credits)
		FX.count_up(credits, shown_credits, target, 0.9)
		shown_credits = target
		var pop := credits.create_tween()
		credits.pivot_offset = credits.size * 0.5
		pop.tween_property(credits, "scale", Vector2.ONE * 1.3, 0.12)
		pop.tween_property(credits, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)

	## Fills the XP bar for a match reward, through level-ups.
	func play_reward(reward: Dictionary) -> void:
		var snap := PROGRESS.snapshot()
		var levels := int(reward.get("levels", 0))
		var tween := create_tween()
		if levels > 0:
			tween.tween_property(xp_bar, "value", xp_bar.max_value, 0.55).set_trans(Tween.TRANS_CUBIC)
			tween.tween_callback(func():
				badge.level = int(snap.level)
				badge.pivot_offset = badge.size * 0.5
				FX.play(self, FX.SFX_LEVEL, -4.0)
				FX.confetti(get_tree().root, badge.global_position + badge.size * 0.5, 50, 420.0)
				xp_bar.max_value = float(snap.needed)
				xp_bar.value = 0.0)
			tween.tween_property(badge, "flash", 1.0, 0.08)
			tween.parallel().tween_property(badge, "scale", Vector2.ONE * 1.35, 0.12)
			tween.tween_property(badge, "flash", 0.0, 0.3)
			tween.parallel().tween_property(badge, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
		tween.tween_property(xp_bar, "value", float(snap.into), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func(): xp_text.text = "%d / %d XP" % [int(snap.into), int(snap.needed)])
		roll_credits()


## Daily reward card with a 7-day streak track and a claim button.
class DailyCard extends PanelContainer:
	signal claimed(state: Dictionary)
	var pips: HBoxContainer
	var value: Label
	var button: Button
	var caption: Label

	func _init() -> void:
		var style := VISUAL.surface(Color(VISUAL.PANEL, 0.94), 18, 18, VISUAL.YELLOW)
		style.border_width_top = 4
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 18
		add_theme_stylebox_override("panel", style)
		custom_minimum_size.x = 340
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		add_child(column)
		column.add_child(VISUAL.label("RECOMPENSA DIÁRIA", 26, VISUAL.YELLOW, VISUAL.DISPLAY))
		caption = VISUAL.label("", 14, VISUAL.MUTED)
		column.add_child(caption)
		pips = HBoxContainer.new()
		pips.add_theme_constant_override("separation", 6)
		column.add_child(pips)
		var days := int(PROGRESS.tuning().get("diaria_dias_max", 7))
		for day in days:
			var pip := PanelContainer.new()
			pip.custom_minimum_size = Vector2(38, 44)
			var label := VISUAL.label(str(day + 1), 18, VISUAL.CREAM, VISUAL.DISPLAY)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pip.add_child(label)
			pips.add_child(pip)
		value = VISUAL.label("", 30, VISUAL.CREAM, VISUAL.DISPLAY)
		column.add_child(value)
		button = Button.new()
		FX.sport_button(button, VISUAL.YELLOW, 26)
		FX.juice(button)
		button.custom_minimum_size.y = 50
		button.pressed.connect(_claim)
		column.add_child(button)

	func refresh() -> void:
		var daily: Dictionary = PROGRESS.snapshot().daily
		var streak := int(daily.streak)
		for i in pips.get_child_count():
			var pip := pips.get_child(i) as PanelContainer
			var done: bool = i < streak - 1 or (i == streak - 1 and not daily.available)
			var today: bool = i == streak - 1 and bool(daily.available)
			var color := VISUAL.MINT if done else (VISUAL.YELLOW if today else VISUAL.NIGHT)
			var pip_style := VISUAL.surface(color, 8, 0, VISUAL.CREAM if today else VISUAL.LINE)
			if today:
				pip_style.set_border_width_all(2)
			pip.add_theme_stylebox_override("panel", pip_style)
			(pip.get_child(0) as Label).add_theme_color_override("font_color", VISUAL.NIGHT if done or today else VISUAL.MUTED)
		if daily.available:
			caption.text = "Entre todo dia para aumentar a sequência."
			value.text = "DIA %d  ·  +%d CRÉDITOS" % [streak, int(daily.credits)]
			button.text = "RESGATAR"
			button.disabled = false
		else:
			caption.text = "Volte amanhã para o dia %d." % mini(streak + 1, pips.get_child_count())
			value.text = "RESGATADO HOJE ✓"
			button.text = "VOLTE AMANHÃ"
			button.disabled = true

	func _claim() -> void:
		var state := PROGRESS.claim_daily()
		if state.is_empty():
			refresh()
			return
		FX.play(self, FX.SFX_REWARD, -3.0)
		FX.confetti(get_tree().root, button.global_position + button.size * 0.5, 70, 560.0)
		refresh()
		claimed.emit(state)


## Banner that drops from the top after a match: result, XP and credits.
static func reward_banner(parent: Control, reward: Dictionary) -> PanelContainer:
	var won := bool(reward.get("won", false))
	var accent := VISUAL.YELLOW if won else VISUAL.LAVENDER
	var banner := PanelContainer.new()
	var style := VISUAL.surface(Color(VISUAL.NIGHT, 0.97), 16, 18, accent)
	style.set_border_width_all(3)
	style.shadow_color = Color(accent, 0.35)
	style.shadow_size = 24
	banner.add_theme_stylebox_override("panel", style)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -300
	banner.offset_right = 300
	banner.offset_top = 104
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	banner.add_child(column)
	var title := VISUAL.label("VITÓRIA!" if won else "BOA PARTIDA!", 48, accent, VISUAL.DISPLAY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var line := VISUAL.label(PROGRESS.reward_text(reward), 22, VISUAL.CREAM, VISUAL.NUMBERS)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)
	if int(reward.get("level_credits", 0)) > 0:
		var bonus := VISUAL.label("Bônus de nível incluído: +%d créditos" % int(reward.level_credits), 15, VISUAL.MUTED)
		bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(bonus)
	banner.modulate.a = 0.0
	banner.position.y -= 60.0
	var tween := banner.create_tween()
	tween.tween_property(banner, "modulate:a", 1.0, 0.2)
	tween.parallel().tween_property(banner, "position:y", banner.position.y + 60.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(3.6)
	tween.tween_property(banner, "modulate:a", 0.0, 0.4)
	tween.tween_callback(banner.queue_free)
	return banner
