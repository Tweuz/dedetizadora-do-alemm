extends SceneTree
# Sons da interface (scripts/som_ui.gd): botões, slider (com intervalo e no volume novo),
# caixas (dois sons), abrir/fechar a pausa. Roda com --headless.
const SomUI = preload("res://scripts/som_ui.gd")
var main: Node
var menu: Node
var pausa: Node
var f := 0
var ok := 0
var falhas := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _checa(cond: bool, txt: String) -> void:
	if cond: ok += 1; print("OK   ", txt)
	else: falhas += 1; print("FALHA ", txt)
func _tocando() -> Array:
	var r := []
	var pasta := root.get_node_or_null("SomUI")
	if pasta:
		for p in pasta.get_children():
			if (p as AudioStreamPlayer).playing:
				r.append(str((p as AudioStreamPlayer).stream.resource_path).get_file())
	return r
func _parar() -> void:
	var pasta := root.get_node_or_null("SomUI")
	if pasta:
		for p in pasta.get_children(): (p as AudioStreamPlayer).stop()
func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		menu = root.find_child("Menu", true, false)
		for c in main.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("pausa.gd"): pausa = c
		_checa(root.get_node_or_null("SomUI") != null, "vozes de UI criadas")
		for nome in ["tic", "clique", "voltar", "marca", "desmarca", "slider", "pausa_abre", "pausa_fecha"]:
			for kit in ["a", "b"]:
				_checa(ResourceLoader.exists("res://audio/ui/ui_%s_%s.ogg" % [kit, nome]), "arquivo kit %s: %s" % [kit, nome])
		menu._fim_intro()
	if f == 6:
		menu._mostrar("config")
		SomUI.silenciar(0.0)
		_parar()
		var bs: Array = menu.find_children("*", "Button", true, false)
		var b: Button = null
		for x in bs:
			if x.text == "NOVA NOITE (VIGÍLIA) SOLO": b = x
		b.pressed.emit()
		_checa(_tocando().has("ui_%s_clique.ogg" % SomUI.KIT), "botão apertado = clique")
	if f == 8:
		SomUI.silenciar(0.0)
		_parar()
		var cbs: Array = menu.find_children("*", "CheckBox", true, false)
		var cb: CheckBox = cbs[0]
		cb.button_pressed = not cb.button_pressed
		var s1 := "marca" if cb.button_pressed else "desmarca"
		_checa(_tocando().has("ui_%s_%s.ogg" % [SomUI.KIT, s1]), "caixa: " + s1)
		_parar()
		cb.button_pressed = not cb.button_pressed
		var s2 := "marca" if cb.button_pressed else "desmarca"
		_checa(_tocando().has("ui_%s_%s.ogg" % [SomUI.KIT, s2]) and s1 != s2, "caixa: " + s2 + " (som diferente)")
		cb.button_pressed = not cb.button_pressed
		cb.button_pressed = not cb.button_pressed
	if f == 10:
		SomUI.silenciar(0.0)
		_parar()
		var sl: HSlider = menu.find_children("*", "HSlider", true, false)[0]   # Volume geral
		var antes: float = sl.value
		var n := 0
		for i in range(8):
			sl.value = 0.2 + i * 0.05
		for p in root.get_node("SomUI").get_children():
			if (p as AudioStreamPlayer).playing: n += 1
		_checa(n == 1, "slider: 8 passos no mesmo instante = 1 tique (intervalo mínimo), tocou %d" % n)
		_checa(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(maxf(sl.value * sl.value, 0.0001))), "volume já é o novo quando o tique toca")
		sl.value = antes
	if f == 12:
		main._on_host_requested("T", 1)
	if f == 70:
		_parar()
		pausa.abrir()
		_checa(_tocando().has("ui_%s_pausa_abre.ogg" % SomUI.KIT), "abrir pausa tem som")
		_parar()
		pausa.fechar()
		_checa(_tocando().has("ui_%s_pausa_fecha.ogg" % SomUI.KIT), "fechar pausa tem som")
		print("som_ui: ok=%d falhas=%d" % [ok, falhas])
		quit()
	return false
