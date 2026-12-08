extends SceneTree
# Caminho inteiro até o fim, pelo servidor (como se o jogador apertasse E perto de cada coisa):
# velas -> (grade) -> sino e órgão -> alavancas -> espelhos -> selos -> fusíveis -> pentagrama ->
# vela do ritual -> diário -> cena final. Os passos que só pedem levar item (chave, pertences) são
# atalhados com _definir. Em cada parada mede o FPS (rodar COM tela; vsync desligado).
# Uso: Godot --path . --resolution 1280x720 --script tests/caminho_completo.gd [-- --qualidade=0|1|2]
var main: Node
var h; var p
var f := 0
var falhas := 0
var passo := -1
var t0 := 0
var medindo := false
var tempos: Array = []
var t_ant := 0
var tabela: Array = []
var cap := OS.get_environment("CAPTURA") == "1"

func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1

func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main

func _no(id: String) -> Node3D:
	for n in get_nodes_in_group("interactables"):
		if n.get("id") == id:
			return n
	return null

# põe o jogador ~1,2 m na frente do objeto, olhando para ele
func _perto(id: String) -> void:
	var n := _no(id)
	if n == null:
		print("FALHA sem nó ", id); falhas += 1
		return
	var alvo: Vector3 = n.global_position
	var de := alvo + Vector3(0, 0, 1.2)
	_olhar(de + Vector3(0, -1.0, 0), alvo)

func _olhar(pe: Vector3, alvo: Vector3) -> void:
	p.global_position = pe
	p.velocity = Vector3.ZERO
	var d: Vector3 = alvo - (pe + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	(p.camera.get_parent() as Node3D).rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func _pedir(id: String) -> void:
	_perto(id)
	h._servidor_processa(id, 1)

# [nome, função que faz o passo e deixa a câmera no lugar, o que tem que estar verdadeiro depois]
var passos := [
	["velas do altar", "_p_velas", "altar_aberto"],
	["sino", "_p_sino", ""],
	["órgão (retratos)", "_p_orgao", "retratos_ok"],
	["alavancas", "_p_alavancas", "alavancas_ok"],
	["espelhos", "_p_espelhos", "caixa_aberto"],
	["selos", "_p_selos", "selos_ok"],
	["fusíveis", "_p_fusiveis", "cofre_fundo_aberto"],
	["pentagrama cheio", "_p_pentagrama", "pentagrama_cheio"],
	["vela do ritual", "_p_vela", "pentagrama_completo"],
	["diário e final", "_p_final", "final"],
]

func _p_velas() -> void:
	for i in h.dados.get("ordem_velas", []):
		_pedir("vela_%d" % int(i))
	h._definir("porta_subsolo_aberta", true)   # atalho: a chave do altar abre a grade

func _p_sino() -> void:
	_pedir("sino")
	_olhar(Vector3(-3.0, 0.0, -37.5), Vector3(-4.7, 2.0, -41.2))
	ok(int(h.estado.get("sino_toque", 0)) >= 1, "o sino tocou")

func _p_orgao() -> void:
	for q in h.dados.get("ordem_retratos", []):
		_pedir("retrato_%d" % int(q))
	_olhar(Vector3(15.5, -3.5, -22.5), Vector3(15.5, -2.0, -27.7))

func _p_alavancas() -> void:
	_pedir("alavanca_a")
	_pedir("alavanca_b")

func _p_espelhos() -> void:
	var alvo: Array = h.dados.get("espelhos", [])
	for i in range(3):
		var guarda := 0
		while int(h.estado.get("espelho_%d" % i, 0)) != int(alvo[i]) and guarda < 9:
			_pedir("espelho_%d" % i)
			guarda += 1
	_olhar(Vector3(15.0, -3.5, -19.6), Vector3(15.0, -2.6, -14.5))

func _p_selos() -> void:
	var seqs: Array = h.dados.get("ordem_seq", [])
	for k in range(seqs.size()):
		for i in seqs[k]:
			_pedir("seq_%d_%d" % [k, int(i)])

func _p_fusiveis() -> void:
	var certo: Array = h.dados.get("fusiveis", [])
	for i in range(5):
		if bool(h.estado.get("fus_%d" % i, false)) != bool(certo[i]):
			_pedir("fus_%d" % i)

func _p_pentagrama() -> void:
	for n in range(1, 6):   # atalho: levar os 5 pertences até as pontas
		h._definir("pentagrama_p%d" % n, true)
	h._pentagrama_cheio(1)
	_olhar(Vector3(25.0, -3.5, -29.5), Vector3(25.0, -3.3, -33.0))

func _p_vela() -> void:
	_pedir("ritual_vela")
	ok(int(h.estado.get("ritual_vela", 0)) == 1, "pegou a vela do ritual")
	# anda até o pentagrama (o servidor só confere velocidade; o caminho em si é teleportado aqui)
	p.global_position = Vector3(25.0, -3.4, -33.0)

func _p_final() -> void:
	_perto("diario")   # o nó é "diario"; o pedido de quem leu é "diario_lido"
	h._servidor_processa("diario_lido", 1)

func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		var cfg = load("res://scripts/configuracoes.gd")
		cfg.carregar()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--qualidade="):
				cfg.aplicar_preset(a.substr(12).to_int())
		cfg.tela_cheia = false
		cfg.vsync = false
		cfg.aplicar(self)
		main._on_host_requested("T", 1, true)
	if f == 760:
		h = main.get_node("Historia"); p = get_first_node_in_group("players")
		p.set_physics_process(false)
		var g: Node3D = get_first_node_in_group("ghost")   # o padre longe: o roteiro não pode ser pego
		if g:
			g.global_position = Vector3(300, 0, 300)
			g.set_physics_process(false)
		passo = 0
		_comecar()
	if passo < 0 or passo >= passos.size():
		return false
	var agora := Time.get_ticks_msec()
	if medindo:
		tempos.append(agora - t_ant)
		t_ant = agora
	if not medindo and agora - t0 > 1500:
		medindo = true; tempos.clear(); t_ant = agora
	if medindo and agora - t0 > 4000:
		var soma := 0.0
		var pior := 0
		for t in tempos:
			soma += t; pior = maxi(pior, t)
		var fps: float = 1000.0 * tempos.size() / maxf(soma, 1.0)
		var px: Array = passos[passo]
		if str(px[2]) != "":
			ok(h.tem(px[2]), "%s: %s" % [px[0], px[2]])
		tabela.append("%-18s %5.0f fps (pior quadro %d ms)" % [px[0], fps, pior])
		if cap:
			root.get_viewport().get_texture().get_image().save_png("user://caminho_%d.png" % passo)
		passo += 1
		if passo >= passos.size():
			print("--- FPS por parada ---")
			for l in tabela:
				print(l)
			print("CAMINHO_COMPLETO: ", "OK" if falhas == 0 else "%d falhas" % falhas)
			quit(falhas)
		else:
			_comecar()
	return false

func _comecar() -> void:
	medindo = false
	t0 = Time.get_ticks_msec()
	call(passos[passo][1])
