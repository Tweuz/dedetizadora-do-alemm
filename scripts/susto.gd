extends RefCounted

# ==============================================================================
# NOVO SUSTO DE CAPTURA: rosto do padre desenhado por código (sem tela preta,
# sem rosto quadrado). O rosto "pula" na tela, treme, pisca e fala o nome.
# ==============================================================================

static func _elipse(img: Image, cx: float, cy: float, rx: float, ry: float, cor: Color, ruido: float = 0.0, rng: RandomNumberGenerator = null) -> void:
	var x0: int = maxi(0, int(cx - rx) - 1)
	var x1: int = mini(img.get_width() - 1, int(cx + rx) + 1)
	var y0: int = maxi(0, int(cy - ry) - 1)
	var y1: int = mini(img.get_height() - 1, int(cy + ry) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx: float = (x - cx) / rx
			var dy: float = (y - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				var c := cor
				if rng and ruido > 0.0:
					var r: float = rng.randf_range(-ruido, ruido)
					c = Color(clampf(cor.r + r, 0, 1), clampf(cor.g + r, 0, 1), clampf(cor.b + r, 0, 1), cor.a)
				img.set_pixel(x, y, c)

static func _linha(img: Image, a: Vector2, b: Vector2, cor: Color) -> void:
	var passos: int = int(a.distance_to(b)) * 2 + 1
	for s in range(passos + 1):
		var p: Vector2 = a.lerp(b, float(s) / passos)
		var px: int = int(p.x)
		var py: int = int(p.y)
		if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
			img.set_pixel(px, py, cor)

# abertura: 0.0 (boca meio aberta) até 1.0 (boca escancarada)
static func fazer_rosto(abertura: float, semente: int = 1) -> ImageTexture:
	var w := 96
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var pele := Color(0.62, 0.66, 0.6)
	var sombra := Color(0.12, 0.14, 0.12)

	# batina preta e colarinho branco
	_elipse(img, 48, 132, 54, 30, Color(0.04, 0.04, 0.05), 0.02, r)
	_elipse(img, 48, 112, 11, 5, Color(0.9, 0.9, 0.85), 0.03, r)
	# pescoço
	_elipse(img, 48, 104, 14, 16, pele * 0.75, 0.04, r)
	# cabeça alongada (crânio)
	_elipse(img, 48, 52, 33, 46, pele, 0.05, r)
	# bochechas fundas
	_elipse(img, 24, 68, 9, 17, sombra + Color(0.15, 0.17, 0.15), 0.03, r)
	_elipse(img, 72, 68, 9, 17, sombra + Color(0.15, 0.17, 0.15), 0.03, r)
	# poucos fios de cabelo ralo dos lados
	for s in range(14):
		var lado: float = -1.0 if s % 2 == 0 else 1.0
		var y0: float = r.randf_range(26.0, 56.0)
		_linha(img, Vector2(48 + lado * 31, y0), Vector2(48 + lado * r.randf_range(33.0, 38.0), y0 + r.randf_range(8.0, 22.0)), Color(0.75, 0.75, 0.7, 0.9))

	var sorriso: bool = abertura < 0.5
	if sorriso:
		# Olhos arregalados: bolas brancas com pupila minúscula (mais perturbador que um buraco preto)
		for ex in [32, 64]:
			_elipse(img, ex, 46, 13, 15, Color(0.03, 0.0, 0.0), 0.0, r)
			_elipse(img, ex, 46, 10, 12, Color(0.93, 0.9, 0.78), 0.03, r)
			_elipse(img, ex + r.randi_range(-2, 2), 43 + r.randi_range(-1, 1), 1.9, 1.9, Color(0.02, 0.0, 0.0), 0.0, r)
			for k in range(6):
				var ang: float = r.randf_range(0.0, TAU)
				_linha(img, Vector2(ex, 46) + Vector2(cos(ang), sin(ang)) * 9.0, Vector2(ex, 46) + Vector2(cos(ang), sin(ang)) * 3.5, Color(0.7, 0.05, 0.05))
	else:
		# órbitas escuras, enormes, com pontinho vermelho
		_elipse(img, 32, 46, 12, 14, Color(0.02, 0.0, 0.0), 0.0, r)
		_elipse(img, 64, 46, 12, 14, Color(0.02, 0.0, 0.0), 0.0, r)
		_elipse(img, 32 + r.randi_range(-2, 2), 48, 2.2, 2.2, Color(1.0, 0.1, 0.05), 0.0, r)
		_elipse(img, 64 + r.randi_range(-2, 2), 48, 2.2, 2.2, Color(1.0, 0.1, 0.05), 0.0, r)
	# veias na testa
	for k in range(5):
		var vx: float = r.randf_range(30.0, 66.0)
		_linha(img, Vector2(vx, 16), Vector2(vx + r.randf_range(-8.0, 8.0), r.randf_range(26.0, 34.0)), Color(0.45, 0.08, 0.1))
	# lágrimas de sangue
	for ex in [32, 64]:
		for k in range(3):
			var xo: float = ex + r.randf_range(-6.0, 6.0)
			_linha(img, Vector2(xo, 58), Vector2(xo + r.randf_range(-2.0, 2.0), r.randf_range(82.0, 110.0)), Color(0.55, 0.02, 0.02))

	# nariz: duas fendas
	_elipse(img, 44, 66, 1.6, 3.5, Color(0.03, 0.0, 0.0), 0.0, r)
	_elipse(img, 52, 66, 1.6, 3.5, Color(0.03, 0.0, 0.0), 0.0, r)

	if sorriso:
		# Sorriso largo demais, de orelha a orelha, com dentes miúdos demais
		var cy: float = 84.0
		_elipse(img, 48, cy, 28.0, 10.0, Color(0.03, 0.0, 0.0), 0.0, r)
		# cantos subindo pelas bochechas
		_linha(img, Vector2(20, cy - 2), Vector2(13, cy - 16), Color(0.05, 0.02, 0.02))
		_linha(img, Vector2(76, cy - 2), Vector2(83, cy - 16), Color(0.05, 0.02, 0.02))
		_linha(img, Vector2(21, cy - 1), Vector2(14, cy - 15), Color(0.05, 0.02, 0.02))
		_linha(img, Vector2(75, cy - 1), Vector2(82, cy - 15), Color(0.05, 0.02, 0.02))
		for dx in range(-26, 27, 2):
			var curva: float = sqrt(maxf(0.0, 1.0 - pow(float(dx) / 28.0, 2.0)))
			var y_cima: int = int(cy - 10.0 * curva) + 1
			var y_baixo: int = int(cy + 10.0 * curva) - 1
			var alt: int = 4 + (dx % 3 + 3) % 3
			for yy in range(y_cima, y_cima + alt):
				img.set_pixel(48 + dx, yy, Color(0.88, 0.84, 0.68))
			for yy in range(y_baixo - alt, y_baixo + 1):
				img.set_pixel(48 + dx + 1, yy, Color(0.82, 0.78, 0.62))
	else:
		# boca escancarada
		var boca_h: float = lerpf(14.0, 30.0, abertura)
		var boca_w: float = lerpf(15.0, 20.0, abertura)
		var boca_y: float = 84.0 + boca_h * 0.2
		_elipse(img, 48, boca_y, boca_w, boca_h, Color(0.03, 0.0, 0.0), 0.0, r)
		for dx in range(-int(boca_w) + 4, int(boca_w) - 3, 4):
			var cx: int = 48 + dx
			var sobe: float = sqrt(maxf(0.0, 1.0 - pow(float(dx) / boca_w, 2.0)))
			var y_cima: int = int(boca_y - boca_h * sobe) + 1
			var y_baixo: int = int(boca_y + boca_h * sobe) - 1
			for yy in range(y_cima, y_cima + 6):
				for xx in range(cx, cx + 2):
					if xx >= 0 and xx < w and yy >= 0 and yy < h:
						img.set_pixel(xx, yy, Color(0.85, 0.82, 0.7))
			for yy in range(y_baixo - 5, y_baixo + 1):
				for xx in range(cx + 1, cx + 3):
					if xx >= 0 and xx < w and yy >= 0 and yy < h:
						img.set_pixel(xx, yy, Color(0.8, 0.77, 0.65))
	# rachaduras na pele
	for k in range(7):
		var a := Vector2(r.randf_range(22.0, 74.0), r.randf_range(10.0, 40.0))
		_linha(img, a, a + Vector2(r.randf_range(-10.0, 10.0), r.randf_range(8.0, 22.0)), Color(0.08, 0.1, 0.08))
	return ImageTexture.create_from_image(img)

static func fazer_vinheta() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.45, 1.0])
	g.colors = PackedColorArray([Color(0.3, 0, 0, 0), Color(0.02, 0, 0, 0.95)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t

# Fala a frase com voz grave e lenta, se o computador tiver voz em português
# A voz do sistema (TTS) soava artificial demais: fica desligada. A fala vira legenda + sussurro/arquivo de voz.
const USAR_VOZ_SISTEMA: bool = false

static func falar(texto: String) -> void:
	if not USAR_VOZ_SISTEMA:
		return
	var vozes: PackedStringArray = DisplayServer.tts_get_voices_for_language("pt")
	if vozes.is_empty():
		vozes = DisplayServer.tts_get_voices_for_language("pt-BR")
	if vozes.is_empty():
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(texto, vozes[0], 100, 0.35, 0.7)

# ------------------------------------------------------------------------------
# SOM DO SUSTO (gerado por código): só a pancada grave do pulo (o grito vem do ui/susto_hud.gd).
# Vem com volume alto e normalizado, independente do resto do banco de sons.
# ------------------------------------------------------------------------------
static var _som_cache: Dictionary = {}

# O som custa ~100 mil amostras em GDScript (dava um engasgo na hora do susto): gera uma vez por duração
static func fazer_som(duracao: float = 2.6) -> AudioStreamWAV:
	var chave: int = int(round(duracao * 10.0))
	if not _som_cache.has(chave):
		_som_cache[chave] = _gerar_som(duracao)
	return _som_cache[chave]

static func _gerar_som(duracao: float) -> AudioStreamWAV:
	var taxa: int = 44100
	var n: int = int(taxa * duracao)
	var dados := PackedByteArray()
	dados.resize(n * 2)
	var amostras := PackedFloat32Array()
	amostras.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var pico: float = 0.0
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / taxa
		var prog: float = t / duracao
		# 1) pancada: seno grave caindo + estouro de ruído nos primeiros 0.25 s
		var boom: float = sin(TAU * (55.0 * exp(-t * 3.0) + 28.0) * t) * exp(-t * 4.0) * 1.2
		var estouro: float = (r.randf() * 2.0 - 1.0) * exp(-t * 18.0) * 1.0
		# 2) guincho: dois tons em trítono (dissonante), subindo, com vibrato rápido
		var env: float = clampf(t / 0.04, 0.0, 1.0) * clampf((1.0 - prog) / 0.45, 0.0, 1.0)
		var f1: float = 620.0 + 1100.0 * pow(prog, 0.6) + 70.0 * sin(t * 38.0)
		var f2: float = f1 * 1.414
		var guincho: float = (signf(sin(TAU * f1 * t)) * 0.35 + sin(TAU * f2 * t) * 0.35) * env
		# 3) rosnado: 70 Hz modulado, áspero
		var rosnado: float = sin(TAU * 70.0 * t) * (0.6 + 0.4 * sin(t * 75.0)) * clampf(1.0 - prog, 0.0, 1.0) * 0.8
		# 4) chiado
		var ruido: float = (r.randf() * 2.0 - 1.0) * 0.18 * env
		lp = lp + 0.25 * (ruido - lp)
		# (rodada 3: o grito e o rosnado agora vêm de audio/voz_padre, tocados pelo ui/susto_hud.gd;
		#  aqui fica só a pancada grave do pulo)
		var v: float = boom + estouro + lp * 0.2 + 0.0 * (guincho + rosnado + ruido)
		v = tanh(v * 1.6)
		amostras[i] = v
		pico = maxf(pico, absf(v))
	var ganho: float = 0.95 / maxf(pico, 0.001)
	for i in range(n):
		dados.encode_s16(i * 2, int(clampf(amostras[i] * ganho, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = taxa
	wav.data = dados
	return wav
