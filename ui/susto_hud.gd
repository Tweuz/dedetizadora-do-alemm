extends Control
# ==============================================================================
# SUSTO DA CAPTURA (fica no nó HUD/JumpscareControl do player.tscn)
# ==============================================================================
# O player.gd monta o susto antigo (rosto desenhado, sons do banco) quando é
# capturado. Este script esconde essas camadas e toca o susto novo por cima:
# o rosto do monstro novo em close (renders em assets/susto/rosto_N.png), zoom
# rápido, tremor de câmera, vinheta, flash vermelho e o GRITO (audio/voz_padre,
# via scripts/vozes_padre.gd). Uma versão por captura, cada uma mais forte:
#   1ª (1,1 s): rosto encarando -> boca abre; grito.
#   2ª (1,3 s): boca abre mais rápido, pisca, grito + rosnado, tremor maior.
#   3ª (1,5 s): boca escancarada, estroboscópio vermelho, dois gritos + rosnado.
# Nada de rede: roda só na tela de quem foi pego (o player.gd já filtra isso).

const VozesPadre := preload("res://scripts/vozes_padre.gd")
const Susto := preload("res://scripts/susto.gd")
const ROSTOS := [
	preload("res://assets/susto/rosto_1.png"),
	preload("res://assets/susto/rosto_2.png"),
	preload("res://assets/susto/rosto_3.png"),
]
const DURACAO := [1.1, 1.3, 1.5]
const TREMOR := [0.045, 0.075, 0.11]         # câmera (h/v_offset, em metros)
# Grito do susto (rodada 5): grito humano grave + grito do monstro + soco grave, saturado
# e bem mais alto (audio/susto, montado de audio/voz_padre e da Horror Sound Library)
const GRITOS := [
	preload("res://audio/susto/grito_susto_1.ogg"),
	preload("res://audio/susto/grito_susto_2.ogg"),
	preload("res://audio/susto/grito_susto_3.ogg"),
]
const VOLUME := [3.0, 4.5, 6.0]
# Rosto com aberração de cor, faixas de glitch e chiado (mais forte a cada captura)
const SHADER_ROSTO := """
shader_type canvas_item;
uniform float forca = 0.5;
uniform float semente = 0.0;
float h(float n) { return fract(sin(n * 91.345 + semente) * 47453.53); }
void fragment() {
	vec2 uv = UV;
	float faixa = floor(uv.y * 24.0 + floor(TIME * 18.0) * 7.0);
	float sorte = h(faixa);
	if (sorte > 1.0 - 0.18 * forca) {
		uv.x += (h(faixa + 3.0) - 0.5) * 0.12 * forca;
	}
	float ab = 0.012 * forca * (0.6 + 0.4 * sin(TIME * 40.0));
	float r = texture(TEXTURE, uv + vec2(ab, 0.0)).r;
	vec4 c = texture(TEXTURE, uv);
	float b = texture(TEXTURE, uv - vec2(ab, 0.0)).b;
	vec3 cor = vec3(r, c.g, b);
	float chiado = h(floor(uv.x * 160.0) + floor(uv.y * 160.0) * 13.0 + floor(TIME * 30.0)) - 0.5;
	cor += chiado * 0.12 * forca;
	COLOR = vec4(cor, c.a) * COLOR;
}
"""

var _rodando := false
var _idx := 0
var _frase := ""

func _ready() -> void:
	child_entered_tree.connect(_filho)
	visibility_changed.connect(_visivel)

# Tudo que o player.gd cria na hora do susto fica invisível (este script desenha o novo)
func _filho(n: Node) -> void:
	if n.has_meta("susto_novo") or not (n is CanvasItem):
		return
	(n as CanvasItem).modulate = Color(1, 1, 1, 0)
	if n is Label:
		_frase = (n as Label).text
		var tam: int = (n as Label).get_theme_font_size("font_size")
		_idx = clampi(int(round((tam - 40) / 6.0)), 0, 2)

func _visivel() -> void:
	if visible and not _rodando:
		_comecar.call_deferred()

func tocar(indice: int, frase: String = "") -> void:
	# (para testes e prints: toca o susto sem o player.gd)
	_idx = clampi(indice, 0, 2)
	_frase = frase
	visible = true
	if not _rodando:
		_comecar()

func _novo(n: CanvasItem) -> CanvasItem:
	n.set_meta("susto_novo", true)
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(n)
	return n

