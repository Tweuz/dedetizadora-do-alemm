extends SceneTree
# Chamados novos: sino, espelhos, fusíveis (ordem), rádio. Lógica no servidor, jogador falso.
const Noite = preload("res://scripts/noite.gd")
var falhas := 0
var noite: Node
var jog: CharacterBody3D
var cumpridos: Array = []
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("FALHA: ", m)
	else:
		print("OK   ", m)
func no_do(id: String) -> Node3D:
	for n in noite.get_children():
		if n is Node3D and n.get("id") == id:
			return n
	return null
func _initialize() -> void:
	process_frame.connect(_rodar, CONNECT_ONE_SHOT)

func _rodar() -> void:
	jog = CharacterBody3D.new()
	jog.name = "1"
	jog.add_to_group("players")
	var cab := Node3D.new(); cab.name = "Head"; cab.position = Vector3(0, 1.6, 0); jog.add_child(cab)
	var cam := Camera3D.new(); cam.name = "Camera3D"; cab.add_child(cam)
	root.add_child(jog)
	noite = Noite.new()
	noite.name = "Noite"
	root.add_child(noite)
	noite.chamado_concluido.connect(func(t): cumpridos.append(t))
	noite.iniciar(5, 1, true)
	# sino
	noite.chamados.clear()
	noite._novo_chamado("sino")
	var n := no_do("ch_sino")
	ok(n != null, "sineta criada")
	jog.global_position = n.global_position
	noite.processar("ch_sino", 1)
	ok(cumpridos.has("sino"), "sino cumprido")
	# espelhos
	noite._novo_chamado("espelhos")
	var e0 := no_do("ch_esp_0"); var e1 := no_do("ch_esp_1")
	ok(e0 != null and e1 != null, "2 espelhos")
	jog.global_position = e0.global_position
	noite.processar("ch_esp_0", 1)
	noite.processar("ch_esp_0", 1)
	ok(not cumpridos.has("espelhos"), "um espelho só não basta (repetir não conta)")
	noite.processar("ch_esp_1", 1)
	ok(cumpridos.has("espelhos"), "espelhos cumprido com os 2")
	# fusíveis: errar recomeça, ordem certa conclui
	noite._novo_chamado("fusiveis")
	var ordem: Array = noite._fus_ordem.duplicate()
	ok(ordem.size() == 3, "ordem sorteada %s" % str(ordem))
	var f0 := no_do("ch_fus_0")
	jog.global_position = f0.global_position
	var errado: int = int(ordem[1])
	noite.processar("ch_fus_%d" % errado, 1)
	ok(noite._fus_prox == 0 and not cumpridos.has("fusiveis"), "fusível errado recomeça")
	noite.processar("ch_fus_%d" % int(ordem[0]), 1)
	noite.processar("ch_fus_%d" % int(ordem[1]), 1)
	ok(noite._fus_prox == 2, "2 certos")
	noite.processar("ch_fus_%d" % int(ordem[2]), 1)
	ok(cumpridos.has("fusiveis"), "fusíveis cumprido")
	# rádio
	noite._novo_chamado("radio")
	var r := no_do("ch_radio")
	ok(r != null, "rádio criado")
	jog.global_position = r.global_position
	noite.processar("ch_radio", 1)
	ok(cumpridos.has("radio"), "rádio cumprido")
	print("NOITE CHAMADOS NOVOS: ", "OK" if falhas == 0 else "%d falhas" % falhas)
	quit(falhas)
