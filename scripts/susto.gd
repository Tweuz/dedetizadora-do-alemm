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

	# órbitas escuras, enormes
	_elipse(img, 32, 46, 12, 14, Color(0.02, 0.0, 0.0), 0.0, r)
	_elipse(img, 64, 46, 12, 14, Color(0.02, 0.0, 0.0), 0.0, r)
	# pontinho vermelho brilhando no fundo
	_elipse(img, 32 + r.randi_range(-2, 2), 48, 2.2, 2.2, Color(1.0, 0.1, 0.05), 0.0, r)
	_elipse(img, 64 + r.randi_range(-2, 2), 48, 2.2, 2.2, Color(1.0, 0.1, 0.05), 0.0, r)
	# lágrimas de sangue
	for ex in [32, 64]:
		for k in range(3):
			var xo: float = ex + r.randf_range(-6.0, 6.0)
			_linha(img, Vector2(xo, 58), Vector2(xo + r.randf_range(-2.0, 2.0), r.randf_range(82.0, 110.0)), Color(0.55, 0.02, 0.02))

	# nariz: duas fendas
	_elipse(img, 44, 66, 1.6, 3.5, Color(0.03, 0.0, 0.0), 0.0, r)
	_elipse(img, 52, 66, 1.6, 3.5, Color(0.03, 0.0, 0.0), 0.0, r)

	# boca escancarada
	var boca_h: float = lerpf(14.0, 30.0, abertura)
	var boca_w: float = lerpf(15.0, 20.0, abertura)
	var boca_y: float = 84.0 + boca_h * 0.2
	_elipse(img, 48, boca_y, boca_w, boca_h, Color(0.03, 0.0, 0.0), 0.0, r)
	# dentes de cima e de baixo
	var topo: int = int(boca_y - boca_h)
	var base: int = int(boca_y + boca_h)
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
static func falar(texto: String) -> void:
	var vozes: PackedStringArray = DisplayServer.tts_get_voices_for_language("pt")
	if vozes.is_empty():
		vozes = DisplayServer.tts_get_voices_for_language("pt-BR")
	if vozes.is_empty():
		return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(texto, vozes[0], 100, 0.35, 0.7)