func _comecar() -> void:
	_rodando = true
	var idx := _idx
	var dur: float = DURACAO[idx]
	var tela := get_viewport_rect().size

	var fundo := _novo(ColorRect.new()) as ColorRect
	fundo.color = Color(0, 0, 0, 0.0)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var rosto := _novo(TextureRect.new()) as TextureRect
	rosto.texture = ROSTOS[0]
	rosto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rosto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rosto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var lado: float = tela.y * (1.05 + 0.1 * idx)
	rosto.size = Vector2(lado, lado)
	rosto.position = (tela - rosto.size) / 2.0
	rosto.pivot_offset = rosto.size / 2.0
	rosto.scale = Vector2.ONE * 0.3
	rosto.modulate = Color(1, 0.92, 0.88)
	var sh := Shader.new()
	sh.code = SHADER_ROSTO
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("forca", 0.45 + 0.3 * idx)
	mat.set_shader_parameter("semente", randf() * 100.0)
	rosto.material = mat

	var vinheta := _novo(TextureRect.new()) as TextureRect
	vinheta.texture = Susto.fazer_vinheta()
	vinheta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vinheta.stretch_mode = TextureRect.STRETCH_SCALE

	var flash := _novo(ColorRect.new()) as ColorRect
	flash.color = Color(0.85, 0.0, 0.0, 0.9)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var texto := _novo(Label.new()) as Label
	texto.text = _frase
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.add_theme_font_size_override("font_size", int(tela.y * (0.05 + 0.006 * idx)))
	texto.add_theme_color_override("font_color", Color(0.8, 0.04, 0.04))
	texto.add_theme_color_override("font_outline_color", Color.BLACK)
	texto.add_theme_constant_override("outline_size", 12)
	texto.size = Vector2(tela.x, tela.y * 0.12)
	texto.position = Vector2(0, tela.y * 0.82)
	texto.visible = false

	# som: grito (e rosnado/segundo grito nas capturas seguintes)
	_som(GRITOS[idx], VOLUME[idx], 1.0)
	if idx >= 1:
		_som(VozesPadre.sortear("rosnado"), VOLUME[idx] - 4.0, 0.8)
	if idx >= 2:
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			_som(VozesPadre.sortear("grito_captura"), VOLUME[idx] - 3.0, 0.72))

	# pulo do rosto (0,09 s) e o escuro atrás
	var t_in := create_tween().set_parallel()
	t_in.tween_property(rosto, "scale", Vector2.ONE * 1.0, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t_in.tween_property(fundo, "color:a", 0.88, 0.09)
	t_in.tween_property(flash, "color:a", 0.0, 0.14 + 0.04 * idx)

	var cam := get_viewport().get_camera_3d()
	var t := 0.0
	var prox_flash := 0.25
	while t < dur:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(rosto):
			_rodando = false
			return
		var dt := get_process_delta_time()
		t += dt
		var k := t / dur
		# boca abrindo: 1ª devagar; 2ª rápido; 3ª já escancarada e alternando
		var quadro := 0
		match idx:
			0:
				quadro = 0 if t < 0.18 else (1 if t < 0.6 else 2)
			1:
				quadro = 1 if t < 0.12 else 2
				if fmod(t, 0.16) < 0.04:
					quadro = 1
			_:
				quadro = 2 if fmod(t, 0.1) < 0.07 else 1
		rosto.texture = ROSTOS[quadro]
		# depois do pulo, avança devagar para cima de você e treme
		if t > 0.09:
			var esc: float = 1.0 + (0.12 + 0.08 * idx) * k
			rosto.scale = Vector2.ONE * esc
		var tr: float = (8.0 + 6.0 * idx) * (1.0 - 0.4 * k)
		rosto.position = (tela - rosto.size) / 2.0 + Vector2(0, -tela.y * 0.06) + Vector2(randf_range(-tr, tr), randf_range(-tr, tr))
		rosto.rotation = randf_range(-0.02, 0.02) * (1 + idx)
		rosto.modulate = Color(1, 0.92, 0.88).lerp(Color(1, 0.45, 0.4), k * (0.4 + 0.3 * idx))
		if cam:
			var m: float = TREMOR[idx] * (1.0 - 0.5 * k)
			cam.h_offset = randf_range(-m, m)
			cam.v_offset = randf_range(-m, m)
		texto.visible = t > 0.25 and _frase != ""
		# flashes vermelhos (mais na 2ª e muitos na 3ª)
		prox_flash -= dt
		if idx >= 1 and prox_flash <= 0.0:
			flash.color.a = 0.55 if idx == 1 else 0.75
			var tf := create_tween()
			tf.tween_property(flash, "color:a", 0.0, 0.08)
			prox_flash = 0.3 if idx == 1 else 0.12
	if cam and is_instance_valid(cam):
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	# corte seco para o preto, que some devagar
	rosto.visible = false
	vinheta.visible = false
	texto.visible = false
	flash.color = Color(0, 0, 0, 1)
	var fim := create_tween()
	fim.tween_property(flash, "color:a", 0.0, 0.6)
	fim.parallel().tween_property(fundo, "color:a", 0.0, 0.6)
	await fim.finished
	for n in [fundo, rosto, vinheta, flash, texto]:
		if is_instance_valid(n):
			n.queue_free()
	_rodando = false

func _som(s: AudioStream, vol: float, tom: float) -> void:
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = tom
	p.bus = &"Master"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
