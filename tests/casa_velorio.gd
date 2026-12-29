extends SceneTree
## Casa de velório (Vigília): monta, conta portas e móveis e abre/fecha uma porta.
## godot --headless --path . --script tests/casa_velorio.gd

var falhas := 0
var casa: Node3D
var passo := 0
var t_porta := 0


func _ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		falhas += 1
		print("  FALHA ", msg)


func _initialize() -> void:
	casa = load("res://scenes/casa_velorio.tscn").instantiate()
	root.add_child(casa)


func _process(_d: float) -> bool:
	passo += 1
	if passo == 2:
		_ok(get_nodes_in_group("porta_casa").size() >= 15, "portas: %d" % get_nodes_in_group("porta_casa").size())
		_ok(casa.get_node("Moveis").get_child_count() >= 100, "móveis: %d" % casa.get_node("Moveis").get_child_count())
		_ok(casa.velas.size() >= 6, "velas: %d" % casa.velas.size())
		_ok(casa.get_node("Malhas").get_child_count() <= 60, "malhas por material: %d" % casa.get_node("Malhas").get_child_count())
		var p: Node = get_nodes_in_group("porta_casa")[0]
		_ok(p.is_in_group("interactables") and p.get_node_or_null("InteractionArea") != null, "porta interagível (área filha direta)")
		_ok((p.get_node("InteractionArea") as Area3D).collision_layer == 8, "área na camada 8")
		p.usar(null)
		t_porta = Time.get_ticks_msec()
	if passo > 2 and passo < 100000 and t_porta > 0 and Time.get_ticks_msec() - t_porta > 1300:
		t_porta = 0
		passo = 100000
		var p: Node = get_nodes_in_group("porta_casa")[0]
		_ok(p.aberta, "porta abriu com usar()")
		_ok(absf((p.get_node("Folha") as Node3D).rotation.y) > 1.5, "folha girou")
		p.trancada = true
		p.usar(null)
	if passo == 100010:
		var p: Node = get_nodes_in_group("porta_casa")[0]
		_ok(p.aberta, "trancada não muda")
		print("FALHAS: ", falhas)
		quit(1 if falhas > 0 else 0)
		return true
	return false
