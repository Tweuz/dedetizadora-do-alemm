extends CanvasLayer

# ==============================================================================
# MENU DE PAUSA (Esc na partida). O jogo NÃO para (é online): o jogador só fica parado.
# Tem volume, resolução do 3D, tela cheia, vsync, voltar ao menu e sair.
# Sombras/efeitos pesados/brilho só valem na próxima partida (são lidos ao criar o mundo).
# ==============================================================================

const Config = preload("res://scripts/configuracoes.gd")
const SomUI = preload("res://scripts/som_ui.gd")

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
	SomUI.preparar(self)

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
	SomUI.botao(b)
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
	l.custom_minimum_size = Vector2(240, 0)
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
	SomUI.slider(s)   # depois do ao_mudar: o tique do volume sai no volume novo
	return s

var _b_continuar: Button

# Ícone da caixa de marcar igual ao do menu inicial (o padrão some no escuro)
func _icone_caixa(marcada: bool) -> ImageTexture:
	var t := 22
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(t):
		for x in range(t):
			if x < 2 or y < 2 or x >= t - 2 or y >= t - 2:
				img.set_pixel(x, y, Color(0.75, 0.68, 0.64))
			elif marcada and x >= 5 and y >= 5 and x < t - 5 and y < t - 5:
				img.set_pixel(x, y, COR_SANGUE_CLARO)
			else:
				img.set_pixel(x, y, Color(0.08, 0.02, 0.02, 0.9))
	return ImageTexture.create_from_image(img)

func _caixa(val: bool, ao_mudar: Callable) -> CheckBox:
	var cb := CheckBox.new()
	cb.button_pressed = val
	cb.add_theme_icon_override("checked", _icone_caixa(true))
	cb.add_theme_icon_override("unchecked", _icone_caixa(false))
	cb.toggled.connect(ao_mudar)
	SomUI.caixa(cb)
	return cb

func _secao(pai: Control, texto: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var e := Control.new()
	e.custom_minimum_size = Vector2(0, 10)
	v.add_child(e)
	v.add_child(_rotulo(texto, 20, Color(0.72, 0.5, 0.44)))
	var fio := ColorRect.new()
	fio.color = Color(0.45, 0.08, 0.06, 0.8)
	fio.custom_minimum_size = Vector2(0, 2)
	v.add_child(fio)
	pai.add_child(v)

func _construir() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_raiz)
	# fundo: escurece o jogo com um tom de sangue nas bordas (mesmo clima do menu inicial)
	var fundo := ColorRect.new()
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	float v = distance(UV, vec2(0.5));
	vec3 col = mix(vec3(0.0), vec3(0.09, 0.0, 0.0), smoothstep(0.2, 0.8, v));
	COLOR = vec4(col, mix(0.9, 0.97, smoothstep(0.2, 0.75, v)));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	fundo.material = m
	_raiz.add_child(fundo)
	# coluna à esquerda, como no menu inicial (rola se a janela for baixa)
	var margem := MarginContainer.new()
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margem.add_theme_constant_override("margin_left", 90)
	margem.add_theme_constant_override("margin_top", 40)
	margem.add_theme_constant_override("margin_bottom", 40)
	margem.add_theme_constant_override("margin_right", 60)
	_raiz.add_child(margem)
	var rol := ScrollContainer.new()
	rol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rol.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rol.custom_minimum_size = Vector2(620, 0)
	margem.add_child(rol)
	var c := VBoxContainer.new()
	c.custom_minimum_size = Vector2(596, 0)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 8)
	rol.add_child(c)
	c.add_child(_rotulo("PAUSADO", 44, COR_SANGUE_CLARO))
	c.add_child(_rotulo("O jogo continua rodando para os outros.", 16, Color(0.6, 0.55, 0.5)))
	var e := Control.new()
	e.custom_minimum_size = Vector2(0, 12)
	c.add_child(e)
	_b_continuar = _botao("CONTINUAR")
	_b_continuar.set_meta("som_ui", "")   # fechar() já toca o som de fechar a pausa
	_b_continuar.pressed.connect(fechar)
	c.add_child(_b_continuar)
	var b2 := _botao("VOLTAR AO MENU")
	b2.set_meta("som_ui", "voltar")
	b2.pressed.connect(_voltar_menu)
	c.add_child(b2)
	var b3 := _botao("SAIR DO JOGO")
	b3.pressed.connect(func() -> void:
		Config.salvar()
		get_tree().quit())
	c.add_child(b3)
	for b in [_b_continuar, b2, b3]:
		b.mouse_entered.connect(func() -> void: b.grab_focus())
	_secao(c, "SOM")
	_linha(c, "Volume geral", _slider(0.0, 1.0, Config.vol_geral, func(v: float) -> void:
		Config.vol_geral = v; Config.aplicar(get_tree())))
	_linha(c, "Música e ambiente", _slider(0.0, 1.0, Config.vol_musica, func(v: float) -> void:
		Config.vol_musica = v; Config.aplicar(get_tree())))
	_secao(c, "IMAGEM")
	_linha(c, "Resolução do 3D", _slider(0.5, 1.0, Config.escala_3d, func(v: float) -> void:
		Config.escala_3d = v; Config.aplicar(get_tree())))
	_linha(c, "Tela cheia", _caixa(Config.tela_cheia, func(on: bool) -> void:
		Config.tela_cheia = on; Config.aplicar(get_tree())))
	_linha(c, "VSync", _caixa(Config.vsync, func(on: bool) -> void:
		Config.vsync = on; Config.aplicar(get_tree())))
	c.add_child(_rotulo("Esc: voltar ao jogo", 14, Color(0.45, 0.4, 0.38)))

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
	SomUI.tocar(self, "pausa_abre")
	SomUI.silenciar(0.15)
	_raiz.visible = true
	_mouse_antes = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var eu := _jogador_local()
	_travou = false
	if eu and "cutscene_lock" in eu and not eu.cutscene_lock:
		eu.cutscene_lock = true
		_travou = true
	if _b_continuar:
		_b_continuar.grab_focus()

func fechar() -> void:
	if aberta:
		SomUI.tocar(self, "pausa_fecha")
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
	# Offline em vez de null: com null, quem pergunta get_unique_id() no _physics_process enche o log de erro
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().reload_current_scene()
