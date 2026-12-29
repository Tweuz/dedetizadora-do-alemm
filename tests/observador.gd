extends SceneTree
## Observador (só visual): modelo, olhar da cabeça (LookAtModifier3D) a < 25 m, desvanecer -> sumiu.
## godot --headless --path . --script tests/observador.gd

var falhas := 0
var obs: Node3D
var cam: Camera3D
var k := 0
var sumiu := false
var t0 := 0

func _ok(c: bool, m: String) -> void:
	print(("  ok   " if c else "  FALHA ") + m)
	if not c:
		falhas += 1

func _initialize() -> void:
	obs = load("res://scenes/observador.tscn").instantiate()
	root.add_child(obs)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(40, 1.7, 0)   # longe: não olha

func _process(_d: float) -> bool:
	k += 1
	if k == 3:
		_ok(obs.find_children("*", "Skeleton3D", true, false).size() == 1, "esqueleto do modelo")
		var la := obs.find_children("*", "LookAtModifier3D", true, false)
		_ok(la.size() == 1 and la[0].bone_name == "cabeca", "LookAtModifier3D na cabeça")
		_ok(obs.is_in_group("observador"), "grupo observador")
		obs.encarar(Vector3(5, 0, 0))
		_ok(absf(wrapf(obs.rotation.y - atan2(-5.0, 0.0), -PI, PI)) < 0.01, "encarar(): corpo de frente para o ponto")
		obs.rotation.y = 0.0
		obs._dir_atual = Vector3.FORWARD
		obs._pos_encarar = Vector3.INF
		_ok(not obs.olhando, "longe (40 m): não olha")
		cam.global_position = Vector3(3, 1.7, -6)
	if k == 10:
		_ok(obs.olhando, "perto (7 m): olha")
		var p0: Vector3 = obs.get_node("AlvoOlhar").global_position
		_ok(p0.distance_to(Vector3(0, 1.75, -3)) < 0.5, "vira devagar (alvo quase parado no começo)")
		obs.sumiu.connect(func(): sumiu = true)
		obs.desvanecer(0.4)
		t0 = Time.get_ticks_msec()
	if k > 10 and (sumiu or Time.get_ticks_msec() - t0 > 3000):
		_ok(sumiu, "desvanecer emitiu sumiu")
		_ok(not obs.visible, "sumiu de vista")
		obs.aparecer()
		_ok(obs.visible, "aparecer volta")
		print("FALHAS: %d" % falhas)
		quit(1 if falhas > 0 else 0)
		return true
	return false
