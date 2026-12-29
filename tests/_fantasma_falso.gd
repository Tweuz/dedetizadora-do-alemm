extends Node3D
var barulhos := 0
func hear_noise(_pos: Vector3, _raio: float) -> void:
	barulhos += 1
func provoke(_a, _b) -> void:
	pass
