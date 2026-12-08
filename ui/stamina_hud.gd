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

func _process(dt: float) -> void:
	if jogador == null or not is_instance_valid(jogador) or not jogador.is_multiplayer_authority() or jogador.get("is_dead") == true:
		visible = false
		return
	visible = true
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
