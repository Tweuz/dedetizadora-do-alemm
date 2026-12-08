extends SceneTree
const F = preload("res://scripts/falas_padre.gd")
func _initialize() -> void:
	var falta := 0
	var total := 0
	var todas: Dictionary = F.listas_todas()
	for k in todas:
		var l: Array[String] = todas[k]
		for i in l.size():
			total += 1
			var c: String = F.caminho_audio(l, i)
			if c == "" or load(c) == null:
				falta += 1
				print("FALHA sem áudio: ", k, " ", i)
	print("OK   %d falas, %d sem áudio" % [total, falta] if falta == 0 else "FALHA %d sem áudio" % falta)
	quit(falta)
