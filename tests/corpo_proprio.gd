extends SceneTree
var main: Node
var f := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	f += 1
	if f == 5: main._on_host_requested("T", 1)
	if f == 300: _roda()
	return false
func _roda() -> void:
	var p = get_first_node_in_group("players")
	var c = p.get_node("Corpo")
	var pivo = c.get_node("Pivo")
	ok(pivo.visible, "o próprio jogador vê o corpo")
	var cab = c._partes.get("head")
	ok(cab != null and not cab.visible, "cabeça e máscara escondidas pra ele")
	ok(pivo.position.z > 0.1, "corpo recuado (câmera fora do peito)")
	ok(c._anim != null and c._anim.active, "animação ligada no dono")
	p.stamina = 0.0
	p.cansado = true
	await create_timer(0.1).timeout
	ok(c.cansado_vis, "cansado passa para o corpo")
	p.cansado = false
	# andando de costas toca a passada ao contrário
	c._vel = 3.0
	c._frente_k = -1.0
	c._anim.play("walk")
	c._process(0.016)
	ok(c._anim.speed_scale < 0.0 or c._frente_k > -0.35, "de costas: passada ao contrário")
	quit()
