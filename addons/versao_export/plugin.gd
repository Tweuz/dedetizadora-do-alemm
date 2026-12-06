@tool
extends EditorPlugin
# Ao exportar, pergunta ao git o hash curto do commit e coloca em res://versao.txt
# dentro do .pck/.exe (scripts/versao.gd lê). O arquivo não fica no repositório.

var _exp: EditorExportPlugin

func _enter_tree() -> void:
	_exp = _Exportador.new()
	add_export_plugin(_exp)

func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null

class _Exportador extends EditorExportPlugin:
	func _get_name() -> String:
		return "VersaoExport"

	func _export_begin(_features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		var saida: Array = []
		var pasta := ProjectSettings.globalize_path("res://")
		var cod := OS.execute("git", ["-C", pasta, "rev-parse", "--short=7", "HEAD"], saida)
		var h := "semgit"
		if cod == 0 and saida.size() > 0 and str(saida[0]).strip_edges() != "":
			h = str(saida[0]).strip_edges()
		add_file("res://versao.txt", h.to_utf8_buffer(), false)
		print("[VERSAO] exportando com versao.txt = ", h)
