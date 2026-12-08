extends SceneTree
# Olhos espiando atrás das árvores (scripts/olhos_espiando.gd), rodada 10.
# 1) Sem o mapa: árvores falsas longe e perto da estrada, uma câmera e o nó. Confere: só olhos e
#    dedos (sem cabeça/corpo), olhos pequenos, nunca numa árvore perto da estrada, aparecem fora da
#    vista, somem quando a câmera olha direto e voltam em OUTRA árvore fora da vista.
# 2) Com a cena de abertura: nenhum olho fora de um "Vulto".
const Esp := preload("res://scripts/olhos_espiando.gd")
var ok := 0
var falhas := 0
var esp: Node3D
var cam: Camera3D
var mundo: Node3D
var fase := 0
var t0 := 0
var spot_antes := -1
var idx := 0

func _checar(c: bool, msg: String) -> void:
	if c: ok += 1
	else: falhas += 1
	print(("OK   " if c else "FALHA ") + msg)

func _initialize() -> void:
	mundo = Node3D.new()
	root.add_child(mundo)
	var pts: Array = []
	# fileiras longe da estrada (x = ±12 e ±16) de z 40 a 90, e as mortas perto (x = ±6) de reserva
	for x in [-16.0, -12.0, 12.0, 16.0]:
		for z in range(40, 92, 6):
			pts.append([Vector3(x, 0, z), 0.24])
	var perto: Array = []
	for z in [40.0, 50.0]:
		var a := MeshInstance3D.new()
		a.position = Vector3(6.2, 0, z)
		mundo.add_child(a)
		perto.append(a)
	cam = Camera3D.new()
	mundo.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.7, 70), Vector3(0, 1.7, 0))   # olhando para o portão
	cam.current = true
	esp = Node3D.new()
	esp.set_script(Esp)
	esp.set("pontos", pts)
	esp.set("arvores", perto)
	mundo.add_child(esp)

func _esp() -> Array:
	return esp.get("_esp")

func _ang(p: Vector3) -> float:
	return rad_to_deg((-cam.global_transform.basis.z).angle_to(p - cam.global_position))

func _process(_d: float) -> bool:
	if fase == 0:
		t0 = Time.get_ticks_msec(); fase = 1
	elif fase == 1 and Time.get_ticks_msec() - t0 > 4000:
		var es := _esp()
		_checar(es.size() == 2, "%d espiões (2)" % es.size())
		var vis := 0
		var sem_corpo := true
		var longe := true
		var fora := true
		var pequenos := true
		for d in es:
			var v: Node3D = d["vulto"]
			for n in ["Cabeca", "Corpo", "Ombro", "Pescoco"]:
				if v.get_node_or_null(n) != null: sem_corpo = false
			if v.get_node_or_null("Olhos") == null or v.get_node_or_null("Mao0") == null or v.get_node_or_null("Mao1") == null:
				sem_corpo = false
			if d["visivel"]:
				vis += 1
				var p: Vector3 = (d["no"] as Node3D).global_position
				if absf(p.x) < 9.0: longe = false
				if _ang(p) < 60.0: fora = false
			if Esp.RAIO_OLHO > 0.025: pequenos = false
		_checar(vis == 2, "os dois apareceram (%d)" % vis)
		_checar(sem_corpo, "só olhos e duas mãos (sem cabeça, pescoço, ombro, corpo)")
		_checar(pequenos, "olhos pequenos (raio %.3f)" % Esp.RAIO_OLHO)
		_checar(longe, "nas árvores longe da estrada (|x| >= 9)")
		_checar(fora, "apareceram fora da vista")
		_checar(esp.find_children("*", "Light3D", true, false).is_empty(), "sem luz de verdade")
		# vira a câmera direto para o primeiro
		var d0: Dictionary = es[0]
		spot_antes = d0["spot"]
		cam.look_at_from_position(cam.global_position, (d0["olhos"] as Node3D).global_position)
		t0 = Time.get_ticks_msec(); fase = 2
	elif fase == 2 and Time.get_ticks_msec() - t0 > 600:
		var d0: Dictionary = _esp()[0]
		_checar(not d0["visivel"] and not (d0["no"] as Node3D).visible, "olhou direto: sumiu")
		t0 = Time.get_ticks_msec(); fase = 3
	elif fase == 3 and Time.get_ticks_msec() - t0 > 9500:
		var d0: Dictionary = _esp()[0]
		_checar(d0["visivel"], "voltou depois de uns segundos")
		var p: Vector3 = (d0["no"] as Node3D).global_position
		_checar(d0["spot"] != spot_antes, "em outra árvore (%d -> %d)" % [spot_antes, d0["spot"]])
		_checar(_ang(p) > 60.0, "fora da vista (%.0f graus)" % _ang(p))
		mundo.queue_free()
		esp = null
		t0 = Time.get_ticks_msec(); fase = 4
	elif fase == 4 and Time.get_ticks_msec() - t0 > 300:
		var ab: Node = load("res://scenes/abertura.tscn").instantiate()
		root.add_child(ab)
		mundo = ab
		t0 = Time.get_ticks_msec(); fase = 5
	elif fase == 5 and Time.get_ticks_msec() - t0 > 6000:
		var e: Node = mundo.find_child("OlhosEspiando", true, false)
		_checar(e != null and (e.get("_esp") as Array).size() == 2, "abertura: 2 espiões")
		var soltos := _soltos()
		_checar(soltos == 0, "nenhum olho fora de um vulto (%d soltos)" % soltos)
		print("RESULTADO olhos_espiando: ok=%d falhas=%d" % [ok, falhas])
		quit(1 if falhas > 0 else 0)
		fase = 6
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
