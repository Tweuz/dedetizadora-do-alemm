extends RefCounted

# ==============================================================================
# CONFIGURAÇÕES DO JOGADOR (som e gráficos) - salvas em user://configuracoes.cfg
# ==============================================================================
# Qualidade: 0 = Baixo (PC fraco), 1 = Médio, 2 = Alto. Os itens abaixo podem ser
# mudados um a um depois de escolher a qualidade.

const ARQUIVO := "user://configuracoes.cfg"
const BUS_MUSICA := "Musica"

static var carregado: bool = false
static var qualidade: int = 1
static var tela_cheia: bool = true
static var vsync: bool = true
static var escala_3d: float = 0.8      # 0.5 a 1.0 (resolução de renderização)
static var sombras: bool = true
static var efeitos: bool = false       # ambiente pesado: oclusão de ambiente (SSAO)
static var brilho: float = 1.0         # 0.7 a 1.5
static var vol_geral: float = 0.8      # 0 a 1
static var vol_musica: float = 0.7     # 0 a 1
static var pos_processo: bool = true   # granulado, vinheta e desfoque nas bordas (scripts/pos_processo.gd)
static var retro: bool = false         # filtro PS1 (pixelado, poucas cores, dither); desligado = imagem normal (padrão desde a rodada 10)
const VISUAL_VERSAO := 2                # quem salvou antes da rodada 10 (retro = true por padrão) passa para o normal uma vez

static func aplicar_preset(q: int) -> void:
	qualidade = clampi(q, 0, 2)
	match qualidade:
		0:
			escala_3d = 0.6; sombras = false; efeitos = false
		1:
			escala_3d = 0.8; sombras = true; efeitos = true
		2:
			escala_3d = 1.0; sombras = true; efeitos = true

# Primeira vez: escolhe a qualidade pela placa de vídeo (integrada = baixo)
static func _preset_inicial() -> int:
	var tipo: int = RenderingServer.get_video_adapter_type()
	if tipo == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or tipo == RenderingDevice.DEVICE_TYPE_CPU:
		return 0
	return 1

static func carregar() -> void:
	if carregado:
		return
	carregado = true
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) != OK:
		aplicar_preset(_preset_inicial())
		return
	qualidade = clampi(int(cfg.get_value("video", "qualidade", 1)), 0, 2)
	tela_cheia = bool(cfg.get_value("video", "tela_cheia", true))
	vsync = bool(cfg.get_value("video", "vsync", true))
	escala_3d = clampf(float(cfg.get_value("video", "escala_3d", 0.8)), 0.5, 1.0)
	sombras = bool(cfg.get_value("video", "sombras", true))
	efeitos = bool(cfg.get_value("video", "efeitos", false))
	brilho = clampf(float(cfg.get_value("video", "brilho", 1.0)), 0.7, 1.5)
	vol_geral = clampf(float(cfg.get_value("audio", "geral", 0.8)), 0.0, 1.0)
	vol_musica = clampf(float(cfg.get_value("audio", "musica", 0.7)), 0.0, 1.0)
	retro = bool(cfg.get_value("video", "retro", false))
	pos_processo = bool(cfg.get_value("video", "pos_processo", true))
	if int(cfg.get_value("video", "visual_versao", 1)) < VISUAL_VERSAO:
		retro = false

static func salvar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "qualidade", qualidade)
	cfg.set_value("video", "tela_cheia", tela_cheia)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "escala_3d", escala_3d)
	cfg.set_value("video", "sombras", sombras)
	cfg.set_value("video", "efeitos", efeitos)
	cfg.set_value("video", "brilho", brilho)
	cfg.set_value("video", "retro", retro)
	cfg.set_value("video", "pos_processo", pos_processo)
	cfg.set_value("video", "visual_versao", VISUAL_VERSAO)
	cfg.set_value("audio", "geral", vol_geral)
	cfg.set_value("audio", "musica", vol_musica)
	cfg.save(ARQUIVO)

