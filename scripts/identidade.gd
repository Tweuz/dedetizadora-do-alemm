extends RefCounted

# ==============================================================================
# NOME DO JOGADOR
# ==============================================================================
# Hoje: se o plugin GodotSteam estiver instalado e a Steam aberta, usa o nome da
# Steam (persona). Senão, usa o nome de usuário do computador (bom para testes).
# Quando o jogo for para a Steam, basta instalar o GodotSteam: nada aqui muda.

static func nome() -> String:
	var n: String = ""
	if Engine.has_singleton("Steam"):
		var steam: Object = Engine.get_singleton("Steam")
		if steam and steam.has_method("getPersonaName"):
			n = str(steam.call("getPersonaName"))
	if n.strip_edges().is_empty():
		n = OS.get_environment("USERNAME")
	if n.strip_edges().is_empty():
		n = OS.get_environment("USER")
	n = n.strip_edges()
	if n.is_empty():
		n = "Jogador"
	return n.substr(0, 20)
