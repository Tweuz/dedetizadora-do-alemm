extends CanvasLayer

# ==============================================================================
# TELA DE MORTE ("VOCÊ MORREU", sangue escorrendo, botões num canto pra espiar os
# outros) e tela do FIM do jogo. Criada pelo network_manager (grupo "tela_fim").
# Os botões chamam o network_manager: recomecar_partida / ir_ao_menu.
# ==============================================================================

const SomUI = preload("res://scripts/som_ui.gd")
const Config = preload("res://scripts/configuracoes.gd")
const SoundBank = preload("res://scripts/sound_bank.gd")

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
	if _em_final and _cena_fim != null:
		_process_final(dt)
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
	if (_ativo and _todos) or _em_final:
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
	if _em_final:
		return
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
	var noite := _nm().get_node_or_null("Noite") if _nm() else null
	var vigilia: bool = noite != null and noite.get("ativa") == true
	_sub.text = "Ninguém viu o amanhecer." if vigilia else "Ninguém saiu do cemitério."
	if vigilia:
		noite.encerrar()   # o relógio para: senão amanhecia por cima da tela de morte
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

# ------------------------------------------------------------------ FIM DO JOGO

const PENT := Vector3(25.0, -3.5, -33.0)   # = puzzles_mundo.PENT_CENTRO (sala x 21..29, z -37,5..-28)
const CENA_HUMANO := "res://assets/padre/padre.glb"
const DURACAO_CENA := 15.0
# feixe: forte no meio, some nas bordas (silhueta) e no alto/baixo; listras subindo
const SHADER_FEIXE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 cor = vec4(1.0, 0.3, 0.12, 0.0);
uniform float t = 0.0;
void fragment() {
	float meio = pow(abs(dot(NORMAL, VIEW)), 2.5);
	float alto = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.55, UV.y);
	float listras = 0.75 + 0.25 * sin(UV.y * 30.0 + t * 4.0 + UV.x * 12.0);
	ALBEDO = cor.rgb;
	ALPHA = cor.a * meio * alto * listras;
}
"""
const CREDITOS_FIM: Array[String] = [
	"O Padre Eugênio finalmente descansa.\nOs pertences voltaram aos mortos.",
	"Vocês saem do cemitério antes do amanhecer.",
	"DEDETIZADORA DO ALÉM\num jogo de Mateus (Tweuz)",
	"Modelos: Kenney, Champ_Here e valaki123654780 (CC0)\nTexturas: ambientCG e Poly Haven (CC0)\nLista completa em Créditos, no menu.",
	"Obrigado por jogar.",
]

var _em_final: bool = false
var _cam: Camera3D
var _cam_antes: Camera3D
var _cena_fim: Node3D
var _figura: Node3D
var _brasas: CPUParticles3D
var _luz: OmniLight3D
var _feixe: MeshInstance3D
var _feixe_mat: ShaderMaterial
var _fade: ColorRect
var _faixas: Array[ColorRect] = []
var _t_fim: float = 0.0

# Chamado pela historia quando "final" vira true (em todas as máquinas)
func final() -> void:
	if _em_final:
		return
	_em_final = true
	_ativo = false
	if _tw:
		_tw.kill()
	_limpar()
	_raiz.visible = true
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_travar_jogador(true)
	_montar_cena()
	_montar_ui_final()
	_t_fim = 0.0
	set_process(true)
	var tw := create_tween()
	# 0-1,2 s: escurece e corta pra câmera da sala
	tw.tween_property(_fade, "color:a", 1.0, 1.2)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_cam):
			_cam.current = true)
	tw.tween_property(_fade, "color:a", 0.0, 1.5)
	tw.tween_interval(DURACAO_CENA - 2.7 - 2.0)
	# clarão e escuro
	tw.tween_callback(func() -> void: _fade.color = Color(1.0, 0.92, 0.85, 0.0))
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func() -> void: _fade.color = Color(0, 0, 0, 1))
	tw.tween_interval(0.6)
	tw.tween_callback(_fim_da_cena)
	_tocar_som("vento", -6.0, 0.6)

func _travar_jogador(sim: bool) -> void:
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			p.cutscene_lock = sim
			if p.get("hud") is CanvasLayer:
				(p.hud as CanvasLayer).visible = not sim
	# morto (espectador) não está no grupo: esconde o HUD dele também
	var eu := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var cena := get_tree().current_scene
	if cena:
		var no := cena.find_child(str(eu), true, false)
		if no and no.get("hud") is CanvasLayer:
			(no.hud as CanvasLayer).visible = not sim
			no.set("cutscene_lock", sim)

func _montar_cena() -> void:
	_cam_antes = get_viewport().get_camera_3d()
	_cena_fim = Node3D.new()
	_cena_fim.name = "CenaFinal"
	var raiz3d := get_tree().current_scene
	if raiz3d == null:
		raiz3d = get_tree().root
	raiz3d.add_child(_cena_fim)
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.near = 0.05
	_cena_fim.add_child(_cam)
	_posicionar_camera(0.0)
	# luz que sobe do pentagrama (vermelha -> branca)
	_luz = OmniLight3D.new()
	_luz.position = PENT + Vector3(0, 0.6, 0)
	_luz.omni_range = 9.0
	_luz.light_color = Color(1.0, 0.25, 0.1)
	_luz.light_energy = 0.3
	_luz.shadow_enabled = false
	_cena_fim.add_child(_luz)
	# feixe de luz (cilindro aditivo, sem sombra)
	var cil := CylinderMesh.new()
	cil.top_radius = 0.9
	cil.bottom_radius = 1.3
	cil.height = 3.6
	cil.radial_segments = 20
	cil.cap_top = false
	cil.cap_bottom = false
	_feixe_mat = ShaderMaterial.new()
	var shf := Shader.new()
	shf.code = SHADER_FEIXE
	_feixe_mat.shader = shf
	_feixe = MeshInstance3D.new()
	_feixe.mesh = cil
	_feixe.material_override = _feixe_mat
	_feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_feixe.position = PENT + Vector3(0, 1.8, 0)
	_cena_fim.add_child(_feixe)
	# a figura do padre no meio do pentagrama, de pé, que se desfaz em brasas
	var ps = load(CENA_HUMANO) if ResourceLoader.exists(CENA_HUMANO) else null
	if ps is PackedScene:
		_figura = (ps as PackedScene).instantiate() as Node3D
		_figura.scale = Vector3.ONE * 0.95
		_figura.position = PENT + Vector3(0, -0.2, 0)
		_figura.rotation.y = 0.0   # o modelo olha para +Z (para a câmera no começo)
		_cena_fim.add_child(_figura)
		preload("res://scripts/padre_monstro.gd").tom_padre(_figura)
		var ap := _figura.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("em_pe"):
			ap.get_animation("em_pe").loop_mode = Animation.LOOP_LINEAR
			ap.play("em_pe")
		_transp_figura(1.0)
	_brasas = CPUParticles3D.new()
	_brasas.amount = 140
	_brasas.lifetime = 2.6
	_brasas.emitting = false
	_brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_brasas.emission_box_extents = Vector3(0.35, 0.9, 0.25)
	_brasas.direction = Vector3(0, 1, 0)
	_brasas.spread = 25.0
	_brasas.gravity = Vector3(0, 0.6, 0)
	_brasas.initial_velocity_min = 0.3
	_brasas.initial_velocity_max = 1.1
	_brasas.scale_amount_min = 0.5
	_brasas.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var mb := StandardMaterial3D.new()
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mb.vertex_color_use_as_albedo = true
	mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mb.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = mb
	_brasas.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	grad.set_color(1, Color(0.6, 0.05, 0.0, 0.0))
	_brasas.color_ramp = grad
	_brasas.position = PENT + Vector3(0, 0.9, 0)
	_cena_fim.add_child(_brasas)

func _transp_figura(v: float) -> void:
	if _figura == null:
		return
	for mi in _figura.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).transparency = v

func _posicionar_camera(u: float) -> void:
	if _cam == null:
		return
	# gira 70 graus em volta do pentagrama e chega mais perto
	var ang: float = lerpf(-0.35, 0.85, u)
	var r: float = lerpf(3.4, 2.4, u)
	var alt: float = lerpf(2.3, 1.7, u)
	var pos := PENT + Vector3(sin(ang) * r, alt, cos(ang) * r)
	_cam.global_position = pos
	_cam.look_at(PENT + Vector3(0, 1.15, 0), Vector3.UP)

func _process_final(dt: float) -> void:
	_t_fim += dt
	var u: float = clampf((_t_fim - 1.2) / (DURACAO_CENA - 1.2), 0.0, 1.0)
	_posicionar_camera(u)
	var t := _t_fim
	# 2-5 s: a figura aparece no meio da luz; 5-11 s treme e vira brasa; 11-13 s some
	if t < 2.0:
		_transp_figura(1.0)
	elif t < 5.0:
		_transp_figura(1.0 - (t - 2.0) / 3.0 * 0.95)
	elif t < 13.0:
		_transp_figura(lerpf(0.05, 1.0, clampf((t - 7.0) / 6.0, 0.0, 1.0)))
		if _figura:
			var k: float = clampf((t - 5.0) / 6.0, 0.0, 1.0)
			_figura.position = PENT + Vector3(randf_range(-1, 1) * 0.02 * k, -0.2 + 0.25 * k, randf_range(-1, 1) * 0.02 * k)
	else:
		_transp_figura(1.0)
	if _brasas:
		_brasas.emitting = t > 5.0 and t < 12.5
	var luz_k: float = clampf((t - 1.5) / 9.0, 0.0, 1.0)
	if _luz:
		_luz.light_energy = lerpf(0.3, 4.5, luz_k * luz_k) * (1.0 + 0.08 * sin(t * 23.0))
		_luz.light_color = Color(1.0, 0.25, 0.1).lerp(Color(1.0, 0.92, 0.8), luz_k)
	if _feixe_mat:
		var a: float = clampf((t - 3.0) / 6.0, 0.0, 1.0) * 0.55
		var cor: Color = Color(1.0, 0.3, 0.12).lerp(Color(1.0, 0.9, 0.75), luz_k)
		cor.a = a
		_feixe_mat.set_shader_parameter("cor", cor)
		_feixe_mat.set_shader_parameter("t", t)
		_feixe.scale = Vector3(lerpf(0.4, 1.0, luz_k), 1.0, lerpf(0.4, 1.0, luz_k))

func _montar_ui_final() -> void:
	# faixas de cinema
	for topo in [true, false]:
		var f := ColorRect.new()
		f.color = Color(0, 0, 0, 1)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if topo else Control.PRESET_BOTTOM_WIDE)
		if topo:
			f.offset_bottom = 0.0
		else:
			f.offset_top = 0.0
		_raiz.add_child(f)
		_faixas.append(f)
		var alvo: float = 78.0
		var tw := create_tween()
		if topo:
			tw.tween_property(f, "offset_bottom", alvo, 1.5).set_delay(1.2)
		else:
			tw.tween_property(f, "offset_top", -alvo, 1.5).set_delay(1.2)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(_fade)

func _tocar_som(nome: String, vol: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SoundBank.get_sound(nome)
	p.volume_db = vol
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _fim_da_cena() -> void:
	# volta a câmera do jogador (atrás do preto) e mostra os créditos
	if is_instance_valid(_cena_fim):
		_cena_fim.queue_free()
	_cena_fim = null
	_cam = null
	_brasas = null
	_luz = null
	_feixe_mat = null
	_figura = null
	if is_instance_valid(_cam_antes):
		_cam_antes.current = true
	var caixa := VBoxContainer.new()
	caixa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(caixa)
	var l := _rotulo("", 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caixa.add_child(l)
	var tw := create_tween()
	for i in range(CREDITOS_FIM.size()):
		var txt: String = CREDITOS_FIM[i]
		var tam: int = 40 if txt.begins_with("DEDETIZADORA") else (20 if txt.begins_with("Modelos") else 28)
		tw.tween_callback(func() -> void:
			l.text = txt
			l.add_theme_font_size_override("font_size", tam)
			l.add_theme_color_override("font_color", COR_SANGUE_CLARO if tam == 40 else COR_TEXTO))
		tw.tween_property(l, "modulate:a", 1.0, 0.7).from(0.0)
		tw.tween_interval(1.4 if i < CREDITOS_FIM.size() - 1 else 1.0)
		tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void:
		caixa.queue_free()
		_opcoes_final())

var _titulo_final: String = "FIM"

# Vigília: chegou o amanhecer (chamado pelo nó Noite em todos os PCs)
func amanheceu() -> void:
	if _em_final:
		return
	_em_final = true
	_ativo = false
	if _tw:
		_tw.kill()
	_limpar()
	_raiz.visible = true
	_titulo_final = "AMANHECEU"
	_travar_jogador(true)
	if _fade == null or not is_instance_valid(_fade):
		_fade = ColorRect.new()
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_raiz.add_child(_fade)
	_fade.color = Color(0.95, 0.9, 0.8, 0.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 3.0)
	tw.tween_callback(func() -> void: _fade.color = Color(0, 0, 0, 1))
	tw.tween_interval(0.8)
	tw.tween_callback(_opcoes_final)

func _opcoes_final() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for f in _faixas:
		if is_instance_valid(f):
			f.queue_free()
	_faixas.clear()
	var c := VBoxContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.add_theme_constant_override("separation", 6)
	c.custom_minimum_size = Vector2(380, 0)
	_raiz.add_child(c)
	var tit := _rotulo(_titulo_final, 64, COR_SANGUE_CLARO)
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(tit)
	var b1 := _botao("JOGAR DE NOVO", 24)
	b1.pressed.connect(_jogar_de_novo)
	var b2 := _botao("OUTRO MAPA  (em breve)", 24)
	b2.disabled = true
	b2.focus_mode = Control.FOCUS_NONE
	var b3 := _botao("OUTRA DIFICULDADE", 24)
	b3.pressed.connect(func() -> void:
		var h := get_tree().current_scene.find_child("Historia", true, false) if get_tree().current_scene else null
		var so: bool = h.solo() if h and h.has_method("solo") else false
		_nm().ir_ao_menu("", "dificuldade", so))
	var b4 := _botao("MENU", 24)
	b4.set_meta("som_ui", "voltar")
	b4.pressed.connect(func() -> void: _nm().ir_ao_menu(""))
	var b5 := _botao("SAIR", 24)
	b5.pressed.connect(_sair)
	for b in [b1, b2, b3, b4, b5]:
		c.add_child(b)
	_aviso = _rotulo("", 16, Color(0.75, 0.68, 0.6))
	c.add_child(_aviso)
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.8)
	b1.grab_focus()
