extends Node
# Visual do item na mão e no inventário (só no jogador local).
# O player.gd monta um bloco colorido na mão e só texto no inventário; este nó
# troca o bloco pelo modelo do item (ItemModelos, o mesmo do chão) e põe um
# quadradinho com a cor do item em cada slot. Não muda nada da lógica.

const ItemModelos := preload("res://scripts/item_modelos.gd")

# Cor de cada item no inventário (a do chão/modelo). Itens fora da lista usam a cor salva.
const COR_SLOT := {
	"chave_cela": Color(0.85, 0.5, 0.1),
	"chave_subsolo": Color(0.15, 0.65, 0.8),
	"chave_cripta": Color(0.85, 0.8, 0.15),
	"pe_de_cabra": Color(0.56, 0.58, 0.63),
	"arma": Color(0.3, 0.3, 0.34),
	"bala": Color(0.85, 0.65, 0.2),
	"seringa": Color(0.4, 0.95, 0.5),
	"livro": Color(0.55, 0.25, 0.1),
	"extra": Color(0.5, 0.5, 0.5),
}

# Pose do modelo na mão (os modelos são feitos deitados no chão)
const ESCALA_MAO := 0.75
const GIRO_MAO := Vector3(deg_to_rad(65.0), deg_to_rad(105.0), deg_to_rad(0.0))
const POS_MAO := Vector3(-0.02, 0.06, 0.02)

var _p: Node = null
var _modelo: Node3D = null
var _modelo_id := ""
var _vbox: Node = null

func _ready() -> void:
	_p = get_parent()
	set_process(false)
	_iniciar.call_deferred()

func _iniciar() -> void:
	if not is_instance_valid(_p) or not _p.is_multiplayer_authority():
		return
	_vbox = _p.get("inventory_slots_vbox")
	if _vbox:
		_vbox.child_entered_tree.connect(func(_n): _decorar_slots.call_deferred())
	set_process(true)

func _process(_dt: float) -> void:
	var pivo: Node3D = _p.get("held_pivot")
	var bloco: MeshInstance3D = _p.get("held_mesh")
	if pivo == null or bloco == null:
		return
	bloco.visible = false
	var id := ""
	if pivo.visible:
		var inv: Array = _p.get("inventory")
		var i: int = _p.get("selected_slot_index")
		if i >= 0 and i < inv.size():
			id = str(inv[i].get("id", ""))
	if id == _modelo_id:
		return
	if is_instance_valid(_modelo):
		_modelo.queue_free()
	_modelo = null
	_modelo_id = id
	if id == "":
		return
	var inv2: Array = _p.get("inventory")
	var cor := _cor_do(inv2[_p.get("selected_slot_index")])
	_modelo = ItemModelos.construir(id, cor)
	_modelo.scale = Vector3.ONE * ESCALA_MAO
	_modelo.rotation = GIRO_MAO
	_modelo.position = POS_MAO
	_sem_sombra(_modelo)
	pivo.add_child(_modelo)

func _sem_sombra(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_sem_sombra(c)

func _cor_do(it: Dictionary) -> Color:
	var id := str(it.get("id", ""))
	if COR_SLOT.has(id):
		return COR_SLOT[id]
	if id.begins_with("pertence"):
		return Color(0.95, 0.8, 0.35)
	return it.get("color", Color(0.6, 0.6, 0.6))

# Um quadradinho colorido à esquerda de cada slot ocupado
func _decorar_slots() -> void:
	if not is_instance_valid(_vbox):
		return
	var inv: Array = _p.get("inventory")
	var i := 0
	for c in _vbox.get_children():
		if c.is_queued_for_deletion() or not (c is Label):
			continue
		if i < inv.size() and not c.has_node("Cor"):
			var q := ColorRect.new()
			q.name = "Cor"
			q.color = _cor_do(inv[i])
			q.size = Vector2(9, 9)
			q.position = Vector2(-14, 5)
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(q)
		i += 1
