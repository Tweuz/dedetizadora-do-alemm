extends SceneTree
# Menu novo: sem campo de nome, intro termina, botoes certos, host funciona pelo botao
var main: Node
var f := 0
var menu: Control
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _textos(n: Node, saida: Array) -> void:
	if n is Button: saida.append(n.text)
	if n is Label: saida.append(n.text)
	for c in n.get_children(): _textos(c, saida)
func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		menu = main.get_node("UI/Menu")
		ok(menu._intro_ativa, "intro comeca ativa")
		var tudo := []
		_textos(menu, tudo)
		var junto := " ".join(tudo).to_lower()
		ok(not ("seu nome" in junto or "jogando como" in junto or "padre" in junto), "nenhum texto de nome nem 'padre'")
		menu._fim_intro()
		ok(not menu._intro_ativa and menu._telas["principal"].visible, "intro termina e mostra o menu")
		var bs := []
		_textos(menu._telas["principal"], bs)
		print("  principal: ", bs)
		ok("NOVA NOITE (VIGÍLIA) SOLO" in bs and "NOVA NOITE (VIGÍLIA) EM GRUPO" in bs and "CONVIDAR AMIGOS" in bs and "CONFIGURAÇÕES" in bs, "botoes principais")
		menu._mostrar("dificuldade")
		var ds := []
		_textos(menu._telas["dificuldade"], ds)
		print("  dificuldade: ", ds)
		menu._escolher_dificuldade(2)
		ok(menu._dificuldade == 2 and menu._botoes_dif[2].button_pressed and not menu._botoes_dif[1].button_pressed, "escolher dificuldade")
		menu._convidar_amigos()
		print("  status: ", menu._status.text)
		menu._mostrar("config")
		menu._ao_escolher_qualidade(0)
		ok(menu.Config.qualidade == 0 and not menu.Config.sombras and menu.Config.escala_3d < 0.7, "preset Baixo aplica")
		menu._mostrar("dificuldade")
		menu._comecar()
	if f == 60:
		ok(not menu.visible, "menu some ao iniciar partida")
		var h = main.get_node_or_null("Historia")
		ok(h != null and h.dificuldade() == 2, "dificuldade chegou na historia")
		ok(get_first_node_in_group("players") != null, "jogador criado")
		quit()
	return false
