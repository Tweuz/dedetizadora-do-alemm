extends Node3D
# Fica no nó "Eyes" do ghost.tscn: troca as esferas vermelhas por olhos no estilo de
# scripts/olhos.gd (padre em pé e sentado). Depois que o ghost.gd monta a forma de bicho,
# troca também os dois pontinhos acesos dentro das órbitas dele. O ghost.gd continua
# mexendo só na posição.

const Olhos := preload("res://scripts/olhos.gd")
const COR := Color(1.0, 0.1, 0.04)

func _ready() -> void:
	for c in get_children():
		if c is MeshInstance3D:
			Olhos.enfeitar(c, COR, 0.036, 0.03)
	_olhos_do_bicho.call_deferred()

func _olhos_do_bicho() -> void:
	var g: Node = get_parent()
	while g != null and not g.is_in_group("ghost"):
		g = g.get_parent()
	if g == null:
		return
	var bicho: Node = g.find_child("FormaBicho", true, false)
	if bicho == null:
		return
	for mi in bicho.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m and m.emission_enabled and (mi as MeshInstance3D).mesh is SphereMesh:
			Olhos.enfeitar(mi, COR, 0.028, 0.0)
