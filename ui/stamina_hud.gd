extends Control
# Barra fina de stamina no centro de baixo: só aparece quando não está cheia (ou cansado).
# Fica vermelha quando o jogador está cansado (zerou). Só para o jogador local.
var jogador: Node = null
const LARG := 160.0
const ALT := 6.0
var _alfa: float = 0.0

func _ready() -> void:
	jogador = owner
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5; anchor_right = 0.5; anchor_top = 1.0; anchor_bottom = 1.0
	offset_left = -LARG / 2.0
	offset_right = LARG / 2.0
	offset_top = -44.0
	offset_bottom = -44.0 + ALT
	modulate.a = 0.0
	_leve = _novo_folego(FOLEGO_LEVE)
	_ofegante = _novo_folego(OFEGANTE)

# Sensação (só do jogador local): respiração ofegante quando cansado e FOV um pouco maior correndo.
const FOV_CORRENDO := 5.0     # graus a mais (leve)
const OFEGANTE := preload("res://audio/efeitos/ofegante.ogg")
const FOLEGO_LEVE := preload("res://audio/efeitos/folego_leve.ogg")
const FOLEGO_INICIO := 60.0   # % de stamina em que a respiração começa a aparecer
const VOL_LEVE := 0.14        # volume (linear) com a stamina quase no fim
const VOL_OFEGANTE := 0.25    # volume (linear) com a stamina zerada
var _leve: AudioStreamPlayer
var _ofegante: AudioStreamPlayer
var _fov_base: float = -1.0
var _fov_extra: float = 0.0
var _leve_k: float = 0.0
var _ofeg_k: float = 0.0

func _sensacao(dt: float) -> void:
	var cam: Camera3D = jogador.get("camera") as Camera3D
	if cam:
		if _fov_base < 0.0:
			_fov_base = cam.fov
		var vel: Vector3 = jogador.get("velocity")
		var correndo: bool = Input.is_action_pressed("sprint") and Vector2(vel.x, vel.z).length() > 4.5 			and jogador.get("cutscene_lock") != true
		_fov_extra = move_toward(_fov_extra, FOV_CORRENDO if correndo else 0.0, dt * (12.0 if correndo else 8.0))
		cam.fov = _fov_base + _fov_extra
	# respiração: começa bem baixinha quando a stamina passa de FOLEGO_INICIO para baixo e cresce devagar;
	# zerou: troca para a mais rápida, só um pouco mais alta; recuperando, vai sumindo
	var st: float = float(jogador.get("stamina"))
	var cansado: bool = jogador.get("cansado") == true
	var leve: float = 0.0 if cansado else clampf((FOLEGO_INICIO - st) / FOLEGO_INICIO, 0.0, 1.0)
	_leve_k = move_toward(_leve_k, leve, dt * 0.6)
	_ofeg_k = move_toward(_ofeg_k, 1.0 if cansado else 0.0, dt * (0.9 if cansado else 0.45))
	_tocar_folego(_leve, _leve_k * VOL_LEVE)
	_tocar_folego(_ofegante, _ofeg_k * VOL_OFEGANTE)

func _novo_folego(som: AudioStream) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	var s := som.duplicate() as AudioStreamOggVorbis
	s.loop = true
	a.stream = s
	add_child(a)
	return a

func _tocar_folego(a: AudioStreamPlayer, vol: float) -> void:
	if vol > 0.004:
		a.volume_db = linear_to_db(vol)
		if not a.playing:
			a.play()
	elif a.playing:
		a.stop()

func _process(dt: float) -> void:
	if jogador == null or not is_instance_valid(jogador) or not jogador.is_multiplayer_authority() or jogador.get("is_dead") == true:
		visible = false
		_tocar_folego(_leve, 0.0)
		_tocar_folego(_ofegante, 0.0)
		return
	visible = true
	_sensacao(dt)
	var st: float = float(jogador.get("stamina"))
	var alvo: float = 0.8 if (st < 99.0 or jogador.get("cansado") == true) else 0.0
	_alfa = move_toward(_alfa, alvo, dt * (4.0 if alvo > _alfa else 1.0))
	modulate.a = _alfa
	if _alfa > 0.0:
		queue_redraw()

func _draw() -> void:
	if jogador == null or not is_instance_valid(jogador):
		return
	var st: float = clampf(float(jogador.get("stamina")), 0.0, 100.0)
	var cansado: bool = jogador.get("cansado") == true
	var cor := Color(0.85, 0.15, 0.1) if cansado else Color(0.9, 0.86, 0.7)
	draw_rect(Rect2(Vector2(-1, -1), Vector2(LARG + 2.0, ALT + 2.0)), Color(0, 0, 0, 0.5), true)
	draw_rect(Rect2(Vector2.ZERO, Vector2(LARG * st / 100.0, ALT)), cor, true)
