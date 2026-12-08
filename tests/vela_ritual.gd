extends SceneTree
# Vela do ritual (visual, rodada 12): apagada no castiçal até pentagrama_cheio, acesa depois; quem pega
# leva a vela acesa (presa na câmera dele, com luz); se apaga: fumaça e volta ao castiçal; chegando ao
# centro do pentagrama a vela fica lá acesa. Com CAPTURA=1 salva prints em user:// (vela_N.png).
var main: Node
var f := 0
var fase := 0
var falhas := 0
var t0 := 0
var h; var p; var v
var e1 := 0.0
var cap := OS.get_environment("CAPTURA") == "1"
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _seg() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0
func _shot(n: String) -> void:
	if cap:
		root.get_viewport().get_texture().get_image().save_png("user://vela_%s.png" % n)
func _olhar(de: Vector3, para: Vector3) -> void:
	p.global_position = de
	p.rotation.y = atan2(-(para.x - de.x), -(para.z - de.z))
	p.camera.get_parent().rotation.x = -0.35
func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main); current_scene = main
	if f == 10: main._on_host_requested("T", 1, true)
	if fase == 0 and f == (760 if cap else 250):
		h = main.get_node("Historia"); p = get_first_node_in_group("players")
		v = main.find_child("VelaRitual", true, false)
		ok(v != null, "nó VelaRitual existe")
		ok(v._vela_altar.visible and not v._chama_altar.visible, "vela no castiçal, apagada")
		h._definir("pentagrama_cheio", true)
		ok(v._chama_altar.visible, "pentagrama cheio: vela do altar acesa")
		_olhar(Vector3(4.0, 0.2, -39.6), Vector3(4.0, 1.0, -41.4))
		t0 = Time.get_ticks_msec(); fase = 1
	elif fase == 1 and _seg() > 1.0:
		_shot("1_altar")
		h._pedido_ritual(1, p)
		ok(int(h.estado.get("ritual_vela", 0)) == 1, "pegou a vela")
		ok(is_instance_valid(v._mao) and v._mao.get_parent() == p.camera, "vela presa na câmera de quem leva")
		ok(v._luz != null and v._luz.visible, "luz da chama")
		ok(not v._vela_altar.visible, "castiçal vazio")
		t0 = Time.get_ticks_msec(); fase = 2
	elif fase == 2 and _seg() > 1.0:
		_shot("2_mao")
		e1 = v._chama.scale.y
		t0 = Time.get_ticks_msec(); fase = 21
	elif fase == 21 and _seg() > 0.15:
		ok(absf(v._chama.scale.y - e1) > 0.001, "chama tremula")
		h._apagar_ritual("teste")
		t0 = Time.get_ticks_msec(); fase = 3
	elif fase == 3 and _seg() > 0.6 and not cap:
		fase = 31
	elif fase == 3 and _seg() > 0.6:
		_olhar(Vector3(3.2, 0.2, -38.6), Vector3(4.0, 1.0, -41.4))
		p.camera.get_parent().rotation.x = -0.6
		fase = 31
	elif fase == 31 and _seg() > 0.75:
		ok(v._mao == null, "apagou: vela saiu da mão")
		ok(v._vela_altar.visible and v._chama_altar.visible, "voltou acesa ao castiçal")
		ok(v.find_children("*", "CPUParticles3D", false, false).size() == 1, "fumaça")
		_shot("3_apagou")
		h._pedido_ritual(1, p)
		p.global_position = Vector3(25.0, -3.4, -33.0)
		t0 = Time.get_ticks_msec(); fase = 4
	elif fase == 4 and _seg() > 1.0:
		ok(h.tem("pentagrama_completo"), "chegou ao centro: pentagrama completo")
		ok(is_instance_valid(v._mao) and v._mao.name == "VelaNoPentagrama", "vela ficou acesa no centro do pentagrama")
		ok(not v._vela_altar.visible, "castiçal vazio no fim")
		_olhar(Vector3(25.0, -3.5, -30.8), Vector3(25.0, -3.2, -33.0))
		t0 = Time.get_ticks_msec(); fase = 5
	elif fase == 5 and _seg() > 0.8:
		_shot("4_pentagrama")
		print("VELA_RITUAL: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false
