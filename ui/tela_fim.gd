extends CanvasLayer

# ==============================================================================
# TELA DE MORTE ("VOCÊ MORREU", sangue escorrendo, botões num canto pra espiar os
# outros) e tela do FIM do jogo. Criada pelo network_manager (grupo "tela_fim").
# Os botões chamam o network_manager: recomecar_partida / ir_ao_menu.
# ==============================================================================

const SomUI = preload("res://scripts/som_ui.gd")
const Config = preload("res://scripts/configuracoes.gd")

const COR_TEXTO := Color(0.82, 0.78, 0.74)
const COR_SANGUE := Color(0.62, 0.05, 0.05)
const COR_SANGUE_CLARO := Color(0.9, 0.18, 0.12)

# Sangue escorrendo do topo: cada coluna tem um filete com velocidade própria (barato: só contas).
const SHADER_SANGUE := """
shader_type canvas_item;
uniform float t = 0.0;          // tempo desde a morte
uniform float fundo = 0.85;     // escuro atrás (1 = tela toda tapada)
uniform float alcance = 1.0;    // até onde o sangue desce (0..1.4)
float h(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float col = floor(uv.x * 90.0);
	float r = h(col);
	float r2 = h(col + 31.7);
	float larg = mix(0.25, 0.9, r2);
	float dentro = abs(fract(uv.x * 90.0) - 0.5) * 2.0;
	// comprimento do filete: cresce com o tempo e varia por coluna
	float comp = (0.05 + 0.55 * r * r) * alcance * clamp(t * (0.12 + 0.25 * r), 0.0, 1.6);
	comp += 0.03 * sin(uv.x * 40.0 + r * 6.0);
	float gota = step(uv.y, comp) * step(dentro, larg);
	// ponta mais grossa (a gota pendurada)
	float ponta = smoothstep(0.02, 0.0, abs(uv.y - comp)) * step(dentro, min(1.0, larg + 0.35));
	// faixa contínua no topo
	float topo = smoothstep(0.06 + 0.04 * r, 0.0, uv.y);
	float s = clamp(max(max(gota, ponta), topo), 0.0, 1.0);
	vec3 sangue = mix(vec3(0.32, 0.0, 0.0), vec3(0.6, 0.03, 0.02), r2 * (1.0 - uv.y));
	float vinheta = smoothstep(0.25, 0.85, distance(uv, vec2(0.5)));
	vec4 escuro = vec4(mix(vec3(0.0), vec3(0.12, 0.0, 0.0), vinheta), fundo * mix(0.75, 1.0, vinheta));
	COLOR = mix(escuro, vec4(sangue, 1.0), s);
}
"""

var _fonte: Font
var _raiz: Control
var _sangue: ColorRect
var _mat: ShaderMaterial
var _titulo: Label
var _sub: Label
var _dica: Label
var _caixa_botoes: VBoxContainer
var _aviso: Label
var _t: float = 0.0
var _ativo: bool = false
var _todos: bool = false
var _tw: Tween

func _ready() -> void:
	layer = 85
	add_to_group("tela_fim")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "serif"])
	_fonte = sf
	_raiz = Control.new()
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.visible = false
	add_child(_raiz)
	SomUI.preparar(self)

func _process(dt: float) -> void:
	if not _ativo:
		return
	_t += dt
	if _mat:
		_mat.set_shader_parameter("t", _t)

func _rotulo(texto: String, tam: int, cor: Color = COR_TEXTO) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", _fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _estilo(cor: Color, borda: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.border_width_left = 3
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s

