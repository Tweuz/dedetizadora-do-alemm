extends Control

# ==============================================================================
# MENU: intro (título) -> menu principal -> jogar (dificuldade) / convidar / configurações
# ==============================================================================
# Tudo é montado por código (sem tscn pesado). O nome do jogador NÃO é digitado:
# vem da Steam (ver scripts/identidade.gd). Sinais usados pelo network_manager.

signal host_requested(player_name: String, dificuldade: int, solo: bool)
signal join_requested(ip: String, player_name: String)

const Identidade = preload("res://scripts/identidade.gd")
const Config = preload("res://scripts/configuracoes.gd")
const SoundBank = preload("res://scripts/sound_bank.gd")
const SomUI = preload("res://scripts/som_ui.gd")

const COR_FUNDO := Color(0.02, 0.0, 0.0)
const COR_TEXTO := Color(0.82, 0.78, 0.74)
const COR_SANGUE := Color(0.62, 0.05, 0.05)
const COR_SANGUE_CLARO := Color(0.9, 0.18, 0.12)

const DIFICULDADES := [
	["CASUAL", "Mais tranquilo. Dicas aparecem na tela."],
	["MÉDIO", "O desafio normal. Poucas dicas."],
	["PESADELO", "Mais rápido, mais atento. Sem dicas."],
]

var _fonte: Font
var _telas: Dictionary = {}
var _status: Label
var _dificuldade: int = 1
var _botoes_acao: Array[Button] = []
var _musica: AudioStreamPlayer
var _intro_ativa: bool = false
var _intro_tween: Tween
var _ip_edit: LineEdit
var _botoes_dif: Array[Button] = []
var _modo_solo: bool = false
var _ocupado: bool = false

func _ready() -> void:
	Config.carregar()
	Config.aplicar(get_tree())
	SomUI.preparar(self)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman", "serif"])
	_fonte = sf
	_construir_fundo()
	_construir_principal()
	_construir_dificuldade()
	_construir_configuracoes()
	_construir_creditos()
	_construir_status()
	_musica = AudioStreamPlayer.new()
	_musica.bus = Config.BUS_MUSICA
	_musica.volume_db = -6.0
	var som = SoundBank.get_sound("vento")
	if som is AudioStreamWAV:
		som.loop_mode = AudioStreamWAV.LOOP_FORWARD
		som.loop_end = som.data.size() / (2 if som.format == AudioStreamWAV.FORMAT_16_BITS else 1)
	_musica.stream = som
	add_child(_musica)
	visibility_changed.connect(_ao_mudar_visibilidade)
	_versao_de_cima.call_deferred(not visible)
	# Voltou de uma partida que acabou (ex.: o anfitrião caiu): sem intro, com o aviso na tela
	if Engine.has_meta("menu_status"):
		var aviso: String = str(Engine.get_meta("menu_status"))
		Engine.remove_meta("menu_status")
		_intro_ativa = false
		var intro0 := get_node_or_null("Intro")
		if intro0:
			intro0.queue_free()
		_mostrar("principal")
		set_status(aviso)
		_musica.play()
		# "Outra dificuldade" no fim do jogo: abre direto a escolha
		if Engine.has_meta("menu_ir"):
			var ir: Array = Engine.get_meta("menu_ir")
			Engine.remove_meta("menu_ir")
			_modo_solo = bool(ir[1])
			_mostrar(str(ir[0]))
	else:
		_tocar_intro()

func _ao_mudar_visibilidade() -> void:
	_versao_de_cima(not visible)
	if _musica == null:
		return
	if visible:
		if not _musica.playing:
			_musica.play()
		if not _intro_ativa:
			_mostrar("principal")
	else:
		_musica.stop()

# ---------------------------------------------------------------- estilo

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

