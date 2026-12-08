extends SceneTree
# Rodada 10: abrir a grade do subsolo não pode travar o jogo (a leitura da geometria era feita na hora,
# ~1,4 s parado). Confere: grade fechada = o padre não tem caminho para o subsolo; aberta = tem, e
# nenhum quadro passa de 250 ms enquanto a malha é refeita.
var main: Node
var frames := 0
var falhas := 0
var h: Node
var mapa: RID
var t_abriu := 0
var pior := 0.0
var t_ant := 0
const DE := Vector3(8.75, 0.0, -6.0)
const PARA := Vector3(15.0, -3.5, -24.0)
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _chega() -> float:
	var a := NavigationServer3D.map_get_closest_point(mapa, DE)
	var b := NavigationServer3D.map_get_closest_point(mapa, PARA)
	var c := NavigationServer3D.map_get_path(mapa, a, b, true)
	if c.is_empty(): return 999.0
	return c[c.size() - 1].distance_to(PARA)
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1, true)
	if frames == 200:
		h = main.find_child("Historia", true, false)
		for r in root.find_children("*", "NavigationRegion3D", true, false):
			mapa = (r as NavigationRegion3D).get_navigation_map()
		var g = get_first_node_in_group("ghost")
		if g: g.set_physics_process(false)
		ok(_chega() > 2.0, "grade fechada: sem caminho para o subsolo (fica a %.1f m)" % _chega())
		h._definir("porta_subsolo_aberta", true)
		t_abriu = Time.get_ticks_msec()
		t_ant = Time.get_ticks_usec()
	if t_abriu > 0:
		var agora := Time.get_ticks_usec()
		pior = maxf(pior, (agora - t_ant) / 1000.0)
		t_ant = agora
		if Time.get_ticks_msec() - t_abriu > 7000:
			ok(_chega() < 1.0, "grade aberta: o padre tem caminho até o subsolo (fica a %.2f m)" % _chega())
			ok(pior < 250.0, "nenhuma travada ao refazer a malha (pior quadro %.0f ms)" % pior)
			print("FALHAS: %d" % falhas)
			quit()
	return false
