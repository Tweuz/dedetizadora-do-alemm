extends Node3D
# Fica no nó "Eyes" do ghost.tscn: troca as esferas vermelhas por olhos com
# fenda e halo (scripts/olhos.gd). O ghost.gd continua mexendo só na posição.

const Olhos := preload("res://scripts/olhos.gd")

func _ready() -> void:
	for c in get_children():
		if c is MeshInstance3D:
			Olhos.enfeitar(c, Color(1.0, 0.1, 0.04), 0.036, 0.03)
