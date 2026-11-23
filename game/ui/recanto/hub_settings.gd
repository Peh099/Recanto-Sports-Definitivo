extends RefCounted

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PAD := preload("res://game/tennis/pad_controls.gd")

const SETTINGS_PANEL := preload("res://game/ui/settings_panel.tscn")
const TENNIS_SETTINGS := preload("res://game/tennis/controller_settings.gd")

static func system(box: VBoxContainer) -> void:
	box.add_child(VISUAL.label("CONFIGURAÇÕES", 46, VISUAL.CREAM, VISUAL.DISPLAY))
	var panel := SETTINGS_PANEL.instantiate() as SettingsPanel
	panel.recanto_settings = true
	panel.recanto_style = true
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.retheme_requested.connect(func(_dark: bool): panel.rebuild())
	box.add_child(panel)

static func controls(box: VBoxContainer) -> void:
	box.add_child(VISUAL.label("CONFIGURAÇÕES DE CONTROLE", 46, VISUAL.CREAM, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("BASQUETE", 23, VISUAL.CORAL, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("WASD mover · Ctrl correr · Espaço pular · Q proteger ou marcar · E pegar, receber, roubar ou dar toco", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("Mouse esquerdo arremessar · Mouse direito passar ou enterrar · X cancelar · C crossover", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("V pesinho · Na Selva, segure Shift no ar para pegar o cipó e use WASD para balançar", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("TÊNIS", 23, VISUAL.MINT, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("WASD mover · J topspin · K slice · L flat · I lob · O curta · Espaço rolada", 15, VISUAL.MUTED))
	var tennis := TENNIS_SETTINGS.new()
	tennis.pads_config = PAD.new()
	box.add_child(tennis)
	volleyball_hints(box)
	box.add_child(VISUAL.label("FUTEBOL", 23, VISUAL.YELLOW, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("WASD mover · Shift correr · J passe · K chute (segure para carregar, aponte para o canto) · L carrinho · Q trocar de jogador", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("Controle: analógico mover · A passe · X chute · B carrinho · LB trocar · RT correr", 15, VISUAL.MUTED))

static func volleyball_hints(box: VBoxContainer) -> void:
	box.add_child(VISUAL.label("VÔLEI", 23, VISUAL.LAVENDER, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("WASD mover · mouse mirar · Espaço pular (segure) · botão esq. tocar (segure para carregar) · E levantar · botão dir. mergulhar ou bloquear · R saque rápido · Shift de lado · Ctrl correr · 1–7 chamadas", 15, VISUAL.MUTED))
	box.add_child(VISUAL.label("Modo Caos · Z superataque (no ar) · X superdefesa · segure Shift no alvo para defender", 15, VISUAL.MUTED))
