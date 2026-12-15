extends SceneTree
# Corpo do próprio jogador e andar por código (rodada 13): o dono se vê do pescoço para baixo, o peito
# fica atrás da câmera, o pé plantado não escorrega e de costas/de lado o passo muda de verdade.
var main: Node
var f := 0
var falhas := 0
func ok(c: bool, m: String) -> void:
	if not c: falhas += 1
	print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	f += 1
	if f == 5: main._on_host_requested("T", 1)
	if f == 300: _roda()
	return false

# passo durante um ciclo: devolve [quanto o pé direito anda para a frente no ar, deslize do pé plantado (m/s)]
func _ciclo(b: Node3D, vel: float, dir: Vector2) -> Array:
	var e := {"vel": vel, "dir": dir}
	for i in range(120): b.mover(1.0 / 60.0, e)
	var no_ar := Vector2.ZERO
	var deslize := 0.0
	var n := 0
	var ant: Vector3 = b.pecas["pe_d"].position
	for i in range(120):
		b.mover(1.0 / 60.0, e)
		var p: Vector3 = b.pecas["pe_d"].position
		var v := Vector2(p.x - ant.x, -(p.z - ant.z)) * 60.0
		if p.y < b.TORNOZELO + 0.002 and ant.y < b.TORNOZELO + 0.002:
			deslize += (v + dir * vel).length()      # plantado: anda para trás na velocidade do corpo
			n += 1
		elif p.y > b.TORNOZELO + 0.05:
			no_ar += v
		ant = p
	return [no_ar.dot(dir), deslize / maxf(n, 1)]

func _roda() -> void:
	var p = get_first_node_in_group("players")
	var c = p.get_node("Corpo")
	var b = c.boneco
	ok(b != null and b.visible, "o próprio jogador vê o corpo")
	var cab: Array = b.malhas_de("cabeca")
	var so_sombra := true
	for mi in cab:
		if mi.is_visible_in_tree() and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			so_sombra = false
	ok(cab.size() > 0 and so_sombra, "cabeça e máscara não aparecem para ele (só a sombra)")
	ok(b.position.z > 0.1, "corpo recuado (câmera fora do peito)")
	p.stamina = 0.0
	p.cansado = true
	await create_timer(0.1).timeout
	ok(c.cansado_vis, "cansado passa para o corpo")
	p.cansado = false
	p.stamina = 100.0
	c.set_process(false)
	# peito sempre atrás da câmera, em qualquer passo
	var cam := Vector3(0, 1.6, 0)
	var perto := 9.0
	for vel in [0.0, 3.5, 6.0]:
		for i in range(90):
			b.mover(1.0 / 60.0, {"vel": vel, "dir": Vector2(0, 1), "cansado": i > 45})
			for mi in b.malhas_de("tronco"):
				var cx: AABB = (b.transform * (b.pecas["tronco"] as Node3D).transform) * (mi as MeshInstance3D).get_aabb()
				perto = minf(perto, cam.distance_to(cam.clamp(cx.position, cx.end)))
	ok(perto > 0.06, "peito não entra na câmera (mais perto: %.2f m)" % perto)
	var fr := _ciclo(b, 3.5, Vector2(0, 1))
	var tr := _ciclo(b, 2.5, Vector2(0, -1))
	var la := _ciclo(b, 2.5, Vector2(1, 0))
	ok(fr[0] > 0.0 and tr[0] > 0.0 and la[0] > 0.0, "de frente, de costas e de lado: o pé no ar vai para onde o corpo vai")
	ok(fr[1] < 0.8, "pé plantado quase não escorrega andando (%.2f m/s)" % fr[1])
	# lanterna: uma só na mão, e some quando há item
	c.set_process(true)
	p.flashlight.visible = true
	await create_timer(0.4).timeout
	ok(b.find_children("LanternaMao", "", true, false).size() == 1 and b.get_node("PegaD/LanternaMao").is_visible_in_tree(), "lanterna (uma só) na mão com a luz acesa")
	p.flashlight.visible = false
	await create_timer(0.1).timeout
	ok(not b.get_node("PegaD/LanternaMao").is_visible_in_tree(), "lanterna some com a luz apagada")
	print("falhas: %d" % falhas)
	quit(1 if falhas else 0)
