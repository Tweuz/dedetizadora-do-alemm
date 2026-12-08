extends Control
# Pilha da lanterna na tela (Claude Code, rodada 9): ícone pequeno de pilha no canto de baixo,
# à direita, com 5 gomos. Aparece com a lanterna ligada ou com a pilha abaixo de 30%;
# some devagar quando não precisa. Abaixo de 20% fica vermelha e pisca. Só para o jogador local.

const MOSTRAR_ABAIXO := 30.0
const LARG := 46.0
const ALT := 20.0
const GOMOS := 5

var _p: Node = null
var _alfa: float = 0.0
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p = owner
	# canto de baixo, à direita (âncoras em 1,1; offsets negativos)
	anchor_left = 1.0; anchor_top = 1.0; anchor_right = 1.0; anchor_bottom = 1.0
	offset_left = -LARG - 40.0
	offset_top = -ALT - 34.0
	offset_right = -28.0
	offset_bottom = -30.0
	modulate.a = 0.0

func _process(dt: float) -> void:
	if _p == null or not is_instance_valid(_p):
		return
	if not _p.is_multiplayer_authority() or _p.get("is_dead") == true:
		visible = false
		return
	visible = true
	_t += dt
	var bat: float = float(_p.get("bateria"))
	var fl = _p.get("flashlight")
	var ligada: bool = fl is Node3D and (fl as Node3D).visible
	var alvo: float = 0.85 if (ligada or bat < MOSTRAR_ABAIXO) else 0.0
	_alfa = move_toward(_alfa, alvo, dt * (3.0 if alvo > _alfa else 0.8))
	modulate.a = _alfa
	if _alfa > 0.0:
		queue_redraw()

func _draw() -> void:
	if _p == null or not is_instance_valid(_p):
		return
	var bat: float = clampf(float(_p.get("bateria")), 0.0, 100.0)
	var fraca: bool = bat < 20.0
	var cor := Color(0.9, 0.86, 0.7)
	if fraca:
		cor = Color(0.95, 0.2, 0.15)
		if bat > 0.0 and fmod(_t, 0.9) < 0.3:
			cor = cor.darkened(0.6)
	var caixa := Rect2(Vector2.ZERO, Vector2(LARG, ALT))
	# corpo, polo positivo e sombra para ler em cima do claro
	draw_rect(caixa.grow(2.0), Color(0, 0, 0, 0.45), true)
	draw_rect(caixa, cor, false, 2.0)
	draw_rect(Rect2(Vector2(LARG + 1.0, ALT * 0.3), Vector2(4.0, ALT * 0.4)), cor, true)
	# gomos: cheios pela carga; o último parcial
	var gl: float = (LARG - 6.0 - (GOMOS - 1) * 2.0) / GOMOS
	var cheios: float = bat / 100.0 * GOMOS
	for i in range(GOMOS):
		var f: float = clampf(cheios - i, 0.0, 1.0)
		if f <= 0.0:
			continue
		var x: float = 3.0 + i * (gl + 2.0)
		draw_rect(Rect2(Vector2(x, 3.0), Vector2(gl * f, ALT - 6.0)), cor, true)
