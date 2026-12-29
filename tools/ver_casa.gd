extends SceneTree
## Fotos e FPS da casa de velório (rodar COM tela):
##   godot --path . --resolution 1280x720 --script tools/ver_casa.gd -- <pasta> [claro|jogo] [qualidade 0-2] [fps]
## claro = luz ambiente forte para conferir a montagem; jogo = como no jogo (lanterna do jogador).
## Com "fps", passa por todas as vistas medindo o FPS (4 s em cada) e grava fps.txt na pasta.

const Config := preload("res://scripts/configuracoes.gd")

const VISTAS := [
	["01_frente", Vector3(0, 1.6, 9.2), Vector3(0, 2.0, 5)],
	["02_hall", Vector3(0.2, 1.6, 5.4), Vector3(0, 1.3, 0)],
	["03_sala", Vector3(-2.6, 1.6, 5.4), Vector3(-6, 1.0, 1.5)],
	["04_sala_b", Vector3(-3.0, 1.6, 1.2), Vector3(-6.5, 1.0, 4.5)],
	["05_cozinha", Vector3(-2.7, 1.6, -0.6), Vector3(-6, 0.9, -4.5)],
	["06_capela", Vector3(2.8, 1.6, 4.8), Vector3(5.0, 1.0, -3)],
	["07_caixao", Vector3(6.6, 1.5, -0.2), Vector3(5.0, 0.9, -3)],
	["08_corredor", Vector3(0.0, 1.6, -0.3), Vector3(0, 1.2, -6)],
	["09_escada", Vector3(-1.4, 1.6, 1.6), Vector3(-1.4, 3.6, -5)],
	["10_cima", Vector3(0.6, 5.0, 5.5), Vector3(0.0, 4.4, -3)],
	["11_q_casal", Vector3(-2.6, 5.0, 5.4), Vector3(-5.5, 4.0, 0.5)],
	["12_q_falecido", Vector3(2.6, 5.0, 5.2), Vector3(6.5, 4.0, 0.8)],
	["13_banheiro", Vector3(2.5, 5.0, -2.6), Vector3(7, 4.0, -2)],
	["14_rouparia", Vector3(-2.6, 5.0, -0.8), Vector3(-6.5, 4.0, -4)],
	["15_porao", Vector3(-0.8, -1.4, -2.5), Vector3(0.0, -2.4, 5)],
	["16_cripta", Vector3(-2.6, -1.4, -0.8), Vector3(-6.5, -2.5, -4)],
	["17_caldeira", Vector3(2.6, -1.4, 2.5), Vector3(6, -2.0, -2)],
	["18_deposito", Vector3(-2.6, -1.4, 4.0), Vector3(-6.5, -2.5, 2.5)],
	["19_quintal", Vector3(-7.5, 1.7, -7.0), Vector3(3, 0.6, -12)],
	["20_poco", Vector3(7.5, 1.7, -8.0), Vector3(3.5, 0.8, -10.5)],
]

var pasta := ""
var modo := "claro"
var medir := false
var casa: Node3D
var cam: Camera3D
var lanterna: SpotLight3D
var k := -1
var f := 0
var t0 := 0
var frames := 0
var linhas: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	pasta = args[0]
	if args.size() > 1:
		modo = args[1]
	if args.size() > 2:
		Config.carregar()
		Config.aplicar_preset(int(args[2]))
		Config.tela_cheia = false   # medir na resolução pedida (o save do jogador pode estar em tela cheia)
		Config.vsync = false
		Config.aplicar(self)
	medir = args.size() > 3 and args[3] == "fps"
	DirAccess.make_dir_recursive_absolute(pasta)
	casa = load("res://scenes/casa_velorio.tscn").instantiate()
	if modo == "claro":
		casa.set_meta("sem_ambiente", true)
	root.add_child(casa)
	if modo == "claro":
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		e.environment.background_mode = Environment.BG_COLOR
		e.environment.background_color = Color(0.2, 0.2, 0.22)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.environment.ambient_light_color = Color.WHITE
		e.environment.ambient_light_energy = 0.9
		root.add_child(e)
	cam = Camera3D.new()
	cam.fov = 75
	cam.near = 0.05
	root.add_child(cam)
	cam.make_current()
	lanterna = SpotLight3D.new()
	lanterna.spot_range = 22.0
	lanterna.spot_angle = 26.0
	lanterna.light_energy = 2.2
	lanterna.light_color = Color(1.0, 0.95, 0.85)
	lanterna.shadow_enabled = true
	lanterna.position = Vector3(0.18, -0.15, 0)
	cam.add_child(lanterna)
	lanterna.visible = modo != "claro"


func _process(_d: float) -> bool:
	f += 1
	if k < 0:
		if f > 30:
			k = 0
			_ir(0)
		return false
	if medir:
		frames += 1
		if Time.get_ticks_msec() - t0 >= 4000:
			var fps := frames * 1000.0 / (Time.get_ticks_msec() - t0)
			linhas.append("%s\t%.1f" % [VISTAS[k][0], fps])
			print("[FPS] ", VISTAS[k][0], " ", snappedf(fps, 0.1))
			if k == 1 or k == 6 or k == 16:
				root.get_texture().get_image().save_png(pasta + "/" + VISTAS[k][0] + ".png")
			return _proxima()
		# balança a câmera devagar (como alguém olhando em volta)
		var a := (Time.get_ticks_msec() - t0) / 4000.0 * TAU
		cam.look_at(VISTAS[k][2] + Vector3(sin(a) * 1.5, 0, cos(a) * 0.8))
		return false
	if f % 10 == 9:
		root.get_texture().get_image().save_png(pasta + "/" + VISTAS[k][0] + ".png")
		return _proxima()
	return false


func _proxima() -> bool:
	k += 1
	if k >= VISTAS.size():
		if medir:
			var arq := FileAccess.open(pasta + "/fps.txt", FileAccess.WRITE)
			arq.store_string("\n".join(linhas) + "\n")
		quit()
		return true
	_ir(k)
	return false


func _ir(i: int) -> void:
	cam.position = VISTAS[i][1]
	cam.look_at(VISTAS[i][2])
	f = 0
	frames = 0
	t0 = Time.get_ticks_msec()
