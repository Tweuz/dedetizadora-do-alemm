extends Node3D
# Fica no nó "Eyes" do ghost.tscn (o ghost.gd põe este nó na cabeça e só mexe na posição).
#  - Padre (sentado, em pé, andando): olhos de gente, sem brilho (olhos.gd: humano).
#  - Forma de bicho: troca os pontinhos acesos das órbitas por brasa apagada no fundo de
#    órbitas pretas (olhos.gd: brasa).
#  - Transição: ao acordar, o branco do olho vai ficando vermelho e a pupila dilata; quando
#    vira bicho, a brasa acende devagar (sai do preto). Sem "pop" nos olhos.

const Olhos := preload("res://scripts/olhos.gd")
const RAIO_HUMANO := 0.03
const OLHO_X := 0.062      # metade da distância entre os olhos (o ghost.tscn põe 0,11: largo demais)
const OLHO_Y := 0.02
const ROSTO_Z := 0.05      # da posição do nó até a superfície do rosto
const RAIO_BRASA := 0.016
# Brilho da brasa do bicho. Para trocar, mude só este valor:
#   0.0  = sem brilho nenhum (APLICADO, rodada 3: vermelho fosco, só aparece com luz)
#   0.35 = brilho bem fraco (dá para ver dois pontinhos no escuro, sem halo)
const BRILHO_BICHO := 0.0
static var brilho_bicho: float = BRILHO_BICHO   # (os prints de comparação trocam antes de criar)
const TEMPO_ACENDER := 1.4   # segundos para a brasa sair do preto depois de virar bicho

var _g: Node = null
var _humanos: Array = []         # dicionários de Olhos.humano
var _brasas: Array[StandardMaterial3D] = []
var _bicho: Node3D = null
var _acesa := 0.0                # 0..1 (brasa)
var _susto := 0.0                # 0..1 (olho humano avermelhando)

const ESCLERA := Color(0.66, 0.62, 0.54)
const ESCLERA_SUSTO := Color(0.55, 0.1, 0.07)
const IRIS := Color(0.13, 0.085, 0.05)
const IRIS_SUSTO := Color(0.3, 0.02, 0.01)
const BRASA := Color(0.3, 0.035, 0.02)

func _ready() -> void:
	set_process(false)
	_montar.call_deferred()

func _montar() -> void:
	_g = get_parent()
	while _g != null and not _g.is_in_group("ghost"):
		_g = _g.get_parent()
	var pele: Material = null
	if _g:
		var cabecas = _g.get("_head_meshes")
		if cabecas is Array and cabecas.size() > 0:
			pele = (cabecas[0] as GeometryInstance3D).material_override
	for c in get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			mi.mesh = null
			mi.position.x = OLHO_X * signf(mi.position.x)
			mi.position.y = OLHO_Y
			for p in mi.get_children():
				if p.has_meta("olho_parte"):
					p.queue_free()
			_humanos.append(Olhos.humano(mi, RAIO_HUMANO, ROSTO_Z, pele))
	if _g == null:
		return
	_bicho = _g.find_child("FormaBicho", true, false)
	if _bicho:
		for mi in _bicho.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if m and m.emission_enabled and (mi as MeshInstance3D).mesh is SphereMesh and (mi as MeshInstance3D).mesh.radius < 0.03:
				# tamanho da brasa segue o olho que o monstro desenhou (padre_monstro.gd)
				var r: float = minf(RAIO_BRASA, ((mi as MeshInstance3D).mesh as SphereMesh).radius * 0.7)
				(mi as MeshInstance3D).mesh = null
				_brasas.append(Olhos.brasa(mi, r, maxf(brilho_bicho, 0.0)))
	_aplicar()
	set_process(true)

func _process(dt: float) -> void:
	if not is_instance_valid(_g):
		set_process(false)
		return
	var bicho_visivel := _bicho != null and _bicho.visible
	# olho humano: avermelha durante a cena de acordar (fase ACTIVE e timer de acordar rodando)
	var alvo_susto := 0.0
	if int(_g.get("current_phase")) == 2:
		var dur: float = maxf(0.1, float(_g.get("wake_duration")))
		var t: float = float(_g.get("_wake_timer_visual"))
		alvo_susto = clampf(1.0 - t / dur, 0.0, 1.0) if t > 0.0 else 1.0
	_susto = move_toward(_susto, alvo_susto, dt * 1.5)
	_acesa = move_toward(_acesa, 1.0 if bicho_visivel else 0.0, dt / TEMPO_ACENDER)
	# com o bicho na tela, os olhos humanos (que seguem a cabeça dele) ficam escondidos
	for c in get_children():
		if c is Node3D:
			(c as Node3D).visible = not bicho_visivel and _g.get("_humano") == null   # modelo humano: rosto liso, brasas no capuz
	_aplicar()

func _aplicar() -> void:
	for h in _humanos:
		(h["esclera"] as StandardMaterial3D).albedo_color = ESCLERA.lerp(ESCLERA_SUSTO, _susto * 0.8)
		(h["iris"] as StandardMaterial3D).albedo_color = IRIS.lerp(IRIS_SUSTO, _susto)
		var dil := 1.0 + _susto * 0.9
		(h["pupila_no"] as Node3D).scale = Vector3(dil, dil, 0.3)
	var a := _acesa * _acesa
	for m in _brasas:
		m.albedo_color = Color(BRASA.r * a, BRASA.g * a, BRASA.b * a)
		m.emission_energy_multiplier = brilho_bicho * a
