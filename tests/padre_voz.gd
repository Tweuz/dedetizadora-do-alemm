extends SceneTree
# O padre só fala quando está perto: longe fica calado, perto fala com o nome do jogador.
var main: Node
var frames := 0
var g: Node
var p: Node
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("Mateus", 1)
	if frames == 200:
		g = get_first_node_in_group("ghost"); p = get_first_node_in_group("players")
		g.current_phase = g.Phase.ACTIVE
		g._script_lock = true  # parado: chamamos _vigiar_voz direto
		g.current_state = g.State.PATROL
		g.global_position = Vector3(0, 0, -10)
		p.global_position = Vector3(0, 0.3, 20)  # longe (30 m)
		g._voz_cd = 0.0
	if frames > 200 and frames < 400 and frames % 10 == 0: g._vigiar_voz(0.1)
	if frames == 260:
		print("OK   longe fica calado" if g._voz_cd <= 0.0 else "FALHA falou de longe cd=%s" % g._voz_cd)
		p.global_position = Vector3(0, 0.3, -5)  # 5 m
	if frames == 330:
		print("OK   perto falou (cooldown ativo)" if g._voz_cd > 10.0 else "FALHA nao falou perto cd=%s" % g._voz_cd)
		g._voz_cd = 0.0
		g.current_state = g.State.SEARCH
		p.global_position = Vector3(0, 0.3, 4)  # 14 m, escondido
	if frames == 400:
		print("OK   procurando falou de mais longe" if g._voz_cd > 10.0 else "FALHA busca nao falou cd=%s" % g._voz_cd)
		var f: String = g.FalasPadre.escolher(g.FalasPadre.PROCURANDO, "Mateus")
		print("OK   frase usa o nome: ", f if f.contains("Mateus") or not g.FalasPadre.PROCURANDO[0].contains("%s") else "FALHA")
		quit()
	return false
