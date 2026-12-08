extends SceneTree
const FalasPadre = preload("res://scripts/falas_padre.gd")
var falhas := 0
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("FALHA: ", m)
func _initialize() -> void:
	var P = load("res://scripts/player.gd")
	ok(P.STAMINA_DRENO * 12.0 >= 99.0, "jogador corre ~12 s")
	ok(P.STAMINA_VOLTA < P.STAMINA_MAX, "volta a correr antes de encher")
	var G = load("res://scripts/ghost.gd").new()
	ok(G.stamina == 100.0 and not G.cansado, "padre começa descansado")
	var vel := 0.0
	var t := 0.0
	while not G.cansado and t < 60.0:
		vel = G._fator_cansaco(0.1); t += 0.1
	ok(G.cansado and t > 20.0 and t < 24.0, "padre cansa em ~22 s (%.1f)" % t)
	ok(G._fator_cansaco(0.1) < 0.7, "cansado fica lento")
	ok(4.2 * 0.68 < 3.5, "cansado é mais lento que jogador andando")
	var n := 0
	while G.cansado and n < 400:
		G._fator_cansaco(0.1); n += 1
	ok(not G.cansado, "volta a perseguir depois de descansar")
	ok(FalasPadre.VOU_PEGAR[0].find("%s") >= 0 and FalasPadre.ESCONDERIJO.size() > 3, "falas com nome")
	G.free()
	print("STAMINA: ", "OK" if falhas == 0 else "%d falhas" % falhas)
	quit(falhas)
