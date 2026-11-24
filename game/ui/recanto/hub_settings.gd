extends RefCounted

const VISUAL := preload("res://game/ui/recanto/recanto_theme.gd")
const PAD := preload("res://game/tennis/pad_controls.gd")
const KEY_LIST := preload("res://game/ui/recanto/teclas_painel.gd")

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

## The CONTROLES page: the keyboard and mouse keys of every sport, each one
## changeable (teclas_painel.gd), then the gamepad notes.
static func controls(box: VBoxContainer) -> void:
	box.add_child(VISUAL.label("CONFIGURAÇÕES DE CONTROLE", 46, VISUAL.CREAM, VISUAL.DISPLAY))
	var intro := VISUAL.label("Todos os esportes seguem o mesmo padrão. Teclado: WASD mover · Ctrl correr · Mouse esq. ação principal · Mouse dir. ação secundária · Espaço pular · Shift ação especial · E pegar · Q proteger ou trocar · Esc pausa. Controle: analógico esq. mover · analógico dir. câmera/mira · X ação principal · B ação secundária · A pular · RT correr · LT ação especial · Y pegar · LB proteger ou trocar · Start pausa. Escolha uma tecla ou botão e aperte o novo.", 15, VISUAL.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = 860
	box.add_child(intro)
	for entry in [["basquete", VISUAL.CORAL], ["volei", VISUAL.LAVENDER], ["tenis", VISUAL.MINT], ["futebol", VISUAL.YELLOW], ["sinuca", VISUAL.MINT], ["golfe", Color("#8fdc6a")]]:
		box.add_child(KEY_LIST.new(entry[0], entry[1]))
		if entry[0] == "volei":
			box.add_child(VISUAL.label(preload("res://game/core/teclas_esportes.gd").fill("volei", "Vôlei: 1–7 chamadas para o time · segure {lado} no alvo para defender (Modo Caos)"), 14, VISUAL.MUTED))
		if entry[0] == "tenis":
			box.add_child(VISUAL.label("Tênis com 2 jogadores no teclado: o 2º usa as setas, o teclado numérico e Ctrl.", 14, VISUAL.MUTED))
	box.add_child(VISUAL.label("CONTROLE DO TÊNIS", 23, VISUAL.MINT, VISUAL.DISPLAY))
	box.add_child(VISUAL.label("O tênis tem os botões de golpe próprios do controle, configuráveis abaixo. Nos menus: direcional ou analógico navega, A confirma, B volta, LB/RB trocam de seção no Perfil, Inventário e Loja.", 14, VISUAL.MUTED))
	var tennis := TENNIS_SETTINGS.new()
	tennis.pads_config = PAD.new()
	box.add_child(tennis)