func _botao(texto: String, tam: int = 26) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", _fonte)
	b.add_theme_font_size_override("font_size", tam)
	b.add_theme_color_override("font_color", COR_TEXTO)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.35, 0.33, 0.32))
	b.add_theme_stylebox_override("normal", _estilo(Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", _estilo(Color(0.25, 0.0, 0.0, 0.7), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("focus", _estilo(Color(0.25, 0.0, 0.0, 0.7), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.4, 0.0, 0.0, 0.8), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("disabled", _estilo(Color(0, 0, 0, 0)))
	b.mouse_entered.connect(func() -> void: b.grab_focus() if not b.disabled else null)
	SomUI.botao(b)
	return b

func _rotulo(texto: String, tam: int, cor: Color = COR_TEXTO) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", _fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _tela(nome: String, largura: float = 520.0, rolar: bool = false) -> VBoxContainer:
	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	margem.add_theme_constant_override("margin_left", 90)
	margem.add_theme_constant_override("margin_top", 40 if rolar else 60)
	margem.add_theme_constant_override("margin_bottom", 56 if rolar else 60)
	margem.add_theme_constant_override("margin_right", 60)
	margem.visible = false
	add_child(margem)
	var caixa := VBoxContainer.new()
	caixa.custom_minimum_size = Vector2(largura, 0)
	caixa.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	caixa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 10)
	if rolar:
		# Telas compridas (configurações, créditos): rolam em 720p em vez de sair da tela
		var rol := ScrollContainer.new()
		rol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		rol.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rol.custom_minimum_size = Vector2(largura + 24, 0)
		margem.add_child(rol)
		caixa.alignment = BoxContainer.ALIGNMENT_BEGIN
		caixa.add_theme_constant_override("separation", 6)
		rol.add_child(caixa)
	else:
		margem.add_child(caixa)
	_telas[nome] = margem
	return caixa

func _mostrar(nome: String) -> void:
	SomUI.silenciar(0.15)   # o foco que pula para a tela nova não faz "tic"
	for k in _telas:
		(_telas[k] as Control).visible = (k == nome)
	if nome == "principal":
		(_telas["principal"] as Control).find_children("*", "Button", true, false)
		for b in _botoes_acao:
			if b.visible and not b.disabled:
				b.grab_focus()
				break

# ---------------------------------------------------------------- fundo

func _construir_fundo() -> void:
	var fundo := ColorRect.new()
	fundo.name = "Fundo"
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.color = COR_FUNDO
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n1(float x){ return fract(sin(x * 91.7) * 4375.85); }
// silhueta do cemitério no lado direito: morro, lápides e cruzes
float silhueta(vec2 p) {
	float chao = 0.80 - 0.05 * sin(p.x * 5.0 + 1.0) - 0.02 * sin(p.x * 17.0);
	float s = step(chao, p.y);
	float cel = floor(p.x * 22.0);
	float fx = fract(p.x * 22.0);
	float r = n1(cel);
	if (r > 0.35 && p.x > 0.5) {
		float alt = 0.035 + r * 0.05;
		float topo = chao - alt;
		if (r > 0.72) {
			// cruz
			s = max(s, step(abs(fx - 0.5), 0.07) * step(topo, p.y));
			s = max(s, step(abs(fx - 0.5), 0.26) * step(abs(p.y - (topo + alt * 0.3)), 0.008));
		} else {
			// lápide de topo redondo
			vec2 q = vec2((fx - 0.5) * 0.045, p.y - topo - 0.012);
			s = max(s, step(abs(fx - 0.5), 0.28) * step(topo + 0.012, p.y));
			s = max(s, step(length(q), 0.0128));
		}
	}
	// árvore seca (tronco e dois galhos tortos)
	float tx = 0.86;
	s = max(s, step(abs(p.x - tx - (0.8 - p.y) * 0.04), 0.006) * step(0.48, p.y));
	s = max(s, step(abs(p.y - 0.55 + (p.x - tx) * 0.9), 0.004) * step(tx, p.x) * step(p.x, tx + 0.07));
	s = max(s, step(abs(p.y - 0.6 - (p.x - tx) * 0.7), 0.004) * step(p.x, tx) * step(tx - 0.06, p.x));
	return s;
}
void fragment() {
	vec2 uv = UV;
	float aspecto = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float v = smoothstep(0.95, 0.22, distance(uv, vec2(0.5)));
	float g = h(floor(uv * vec2(480.0, 270.0)) + floor(TIME * 12.0)) * 0.06;
	float pulso = 0.5 + 0.5 * sin(TIME * 0.5);
	float nevoa = 0.012 * sin(uv.x * 6.0 + TIME * 0.2) * sin(uv.y * 4.0 - TIME * 0.15);
	vec3 col = vec3(0.035 + 0.02 * pulso + nevoa, 0.0, 0.0) * v;
	// lua vermelha apagada atrás das nuvens
	vec2 d = (uv - vec2(0.8, 0.24)) * vec2(aspecto, 1.0);
	float lua = smoothstep(0.062, 0.057, length(d));
	float halo = exp(-length(d) * 9.0) * 0.18;
	float nuvem = 0.5 + 0.5 * sin(uv.x * 9.0 + TIME * 0.05) * sin(uv.y * 23.0 - TIME * 0.03);
	col += vec3(0.32, 0.1, 0.08) * lua * (0.55 + 0.45 * nuvem) + vec3(0.18, 0.03, 0.02) * halo;
	// neblina baixa por trás da silhueta
	col += vec3(0.05, 0.02, 0.02) * smoothstep(0.6, 0.85, uv.y) * (0.6 + 0.4 * sin(uv.x * 4.0 + TIME * 0.1));
	col = mix(col, vec3(0.004, 0.0, 0.0), silhueta(uv));
	col += vec3(g) * v;
	COLOR = vec4(col, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	fundo.material = m
	add_child(fundo)

func _construir_status() -> void:
	_status = _rotulo("", 16, Color(0.7, 0.62, 0.58))
	_status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_status.anchor_top = 1.0
	_status.offset_top = -52
	_status.offset_left = 90
	_status.offset_right = -60
	_status.offset_bottom = -16
	add_child(_status)
	_construir_versao()

# Versão no canto (pequena e apagada) para conferir se todos têm o mesmo build
const Versao = preload("res://scripts/versao.gd")
func _construir_versao() -> void:
	var v := _rotulo(Versao.texto(), 12, Color(0.55, 0.5, 0.48, 0.45))
	v.name = "Versao"
	v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.offset_left = -260
	v.offset_top = -26
	v.offset_right = -10
	v.offset_bottom = -6
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)

# A partida mostra a versão no canto de cima (rótulo do nó Historia). Com o menu
# aberto ela fica só aqui embaixo: esconde a de cima e mostra de novo ao sair do menu.
func _versao_de_cima(mostrar: bool) -> void:
	var hist := get_tree().root.find_child("Historia", true, false)
	if hist == null:
		return
	var txt := Versao.texto()
	for l in hist.find_children("*", "Label", true, false):
		if (l as Label).text == txt:
			(l as Label).visible = mostrar

# ---------------------------------------------------------------- intro

func _tocar_intro() -> void:
	_intro_ativa = true
	for k in _telas:
		(_telas[k] as Control).visible = false
	var caixa := VBoxContainer.new()
	caixa.name = "Intro"
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.add_theme_constant_override("separation", 14)
	add_child(caixa)
	var pre := _rotulo("um jogo de terror cooperativo", 18, Color(0.6, 0.55, 0.5))
	pre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t1 := _rotulo("DEDETIZADORA", 78, COR_SANGUE_CLARO)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t2 := _rotulo("DO ALÉM", 78, COR_SANGUE_CLARO)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l in [pre, t1, t2]:
		l.modulate.a = 0.0
		caixa.add_child(l)
	var dica := _rotulo("pressione qualquer tecla", 14, Color(0.45, 0.4, 0.38))
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.modulate.a = 0.0
	caixa.add_child(dica)
	if _musica:
		_musica.play()
	_intro_tween = create_tween()
	_intro_tween.tween_interval(1.0)
	_intro_tween.tween_property(pre, "modulate:a", 1.0, 1.4)
	_intro_tween.tween_interval(0.9)
	_intro_tween.tween_property(t1, "modulate:a", 1.0, 0.15)
	# Pisca como lâmpada ruim
	for a in [0.2, 1.0, 0.0, 1.0, 0.45, 1.0]:
		_intro_tween.tween_property(t1, "modulate:a", a, 0.07)
	_intro_tween.tween_callback(func() -> void:
		var s = SoundBank.get_sound("rangido")
		if s:
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.bus = Config.BUS_MUSICA
			add_child(p)
			p.play()
			p.finished.connect(p.queue_free))
	_intro_tween.tween_property(t2, "modulate:a", 1.0, 1.6)
	_intro_tween.tween_property(dica, "modulate:a", 0.8, 0.8)
	_intro_tween.tween_interval(2.4)
	_intro_tween.tween_callback(_fim_intro)

func _fim_intro() -> void:
	if not _intro_ativa:
		return
	_intro_ativa = false
	if _intro_tween:
		_intro_tween.kill()
	var intro := get_node_or_null("Intro")
	if intro:
		intro.queue_free()
	_mostrar("principal")

func _input(ev: InputEvent) -> void:
	if _intro_ativa and visible and ev.is_pressed() and not ev.is_echo():
		if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton:
			get_viewport().set_input_as_handled()
			_fim_intro()

# ---------------------------------------------------------------- principal

func _construir_principal() -> void:
	var c := _tela("principal")
	var tit := _rotulo("DEDETIZADORA\nDO ALÉM", 54, COR_SANGUE_CLARO)
	c.add_child(tit)
	c.add_child(_espaco(34))
	var b_noite := _botao("NOVA NOITE (VIGÍLIA) SOLO")
	b_noite.pressed.connect(func() -> void:
		_modo_solo = true
		Engine.set_meta("modo_noite", true)
		_mostrar("dificuldade"))
	var b_noite_g := _botao("NOVA NOITE (VIGÍLIA) EM GRUPO")
	b_noite_g.pressed.connect(func() -> void:
		_modo_solo = false
		Engine.set_meta("modo_noite", true)
		_mostrar("dificuldade"))
	var b_solo := _botao("JOGAR SOLO (HISTÓRIA ANTIGA)")
	b_solo.pressed.connect(func() -> void:
		_modo_solo = true
		Engine.set_meta("modo_noite", false)
		_mostrar("dificuldade"))
	var b_jogar := _botao("JOGAR EM GRUPO (HISTÓRIA ANTIGA)")
	b_jogar.pressed.connect(func() -> void:
		_modo_solo = false
		Engine.set_meta("modo_noite", false)
		_mostrar("dificuldade"))
	var b_convidar := _botao("CONVIDAR AMIGOS")
	b_convidar.pressed.connect(_convidar_amigos)
	var b_conf := _botao("CONFIGURAÇÕES")
	b_conf.pressed.connect(func() -> void: _mostrar("config"))
	var b_cred := _botao("CRÉDITOS")
	b_cred.pressed.connect(func() -> void: _mostrar("creditos"))
	var b_sair := _botao("SAIR")
	b_sair.pressed.connect(func() -> void: get_tree().quit())
	for b in [b_noite, b_noite_g, b_solo, b_jogar, b_convidar, b_conf, b_cred, b_sair]:
		c.add_child(b)
		_botoes_acao.append(b)

func _espaco(h: float) -> Control:
	var e := Control.new()
	e.custom_minimum_size = Vector2(0, h)
	return e

func _convidar_amigos() -> void:
	# Na versão Steam: abre o convite de amigos da Steam (lobby). Ainda não integrado.
	if Engine.has_singleton("Steam"):
		set_status("Convite pela Steam: em breve.")
	else:
		set_status("Convidar amigos pela Steam estará disponível na versão da Steam.")

# ---------------------------------------------------------------- dificuldade

func _construir_dificuldade() -> void:
	var c := _tela("dificuldade", 640.0)
	c.add_child(_rotulo("ESCOLHA A DIFICULDADE", 36, COR_SANGUE_CLARO))
	c.add_child(_espaco(10))
	for i in range(DIFICULDADES.size()):
		var b := _botao("%s\n%s" % [DIFICULDADES[i][0], DIFICULDADES[i][1]], 22)
		b.toggle_mode = true
		b.pressed.connect(_escolher_dificuldade.bind(i))
		c.add_child(b)
		_botoes_dif.append(b)
	_escolher_dificuldade(1)
	c.add_child(_espaco(14))
	var b_ir := _botao("COMEÇAR")
	b_ir.pressed.connect(_comecar)
	var b_voltar := _botao("VOLTAR")
	b_voltar.set_meta("som_ui", "voltar")
	b_voltar.pressed.connect(func() -> void: _mostrar("principal"))
	c.add_child(b_ir)
	c.add_child(b_voltar)
	_botoes_acao.append(b_ir)

func _escolher_dificuldade(i: int) -> void:
	_dificuldade = i
	for k in range(_botoes_dif.size()):
		_botoes_dif[k].button_pressed = (k == i)

func _comecar() -> void:
	if _ocupado:
		return
	set_status("Iniciando...")
	host_requested.emit(Identidade.nome(), _dificuldade, _modo_solo)

# ---------------------------------------------------------------- configurações

func _linha(c: Control, texto: String, ctl: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := _rotulo(texto, 18)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size = Vector2(340, 0)
	h.add_child(l)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctl)
	c.add_child(h)

func _slider(minv: float, maxv: float, val: float, passo: float, ao_mudar: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = passo
	s.value = val
	s.custom_minimum_size = Vector2(240, 26)
	s.value_changed.connect(ao_mudar)
	SomUI.slider(s)   # depois do ao_mudar: o tique do volume sai no volume novo
	return s

func _secao(texto: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(_espaco(8))
	v.add_child(_rotulo(texto, 20, Color(0.72, 0.5, 0.44)))
	var linha := ColorRect.new()
	linha.color = Color(0.45, 0.08, 0.06, 0.8)
	linha.custom_minimum_size = Vector2(0, 2)
	v.add_child(linha)
	return v

# Ícone da caixa de marcar desenhado aqui (o padrão some no fundo escuro)
func _icone_caixa(marcada: bool) -> ImageTexture:
	var t := 22
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(t):
		for x in range(t):
			var borda := x < 2 or y < 2 or x >= t - 2 or y >= t - 2
			if borda:
				img.set_pixel(x, y, Color(0.75, 0.68, 0.64))
			elif marcada and x >= 5 and y >= 5 and x < t - 5 and y < t - 5:
				img.set_pixel(x, y, COR_SANGUE_CLARO)
			else:
				img.set_pixel(x, y, Color(0.08, 0.02, 0.02, 0.9))
	return ImageTexture.create_from_image(img)

func _caixa_marcar(val: bool, ao_mudar: Callable) -> CheckBox:
	var cb := CheckBox.new()
	cb.button_pressed = val
	cb.add_theme_font_override("font", _fonte)
	cb.add_theme_icon_override("checked", _icone_caixa(true))
	cb.add_theme_icon_override("unchecked", _icone_caixa(false))
	cb.add_theme_icon_override("checked_disabled", _icone_caixa(true))
	cb.add_theme_icon_override("unchecked_disabled", _icone_caixa(false))
	cb.toggled.connect(ao_mudar)
	SomUI.caixa(cb)
	return cb

var _ui_qualidade: OptionButton
var _ui_escala: HSlider
var _ui_sombras: CheckBox
var _ui_efeitos: CheckBox
var _carregando_ui: bool = false

func _construir_configuracoes() -> void:
	var c := _tela("config", 760.0, true)
	c.add_child(_rotulo("CONFIGURAÇÕES", 34, COR_SANGUE_CLARO))
	c.add_child(_secao("SOM"))
	_linha(c, "Volume geral", _slider(0.0, 1.0, Config.vol_geral, 0.05, func(v: float) -> void:
		Config.vol_geral = v; Config.aplicar(get_tree())))
	_linha(c, "Música e ambiente", _slider(0.0, 1.0, Config.vol_musica, 0.05, func(v: float) -> void:
		Config.vol_musica = v; Config.aplicar(get_tree())))
	c.add_child(_secao("IMAGEM (para rodar em qualquer PC)"))
	_ui_qualidade = OptionButton.new()
	_ui_qualidade.add_item("Baixo (PC fraco)", 0)
	_ui_qualidade.add_item("Médio", 1)
	_ui_qualidade.add_item("Alto", 2)
	_ui_qualidade.select(Config.qualidade)
	_ui_qualidade.add_theme_font_override("font", _fonte)
	_ui_qualidade.add_theme_font_size_override("font_size", 18)
	_ui_qualidade.get_popup().add_theme_font_override("font", _fonte)
	_ui_qualidade.item_selected.connect(_ao_escolher_qualidade)
	SomUI.opcoes(_ui_qualidade)
	_linha(c, "Qualidade", _ui_qualidade)
	_ui_escala = _slider(0.5, 1.0, Config.escala_3d, 0.05, func(v: float) -> void:
		if not _carregando_ui:
			Config.escala_3d = v; Config.aplicar(get_tree()))
	_linha(c, "Resolução do 3D", _ui_escala)
	_ui_sombras = _caixa_marcar(Config.sombras, func(on: bool) -> void:
		if not _carregando_ui:
			Config.sombras = on; Config.aplicar(get_tree()))
	_linha(c, "Sombras", _ui_sombras)
	_ui_efeitos = _caixa_marcar(Config.efeitos, func(on: bool) -> void:
		if not _carregando_ui:
			Config.efeitos = on; Config.aplicar(get_tree()))
	_linha(c, "Efeitos pesados (oclusão de ambiente)", _ui_efeitos)
	_linha(c, "Visual retrô (PS1: pixelado, poucas cores)", _caixa_marcar(Config.retro, func(on: bool) -> void:
		Config.retro = on; Config.aplicar(get_tree())))
	_linha(c, "Granulado, vinheta e desfoque", _caixa_marcar(Config.pos_processo, func(on: bool) -> void:
		Config.pos_processo = on; Config.aplicar(get_tree())))
	_linha(c, "Brilho", _slider(0.7, 1.5, Config.brilho, 0.05, func(v: float) -> void:
		Config.brilho = v; Config.aplicar(get_tree())))
	_linha(c, "Tela cheia", _caixa_marcar(Config.tela_cheia, func(on: bool) -> void:
		Config.tela_cheia = on; Config.aplicar(get_tree())))
	_linha(c, "Sincronia vertical (VSync)", _caixa_marcar(Config.vsync, func(on: bool) -> void:
		Config.vsync = on; Config.aplicar(get_tree())))
	c.add_child(_secao("TESTE (sem Steam)"))
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "IP do anfitrião (ex.: 26.10.20.30)"
	_ip_edit.custom_minimum_size = Vector2(0, 34)
	_ip_edit.add_theme_font_override("font", _fonte)
	_ip_edit.add_theme_font_size_override("font_size", 18)
	_ip_edit.text_submitted.connect(func(_t: String) -> void: _entrar_por_ip())
	var b_ip := _botao("ENTRAR POR IP", 20)
	b_ip.pressed.connect(_entrar_por_ip)
	_linha(c, "Entrar numa sala", _ip_edit)
	c.add_child(b_ip)
	c.add_child(_espaco(6))
	var b_voltar := _botao("VOLTAR E SALVAR", 24)
	b_voltar.set_meta("som_ui", "voltar")
	b_voltar.pressed.connect(func() -> void:
		Config.salvar()
		_mostrar("principal"))
	c.add_child(b_voltar)

# ---------------------------------------------------------------- créditos

const CREDITOS := [
	["JOGO", "Criação, programação e design: Mateus (Tweuz)\nCom ajuda de IA: Claude (Anthropic)"],
	["MOTOR", "Feito com Godot Engine (licença MIT)\nGodot Engine © Juan Linietsky, Ariel Manzur e colaboradores. godotengine.org/license"],
	["TEXTURAS", "Poly Haven (polyhaven.com), CC0: domínio público"],
	["MODELOS 3D", "Graveyard Kit, de Kenney (kenney.nl), CC0\nCriatura e figura: a partir de modelos de valaki123654780 e Champ_Here (meshy.ai), CC0;\nmodelos gerados com IA (Stable Fast 3D), com esqueleto e animações feitos para este jogo\nÁrvores mortas, corvos, anjos, itens e capela: feitos por código para este jogo"],
	["SONS", "RPG Audio, de Kenney (kenney.nl), CC0\nOpenGameArt.org (CC0): IgnasD (vento), sketchman3 (vento), pauliuw (gritos),\nqubodup (gemidos), mirceakitsune (sussurros), rubberduck e AntumDeluge (monstro e risadas)
CC-BY 3.0: Little Robot Sound Factory (Horror Sound Effects Library) e lichreaper (Lich's Horror Voicepack), opengameart.org"],
	["VOZES", "Falas em português geradas por IA (Kokoro-82M, Apache 2.0), geradas antes do lançamento e processadas para este jogo"],
	["FONTES", "Fontes do sistema (Georgia / Times New Roman)"],
	["OBRIGADO", "A quem testou o jogo com a gente. Volte enquanto pode."],
]

func _construir_creditos() -> void:
	var c := _tela("creditos", 760.0, true)
	c.add_child(_rotulo("CRÉDITOS", 34, COR_SANGUE_CLARO))
	for item in CREDITOS:
		c.add_child(_secao(item[0]))
		c.add_child(_rotulo(item[1], 17))
	c.add_child(_espaco(10))
	var b_voltar := _botao("VOLTAR", 24)
	b_voltar.set_meta("som_ui", "voltar")
	b_voltar.pressed.connect(func() -> void: _mostrar("principal"))
	c.add_child(b_voltar)

func _ao_escolher_qualidade(idx: int) -> void:
	Config.aplicar_preset(idx)
	SomUI.silenciar(0.1)   # as caixas e o slider mudam sozinhos: sem chuva de sons
	_carregando_ui = true
	_ui_escala.value = Config.escala_3d
	_ui_sombras.button_pressed = Config.sombras
	_ui_efeitos.button_pressed = Config.efeitos
	_carregando_ui = false
	Config.aplicar(get_tree())

func _entrar_por_ip() -> void:
	if _ocupado:
		return
	var ip: String = _ip_edit.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	set_status("Conectando a " + ip + "...")
	join_requested.emit(ip, Identidade.nome())

# ---------------------------------------------------------------- status (usado pelo network_manager)

func set_status(text: String) -> void:
	if _status:
		_status.text = text
	# Bloqueia os botões enquanto conecta/inicia; libera quando vier outra mensagem
	_ocupado = text.begins_with("Conectando") or text.begins_with("Iniciando")
	for b in _botoes_acao:
		b.disabled = _ocupado
