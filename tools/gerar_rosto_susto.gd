extends SceneTree
# Renderiza o rosto do monstro para o susto (assets/susto/rosto_1..3.png, 512x512, fundo preto).
# Rodar com tela:  godot --path . --script tools/gerar_rosto_susto.gd
const PM := preload("res://scripts/padre_monstro.gd")
# boca (rad; negativo fecha), cabeça deitada, distância, altura do alvo, FOV
const POSES := [[-0.25, 0.12, 0.95, 0.02, 34.0], [0.25, -0.12, 0.85, -0.02, 40.0], [0.66, 0.16, 0.66, -0.06, 54.0]]
var vp: SubViewport; var m: Node3D; var sk: Skeleton3D; var cam: Camera3D; var f := 0
func _initialize() -> void:
	vp = SubViewport.new(); vp.size = Vector2i(1024, 1024); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.3, 0.35, 0.5); e.ambient_light_energy = 0.12
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.glow_enabled = true; e.glow_intensity = 0.5; we.environment = e; vp.add_child(we)
	m = (load("res://assets/monstro/monstro.glb") as PackedScene).instantiate(); vp.add_child(m)
	PM._tom(m, Color(0.8, 0.77, 0.72), 0.3)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	var cab := PM._preso(sk, "cabeca", "Cab")
	PM._olhos_brasa(sk, cab, PM.OLHOS_MAGRO, 0.011).albedo_color = Color(2.2, 0.2, 0.06)
	cam = Camera3D.new(); vp.add_child(cam); cam.current = true
	for l in [[Vector3(0.12, 1.45, 1.35), Color(1, 0.9, 0.75), 2.2, 1.1], [Vector3(-0.9, 2.2, 0.1), Color(0.8, 0.12, 0.08), 2.2, 1.0], [Vector3(0.9, 2.1, 0.2), Color(0.25, 0.4, 0.8), 0.9, 1.0]]:
		var o := OmniLight3D.new(); o.position = l[0]; o.light_color = l[1]; o.light_energy = l[2]; o.omni_range = l[3]; o.shadow_enabled = true; vp.add_child(o)
func _gira(osso: String, eixo: Vector3, ang: float) -> void:
	var i := sk.find_bone(osso); var b := sk.get_bone_global_rest(i).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion((b.inverse() * Basis(eixo, ang) * b).orthonormalized()))
func _process(_d: float) -> bool:
	f += 1
	var k := f / 20
	if k >= POSES.size(): quit(); return false
	var p: Array = POSES[k]
	if f % 20 == 1:
		_gira("mandibula", Vector3.RIGHT, p[0]); _gira("cabeca", Vector3.BACK, p[1])
		var alvo := Vector3(0.0, 1.8 + p[3], 0.45); cam.position = alvo + Vector3(0, -0.06, p[2]); cam.look_at(alvo); cam.fov = p[4]
	if f % 20 == 15:
		var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://assets/susto/rosto_%d.png" % (k + 1))
	return false
