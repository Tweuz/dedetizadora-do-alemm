extends SceneTree
func _initialize() -> void:
	var H = load("res://scripts/historia.gd")
	var h = H.new()
	var falhas := 0
	for sem in range(100000, 100300):
		var r := RandomNumberGenerator.new(); r.seed = sem
		var m: Dictionary = h._sortear_notas(r)
		var vistos := {}
		for k in m: 
			if vistos.has(m[k]): falhas += 1
			vistos[m[k]] = k
		var kv = vistos.get("n_h_velas", "")
		if kv == "" or not String(kv).begins_with("s_cima_"): falhas += 1; print("velas fora: ", sem, " ", kv)
		for n in ["n_h_cofre_1","n_h_caixa_1"]:
			if not String(vistos.get(n,"")).begins_with("s_sub_"): falhas += 1; print(n, " fora ", sem)
		for n in ["n_h_cofre_0","n_h_caixa_0","n_h_retratos","n_h_alavancas"]:
			if not vistos.has(n): falhas += 1
	print("falhas=", falhas, " exemplo=", h._sortear_notas(RandomNumberGenerator.new()))
	quit()
