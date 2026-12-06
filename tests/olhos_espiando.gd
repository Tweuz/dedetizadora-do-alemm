extends SceneTree
# Olhos espiando atrás das árvores (scripts/olhos_espiando.gd), sem o mapa:
# árvores falsas, uma câmera e o nó. Confere posição, que somem de perto e de frente,
# e que trocam de árvore só fora da vista.
const Esp := preload("res://scripts/olhos_espiando.gd")
var ok := 0
var falhas := 0
var esp: Node3D
var cam: Camera3D
var passo := 0
var t0 := 0

func _checar(c: bool, msg: String) -> void:
	if c: ok += 1
	else: falhas += 1
	print(("OK   " if c else "FALHA ") + msg)

func _initialize() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	var arv := Node3D.new()
	arv.name = "ArvoresSecas"
	mundo.add_child(arv)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(30):
		var a := Node3D.new()
		var lado := -1.0 if i % 2 == 0 else 1.0
		# metade perto da pista (não pode ter olho), metade longe
		var x := lado * (rng.randf_range(10.0, 20.0) if i < 10 else rng.randf_range(30.0, 44.0))
		a.position = Vector3(x, 0, rng.randf_range(-90.0, 30.0))
		arv.add_child(a)
	cam = Camera3D.new()
	mundo.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.7, 40), Vector3(0, 1.7, 0))   # olhando pela pista: ninguém de frente
	cam.current = true
	esp = Node3D.new()
	esp.set_script(Esp)
	esp.set("arvores", arv)
	mundo.add_child(esp)

func p0_vulto(par: Node3D) -> Node3D:
	return par.get_node("Vulto")

func _process(_d: float) -> bool:
	passo += 1
	if passo == 5:
		var pares: Array = esp.get("_pares")
		_checar(pares.size() >= 6 and pares.size() <= 10, "%d pares (6 a 10)" % pares.size())
		var longe := true
		var altura := true
		var virado := true
		for d in pares:
			var p: Node3D = d["no"]
			if Esp._dist_pista(p.global_position) <= 24.5 or not Esp._e_fundo(p.global_position): longe = false
			if absf(p.global_position.y - 1.6) > 0.2: altura = false
			var para_pista := Vector3(-p.global_position.x, 0, 0).normalized()
			if (-p.global_transform.basis.z).dot(para_pista) < 0.5: virado = false
		_checar(longe, "todos em árvores do fundo/bordas, a mais de 25 m da pista")
		_checar(altura, "altura de pessoa (~1,6 m)")
		_checar(virado, "virados para a pista")
		_checar(esp.find_children("*", "Light3D", true, false).is_empty(), "sem luz de verdade")
		_checar(p0_vulto(pares[0]["no"]).get_node_or_null("Ombro") != null, "tem corpo (cabeça e ombro)")
		# chega a 10 m do par 0
		var p0: Node3D = pares[0]["no"]
		var pos := p0.global_position + Vector3(-signf(p0.global_position.x) * 10.0, 0.1, 0)
		cam.global_position = pos
		cam.look_at(pos + Vector3(0, 0, -1))
		t0 = Time.get_ticks_msec()
	if passo > 5 and t0 > 0 and Time.get_ticks_msec() - t0 > 3500 and passo < 100000:
		var pares: Array = esp.get("_pares")
		_checar(pares[0]["estado"] == "apagado" and not (pares[0]["no"] as Node3D).visible, "perto (< 12 m): piscou e apagou (estado=%s)" % pares[0]["estado"])
		# olha de frente para o par 1, de longe
		var p1: Node3D = pares[1]["no"]
		cam.global_position = Vector3(0, 1.7, p1.global_position.z)
		cam.look_at(p1.global_position)
		t0 = -Time.get_ticks_msec()
		passo = 100000
	if passo > 100000 and Time.get_ticks_msec() + t0 > 3500 and passo < 200000:
		var pares: Array = esp.get("_pares")
		_checar(pares[1]["estado"] != "visivel", "olhando de frente: sumiu (estado=%s)" % pares[1]["estado"])
		# troca de árvore: nunca para uma que a câmera está vendo
		var frente := -cam.global_transform.basis.z
		var boas := true
		for i in range(12):
			var d: Dictionary = pares[2]
			esp._mudar(d, cam.global_position, frente)
			var p: Node3D = d["no"]
			var para := p.global_position - cam.global_position
			if rad_to_deg(frente.angle_to(para.normalized())) < Esp.ANG_VISTA: boas = false
		_checar(boas, "troca de árvore só fora da vista")
		print("olhos_espiando: ok=%d falhas=%d" % [ok, falhas])
		quit(1 if falhas > 0 else 0)
	if passo > 5000 and passo < 100000 and t0 == 0:
		quit(1)
	return false
