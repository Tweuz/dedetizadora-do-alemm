extends SceneTree
# Vultos atrás das últimas árvores da estrada (scripts/olhos_espiando.gd).
# 1) Sem o mapa: duas árvores falsas, uma câmera e o nó. Confere altura, corpo, que a
#    cabeça segue a câmera e que o vulto NÃO some (nem de perto, nem olhando de frente).
# 2) Com a cena de abertura: só 2 vultos (um de cada lado, nas árvores mais perto do
#    portão) e nenhum olho fora de um vulto.
const Esp := preload("res://scripts/olhos_espiando.gd")
var ok := 0
var falhas := 0
var esp: Node3D
var cam: Camera3D
var mundo: Node3D
var passo := 0
var fase := 0
var t0 := 0

func _checar(c: bool, msg: String) -> void:
	if c: ok += 1
	else: falhas += 1
	print(("OK   " if c else "FALHA ") + msg)

func _initialize() -> void:
	mundo = Node3D.new()
	root.add_child(mundo)
	var lista: Array = []
	for x in [-6.2, 6.2]:
		var a := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.15
		c.bottom_radius = 0.3
		c.height = 6.0
		a.mesh = c
		a.position = Vector3(x, 0.0, 40.0)
		mundo.add_child(a)
		lista.append(a)
	cam = Camera3D.new()
	mundo.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.7, 85), Vector3(0, 1.7, 0))
	cam.current = true
	esp = Node3D.new()
	esp.set_script(Esp)
	esp.set("arvores", lista)
	mundo.add_child(esp)

func _giro(d: Dictionary) -> float:
	return (d["cab"] as Node3D).rotation.y

func _visiveis() -> bool:
	for d in esp.get("_vultos"):
		if not (d["no"] as Node3D).is_visible_in_tree(): return false
		if not (d["olhos"] as Node3D).is_visible_in_tree(): return false
	return true

func _process(_d: float) -> bool:
	passo += 1
	var vs: Array = esp.get("_vultos") if esp else []
	if fase == 0 and passo == 5:
		_checar(vs.size() == 2, "%d vultos (2)" % vs.size())
		var altura := true
		var corpo := true
		var virado := true
		for d in vs:
			var p: Node3D = d["no"]
			if absf(p.global_position.y - 1.62) > 0.2: altura = false
			var v: Node3D = d["vulto"]
			for n in ["Cabeca", "Ombro", "Pescoco", "Corpo", "Mao"]:
				if v.get_node_or_null(n) == null: corpo = false
			var para_pista := Vector3(-p.global_position.x, 0, 0).normalized()
			if (-p.global_transform.basis.z).dot(para_pista) < 0.9: virado = false
			# sai pelo lado da van (+Z)
			if (p.global_transform.basis.x * d["lado"]).z < 0.5: virado = false
		_checar(altura, "altura de pessoa (~1,6 m)")
		_checar(corpo, "tem corpo (cabeça, pescoço, ombro, corpo e dedos)")
		_checar(virado, "virados para a estrada, saindo pelo lado da van")
		_checar(esp.find_children("*", "Light3D", true, false).is_empty(), "sem luz de verdade")
		t0 = Time.get_ticks_msec()
		fase = 1
	elif fase == 1 and Time.get_ticks_msec() - t0 > 1500:
		# câmera no meio da estrada, longe: guarda o giro; depois anda até depois das árvores
		vs[0]["_g0"] = _giro(vs[0])
		cam.look_at_from_position(Vector3(0, 1.7, 36), vs[0]["no"].global_position)
		t0 = Time.get_ticks_msec()
		fase = 2
	elif fase == 2 and Time.get_ticks_msec() - t0 > 2500:
		var mudou := absf(angle_difference(_giro(vs[0]), vs[0]["_g0"])) > 0.3
		_checar(mudou, "cabeça virou seguindo a câmera (%.2f -> %.2f rad)" % [vs[0]["_g0"], _giro(vs[0])])
		_checar(_visiveis(), "olhando de frente: continua lá (não some)")
		# bem perto (3 m)
		cam.look_at_from_position(vs[1]["no"].global_position + Vector3(-signf(vs[1]["no"].global_position.x) * 3.0, 0, 1.0), vs[1]["no"].global_position)
		t0 = Time.get_ticks_msec()
		fase = 3
	elif fase == 3 and Time.get_ticks_msec() - t0 > 3000:
		_checar(_visiveis(), "de perto (3 m): continua lá (não some)")
		# olhos apontam para a câmera (frente da cabeça = -Z)
		var cab: Node3D = vs[1]["cab"]
		var para: Vector3 = (cam.global_position - cab.global_position).normalized()
		var frente := -cab.global_transform.basis.z
		_checar(frente.dot(para) > 0.8, "olhando para o jogador (cos %.2f)" % frente.dot(para))
		mundo.queue_free()
		esp = null
		fase = 4
		t0 = Time.get_ticks_msec()
	elif fase == 4 and Time.get_ticks_msec() - t0 > 300:
		var ab: Node = load("res://scenes/abertura.tscn").instantiate()
		root.add_child(ab)
		mundo = ab
		t0 = Time.get_ticks_msec()
		fase = 5
	elif fase == 5 and Time.get_ticks_msec() - t0 > 1500:
		var e: Node = mundo.find_child("OlhosEspiando", true, false)
		var n := 0
		var lados := {}
		var perto_portao := true
		if e:
			for d in e.get("_vultos"):
				n += 1
				var p: Vector3 = (d["no"] as Node3D).global_position
				lados[signf(p.x)] = true
				if p.z > 46.0: perto_portao = false
		_checar(n == 2 and lados.size() == 2, "abertura: 2 vultos, um de cada lado (%d)" % n)
		_checar(perto_portao, "nas últimas árvores (perto do portão, longe da van)")
		var soltos := _soltos()
		_checar(soltos == 0, "nenhum olho fora de um vulto (%d soltos)" % soltos)
		t0 = Time.get_ticks_msec()
		fase = 6
	elif fase == 6 and Time.get_ticks_msec() - t0 > 8000:   # tempo do antigo loop de olhos (2-6 s)
		var soltos := _soltos()
		_checar(soltos == 0, "8 s depois: ainda nenhum olho solto (%d)" % soltos)
		print("RESULTADO olhos_espiando: ok=%d falhas=%d" % [ok, falhas])
		quit(1 if falhas > 0 else 0)
		fase = 7
	return false

func _soltos() -> int:
	var n := 0
	for mi in mundo.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("olho_parte"):
			var dentro := false
			var p: Node = mi
			while p:
				if p.name == "Vulto": dentro = true
				p = p.get_parent()
			if not dentro: n += 1
	return n
