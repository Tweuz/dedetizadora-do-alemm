extends CanvasLayer

# ==============================================================================
# MENU DE PAUSA (Esc na partida). O jogo NÃO para (é online): o jogador só fica parado.
# Tem volume, resolução do 3D, tela cheia, vsync, voltar ao menu e sair.
# Sombras/efeitos pesados/brilho só valem na próxima partida (são lidos ao criar o mundo).
# ==============================================================================

const Config = preload("res://scripts/configuracoes.gd")

const COR_TEXTO := Color(0.82, 0.78, 0.74)
const COR_SANGUE := Color(0.62, 0.05, 0.05)
const COR_SANGUE_CLARO := Color(0.9, 0.18, 0.12)

var aberta: bool = false
var _raiz: Control
var _fonte: Font
var _travou: bool = false
var _mouse_antes: int = Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "serif"])
	_fonte = sf
	_construir()
	_raiz.visible = false

func _estilo(cor: Color, borda: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.border_width_left = 3
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _botao(texto: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", _fonte)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", COR_TEXTO)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _estilo(Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", _estilo(Color(0.25, 0.0, 0.0, 0.7), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("focus", _estilo(Color(0.25, 0.0, 0.0, 0.7), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.4, 0.0, 0.0, 0.8), COR_SANGUE_CLARO))
	return b

func _rotulo(texto: String, tam: int, cor: Color = COR_TEXTO) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", _fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	return l

func _linha(pai: Control, texto: String, ctl: Control) -> void:
	var h := HBoxContainer.new()
	var l := _rotulo(texto, 18)
	l.custom_minimum_size = Vector2(230, 0)
	h.add_child(l)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctl)
	pai.add_child(h)

func _slider(minv: float, maxv: float, val: float, ao_mudar: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = 0.05
	s.value = val
	s.custom_minimum_size = Vector2(220, 24)
	s.value_changed.connect(ao_mudar)
	return s

func _construir() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_raiz)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.82)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(centro)
	var c := VBoxContainer.new()
	c.custom_minimum_size = Vector2(560, 0)
	c.add_theme_constant_override("separation", 10)
	centro.add_child(c)
	c.add_child(_rotulo("PAUSADO", 40, COR_SANGUE_CLARO))
	c.add_child(_rotulo("O jogo continua rodando para os outros.", 16, Color(0.6, 0.55, 0.5)))
	_linha(c, "Volume geral", _slider(0.0, 1.0, Config.vol_geral, func(v: float) -> void:
		Config.vol_geral = v; Config.aplicar(get_tree())))
	_linha(c, "Música e ambiente", _slider(0.0, 1.0, Config.vol_musica, func(v: float) -> void:
		Config.vol_musica = v; Config.aplicar(get_tree())))
	_linha(c, "Resolução do 3D", _slider(0.5, 1.0, Config.escala_3d, func(v: float) -> void:
		Config.escala_3d = v; Config.aplicar(get_tree())))
	var tc := CheckBox.new()
	tc.button_pressed = Config.tela_cheia
	tc.toggled.connect(func(on: bool) -> void:
		Config.tela_cheia = on; Config.aplicar(get_tree()))
	_linha(c, "Tela cheia", tc)
	var vs := CheckBox.new()
	vs.button_pressed = Config.vsync
	vs.toggled.connect(func(on: bool) -> void:
		Config.vsync = on; Config.aplicar(get_tree()))
	_linha(c, "VSync", vs)
	var b1 := _botao("CONTINUAR")
	b1.pressed.connect(fechar)
	c.add_child(b1)
	var b2 := _botao("VOLTAR AO MENU")
	b2.pressed.connect(_voltar_menu)
	c.add_child(b2)
	var b3 := _botao("SAIR DO JOGO")
	b3.pressed.connect(func() -> void:
		Config.salvar()
		get_tree().quit())
	c.add_child(b3)

func _jogador_local() -> Node:
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			return p
	return null

func _pode_abrir() -> bool:
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	var menu := get_tree().root.find_child("Menu", true, false)
	if menu and menu.visible:
		return false
	var hist: Node = get_tree().root.find_child("Historia", true, false)
	if hist and str(hist.get("_nota_aberta")) != "":
		return false  # lendo bilhete: Esc fecha o bilhete
	return _jogador_local() != null

func _input(ev: InputEvent) -> void:
	if not ev.is_action_pressed("ui_cancel"):
		return
	if aberta:
		fechar()
		get_viewport().set_input_as_handled()
	elif _pode_abrir():
		abrir()
		get_viewport().set_input_as_handled()

func abrir() -> void:
	aberta = true
	_raiz.visible = true
	_mouse_antes = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var eu := _jogador_local()
	_travou = false
	if eu and "cutscene_lock" in eu and not eu.cutscene_lock:
		eu.cutscene_lock = true
		_travou = true

func fechar() -> void:
	aberta = false
	_raiz.visible = false
	Config.salvar()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var eu := _jogador_local()
	if _travou and eu and "cutscene_lock" in eu:
		eu.cutscene_lock = false
	_travou = false

func _voltar_menu() -> void:
	Config.salvar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	multiplayer.multiplayer_peer = null
	get_tree().reload_current_scene()