func _botao(texto: String, tam: int = 20) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", _fonte)
	b.add_theme_font_size_override("font_size", tam)
	b.add_theme_color_override("font_color", COR_TEXTO)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.38, 0.35, 0.34))
	b.add_theme_stylebox_override("normal", _estilo(Color(0, 0, 0, 0.35)))
	b.add_theme_stylebox_override("hover", _estilo(Color(0.25, 0.0, 0.0, 0.75), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("focus", _estilo(Color(0.25, 0.0, 0.0, 0.75), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("pressed", _estilo(Color(0.4, 0.0, 0.0, 0.85), COR_SANGUE_CLARO))
	b.add_theme_stylebox_override("disabled", _estilo(Color(0, 0, 0, 0.25)))
	b.mouse_entered.connect(func() -> void: b.grab_focus() if not b.disabled else null)
	SomUI.botao(b)
	return b

func _limpar() -> void:
	for c in _raiz.get_children():
		c.queue_free()
	_sangue = null
	_mat = null

func _nm() -> Node:
	return get_parent()

func _eh_host() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
		and multiplayer.is_server()

# ------------------------------------------------------------------ MORTE

# Quem morreu (só na máquina dele). Mostra o título grande, depois encolhe e deixa espiar.
func morreu() -> void:
	if _ativo and _todos:
		return
	_montar_morte()
	_todos = false
	_raiz.visible = true
	_ativo = true
	_t = 0.0
	_sangue.modulate.a = 0.0
	_titulo.modulate.a = 0.0
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_interval(0.6)   # deixa o susto/corte acabar
	_tw.tween_property(_sangue, "modulate:a", 1.0, 0.8)
	_tw.parallel().tween_property(_titulo, "modulate:a", 1.0, 1.2)
	_tw.tween_interval(3.2)
	# encolhe pra espiar: o escuro some, o sangue fica só no alto, título sobe
	_tw.tween_method(func(v: float) -> void:
		if _mat:
			_mat.set_shader_parameter("fundo", lerpf(0.88, 0.0, v))
			_mat.set_shader_parameter("alcance", lerpf(1.0, 0.28, v))
		_titulo.add_theme_font_size_override("font_size", int(lerpf(84.0, 40.0, v)))
		_y_titulo(lerpf(_meio() - 140.0, 14.0, v))
		, 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	_tw.tween_callback(func() -> void:
		_caixa_botoes.visible = true
		_dica.visible = true
		_caixa_botoes.modulate.a = 0.0
		create_tween().tween_property(_caixa_botoes, "modulate:a", 1.0, 0.5))

# Todos morreram: fim da partida, tela tapada, cursor solto.
func todos_morreram() -> void:
	if not _ativo:
		_montar_morte()
		_raiz.visible = true
		_ativo = true
		_t = 2.0
	_todos = true
	if _tw:
		_tw.kill()
	_titulo.text = "VOCÊ MORREU"
	_titulo.add_theme_font_size_override("font_size", 84)
	_y_titulo(_meio() - 140.0)
	_titulo.modulate.a = 1.0
	_sub.text = "Ninguém saiu do cemitério."
	_sub.visible = true
	_dica.visible = false
	_caixa_botoes.visible = true
	_caixa_botoes.modulate.a = 1.0
	_tw = create_tween()
	_tw.tween_property(_sangue, "modulate:a", 1.0, 0.6)
	_tw.parallel().tween_method(func(v: float) -> void:
		if _mat:
			_mat.set_shader_parameter("fundo", lerpf(0.0, 0.92, v))
			_mat.set_shader_parameter("alcance", lerpf(0.28, 1.1, v))
		, 0.0, 1.0, 1.5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _meio() -> float:
	return get_viewport().get_visible_rect().size.y * 0.5

func _y_titulo(y: float) -> void:
	_titulo.offset_top = y
	_titulo.offset_bottom = y + 110.0

func _montar_morte() -> void:
	_limpar()
	_sangue = ColorRect.new()
	_sangue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sangue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER_SANGUE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("fundo", 0.88)
	_mat.set_shader_parameter("alcance", 1.0)
	_sangue.material = _mat
	_raiz.add_child(_sangue)
	_titulo = _rotulo("VOCÊ MORREU", 84, COR_SANGUE_CLARO)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_raiz.add_child(_titulo)
	_y_titulo(_meio() - 140.0)
	_sub = _rotulo("", 22)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_sub.offset_top = _meio() - 20.0
	_sub.offset_bottom = _meio() + 20.0
	_sub.visible = false
	_raiz.add_child(_sub)
	_dica = _rotulo("Clique: espiar outro jogador   ·   Esc: mostrar o cursor", 15, Color(0.6, 0.55, 0.5))
	_dica.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_dica.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dica.offset_top = -34.0
	_dica.visible = false
	_raiz.add_child(_dica)
	# botões no canto de baixo à direita (à esquerda fica o inventário)
	_caixa_botoes = VBoxContainer.new()
	_caixa_botoes.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_caixa_botoes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caixa_botoes.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_caixa_botoes.offset_right = -26.0
	_caixa_botoes.offset_bottom = -26.0
	_caixa_botoes.add_theme_constant_override("separation", 4)
	_caixa_botoes.visible = false
	_raiz.add_child(_caixa_botoes)
	var b1 := _botao("JOGAR DE NOVO")
	b1.pressed.connect(_jogar_de_novo)
	var b2 := _botao("VOLTAR AO MENU")
	b2.set_meta("som_ui", "voltar")
	b2.pressed.connect(func() -> void: _nm().ir_ao_menu(""))
	var b3 := _botao("SAIR DO JOGO")
	b3.pressed.connect(_sair)
	for b in [b1, b2, b3]:
		_caixa_botoes.add_child(b)
	_aviso = _rotulo("", 16, Color(0.75, 0.68, 0.6))
	_caixa_botoes.add_child(_aviso)

# Esc solta/prende o cursor enquanto espia (o menu de pausa não abre para quem morreu)
func _input(ev: InputEvent) -> void:
	if not _ativo or _todos or _caixa_botoes == null or not _caixa_botoes.visible:
		return
	if ev.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE \
			else Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()

func _jogar_de_novo() -> void:
	if _eh_host():
		_aviso.text = "Recomeçando para todos..."
		_nm().recomecar_partida()
	else:
		_aviso.text = "Aguardando o anfitrião..."

func _sair() -> void:
	Config.salvar()
	get_tree().quit()

func esconder() -> void:
	_ativo = false
	_raiz.visible = false
	if _tw:
		_tw.kill()