static func garantir_barramentos() -> void:
	if AudioServer.get_bus_index(BUS_MUSICA) == -1:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS_MUSICA)
		AudioServer.set_bus_send(i, "Master")

static func aplicar(arvore: SceneTree) -> void:
	carregar()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if arvore:
		arvore.root.scaling_3d_scale = escala_3d
	# normal map das texturas: só no Médio/Alto
	load("res://scripts/texturas.gd").atualizar_qualidade()
	garantir_barramentos()
	# curva ao quadrado: o slider no meio já abaixa bem (-12 dB), no zero fica mudo
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol_geral * vol_geral, 0.0001)))
	var m: int = AudioServer.get_bus_index(BUS_MUSICA)
	if m != -1:
		AudioServer.set_bus_volume_db(m, linear_to_db(maxf(vol_musica * vol_musica, 0.0001)))
	aplicar_ao_vivo(arvore)

# Muda na hora o que já está no mundo: sombras, névoa/oclusão e brilho
static func aplicar_ao_vivo(arvore: SceneTree) -> void:
	if arvore == null:
		return
	for l in arvore.root.find_children("*", "Light3D", true, false):
		if l.has_meta("sombra_base"):
			(l as Light3D).shadow_enabled = bool(l.get_meta("sombra_base")) and sombras
	_render_por_qualidade(arvore)
	for w in arvore.root.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (w as WorldEnvironment).environment
		if env:
			env.adjustment_brightness = brilho
			env.ssao_enabled = efeitos
			if w.has_meta("ssao_so_alto"):
				env.ssao_enabled = efeitos and qualidade >= 2   # casa da Vigília: no Médio o SSAO custava metade do FPS
			env.volumetric_fog_enabled = false   # tirada (véu cinza); "efeitos" = só a oclusão
			# visual normal: bloom bem discreto nas luzes fortes (no retrô some no pixel)
			env.glow_bloom = 0.0 if retro else 0.03
			env.glow_hdr_threshold = 1.0 if retro else 0.85
			env.ssao_radius = 1.2
			env.ssao_intensity = 1.6 if not retro else 2.0
			env.ssao_light_affect = 0.15   # a oclusão aparece um pouco até sob a lanterna
	# filtro da tela (visual_polish.gd): retrô PS1 ou normal
	for r in arvore.get_nodes_in_group("tela_ps1"):
		var m := (r as CanvasItem).material as ShaderMaterial
		if m:
			m.set_shader_parameter("ps1", retro)
	# casa de velório (Vigília): sombras das luzes por qualidade
	arvore.call_group("qualidade_ao_vivo", "aplicar_qualidade")

# O que pesa vai por qualidade (Baixo corta tudo):
#   sombra suave (filtro), oclusão (SSAO, média no Alto), reescala FSR, anti-serrilhado FXAA.
# No retrô a tela é pixelada de qualquer jeito: sem FSR/FXAA/MSAA (economia de graça).
static func _render_por_qualidade(arvore: SceneTree) -> void:
	# (Alto com SOFT_MEDIUM + penumbra da lua + MSAA 2x custou 40% na estrada: ficou só o filtro baixo)
	var filtro: int = RenderingServer.SHADOW_QUALITY_HARD if qualidade == 0 else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	RenderingServer.directional_soft_shadow_filter_set_quality(filtro)
	RenderingServer.positional_soft_shadow_filter_set_quality(filtro)
	RenderingServer.environment_set_ssao_quality(
		RenderingServer.ENV_SSAO_QUALITY_LOW if qualidade < 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
		true, 0.5, 2, 50.0, 300.0)
	var vp := arvore.root
	var normal := not retro
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (normal and qualidade >= 1 and escala_3d < 0.99) else Viewport.SCALING_3D_MODE_BILINEAR
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (normal and qualidade >= 1) else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
