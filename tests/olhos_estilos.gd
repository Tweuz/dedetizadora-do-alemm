extends SceneTree
# Monta um olho em cada estilo de scripts/olhos.gd e confere as peças (e que o pálido pisca).
const Olhos := preload("res://scripts/olhos.gd")
var ok := 0
var falhas := 0
var frames := 0
var palido: Node3D

func _checar(c: bool, msg: String) -> void:
	if c: ok += 1
	else: falhas += 1
	print(("OK   " if c else "FALHA ") + msg)

func _initialize() -> void:
	_checar(Olhos.ESTILO in ["vazio", "palido", "frio", "coruja", "fenda"], "ESTILO válido: " + Olhos.ESTILO)
	for e in ["vazio", "palido", "frio", "coruja", "fenda"]:
		Olhos.estilo = e
		var n := Olhos.criar(Color(1, 0.1, 0.05), 0.05)
		root.add_child(n)
		var pecas := n.find_children("*", "MeshInstance3D", true, false).size()
		_checar(pecas >= 2, "%s: %d peças" % [e, pecas])
		if e == "palido":
			palido = n.get_child(0)
	Olhos.estilo = Olhos.ESTILO

func _process(_d: float) -> bool:
	frames += 1
	if frames > 600:
		quit(1)
		return true
	if frames == 3:
		_checar(palido.is_inside_tree(), "pálido na árvore")
		_checar(get_processed_tweens().size() >= 1, "pálido tem tween de piscar")
		print("olhos_estilos: ok=%d falhas=%d" % [ok, falhas])
		quit(1 if falhas > 0 else 0)
	return false
