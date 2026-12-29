extends RefCounted
# Robô de teste da Vigília: joga pelos comandos de verdade (W/Shift), olha para o objeto e só usa
# o que o raio de interação acertar. Assim o teste falha se algo estiver fora do alcance do jogador.

var arvore: SceneTree
var p: CharacterBody3D
var abrir_portas := true
var motivo := ""
var rota: PackedVector3Array = []   # cliente não tem navegação: o anfitrião manda o caminho pronto

func _init(t: SceneTree, jogador: CharacterBody3D) -> void:
	arvore = t
	p = jogador

func quadros(n: int) -> void:
	for i in n:
		await arvore.physics_frame

func soltar() -> void:
	Input.action_release("move_forward")
	Input.action_release("sprint")

func virar_para(alvo: Vector3) -> void:
	var cam: Vector3 = p.get_node("Head").global_position
	var d := alvo - cam
	p.rotation.y = atan2(-d.x, -d.z)
	p.get_node("Head").rotation.x = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1.45, 1.45)

# Porta fechada bem na frente? Olha para ela e aperta E.
func _portas() -> void:
	for porta in arvore.get_nodes_in_group("porta_casa"):
		if porta.aberta or porta.trancada:
			continue
		var c: Vector3 = porta.global_position + porta.global_transform.basis.x * (porta.largura * 0.5)
		if absf(c.y - p.global_position.y) < 1.5 and Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length() < 1.5:
			var yaw: float = p.rotation.y
			soltar()
			virar_para(c + Vector3(0, 1.2, 0))
			await quadros(3)
			p._try_interact()
			await quadros(4)
			p.rotation.y = yaw

# Anda até o ponto seguindo a navegação. false = não chegou (motivo diz por quê).
func ir(alvo: Vector3, perto: float = 0.7, limite: float = 45.0, correr: bool = false) -> bool:
	var mapa: RID = p.get_world_3d().navigation_map
	var t := 0.0
	var parado := 0.0
	var ant: Vector3 = p.global_position
	var caminho: PackedVector3Array = NavigationServer3D.map_get_path(mapa, p.global_position, alvo, true)
	var i := 1
	if not rota.is_empty():
		caminho = rota
	motivo = ""
	while t < limite:
		if not is_instance_valid(p) or p.is_dead:
			motivo = "morreu"
			soltar()
			return false
		var falta := Vector2(alvo.x - p.global_position.x, alvo.z - p.global_position.z).length()
		if falta < perto and absf(alvo.y - p.global_position.y) < 1.6:
			soltar()
			return true
		if abrir_portas:
			await _portas()
		while i < caminho.size() - 1 and Vector2(caminho[i].x - p.global_position.x, caminho[i].z - p.global_position.z).length() < 0.25:
			i += 1
		var prox: Vector3 = caminho[i] if i < caminho.size() else alvo
		var d := prox - p.global_position
		p.rotation.y = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		if correr:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")
		await arvore.physics_frame
		var dt: float = 1.0 / Engine.physics_ticks_per_second
		t += dt
		parado += dt
		if parado >= 1.5:
			if p.global_position.distance_to(ant) < 0.25:
				if rota.is_empty():
					caminho = NavigationServer3D.map_get_path(mapa, p.global_position, alvo, true)
					i = 1
				motivo = "preso em %v" % p.global_position
			ant = p.global_position
			parado = 0.0
	soltar()
	if motivo == "":
		motivo = "tempo esgotado em %v" % p.global_position
	return false

# Olha para o objeto e aperta E só se o raio acertar ele.
func usar(no: Node3D, altura: float = 0.4) -> bool:
	if not is_instance_valid(no):
		motivo = "objeto sumiu"
		return false
	virar_para(no.global_position + Vector3(0, altura, 0))
	await quadros(4)
	if p._current_target_item != no:
		motivo = "o raio acertou %s" % str(p._current_target_item)
		return false
	p._try_interact()
	await quadros(3)
	return true
