extends RefCounted
# Versão do jogo para mostrar no menu: "v0.1 - a1b2c3d".
# O hash vem de res://versao.txt, que o plugin addons/versao_export grava dentro do
# pacote na hora de exportar (o jogo não chama o git). Rodando pelo editor: "dev".

const ARQUIVO := "res://versao.txt"

static func texto() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", "0.1"))
	var hash_curto := "dev"
	if FileAccess.file_exists(ARQUIVO):
		var lido := FileAccess.get_file_as_string(ARQUIVO).strip_edges()
		if lido != "":
			hash_curto = lido
	return "v%s - %s" % [v, hash_curto]
