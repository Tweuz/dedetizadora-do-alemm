extends RefCounted
# Sons do padre (audio/voz_padre/). Lista explícita (preload) para funcionar no .exe.
# Fontes e licenças: assets/LICENCAS.md (seção "Voz do padre"). Montagem: tom mais grave, reverb e volume igualado.
# Uso: VozesPadre.sortear("sussurro") -> AudioStream; VozesPadre.lista("rosnado") -> Array.

const SONS := {
	"sussurro": [
		preload("res://audio/voz_padre/sussurro_01.ogg"),
		preload("res://audio/voz_padre/sussurro_02.ogg"),
		preload("res://audio/voz_padre/sussurro_03.ogg"),
		preload("res://audio/voz_padre/sussurro_04.ogg"),
		preload("res://audio/voz_padre/sussurro_05.ogg"),
		preload("res://audio/voz_padre/sussurro_06.ogg"),
		preload("res://audio/voz_padre/sussurro_07.ogg"),
		preload("res://audio/voz_padre/sussurro_08.ogg"),
	],
	"risada": [
		preload("res://audio/voz_padre/risada_01.ogg"),
		preload("res://audio/voz_padre/risada_02.ogg"),
		preload("res://audio/voz_padre/risada_03.ogg"),
		preload("res://audio/voz_padre/risada_04.ogg"),
	],
	"respiracao": [
		preload("res://audio/voz_padre/respiracao_01.ogg"),
		preload("res://audio/voz_padre/respiracao_02.ogg"),
		preload("res://audio/voz_padre/respiracao_03.ogg"),
		preload("res://audio/voz_padre/respiracao_04.ogg"),
	],
	"rosnado": [
		preload("res://audio/voz_padre/rosnado_01.ogg"),
		preload("res://audio/voz_padre/rosnado_02.ogg"),
		preload("res://audio/voz_padre/rosnado_03.ogg"),
		preload("res://audio/voz_padre/rosnado_04.ogg"),
		preload("res://audio/voz_padre/rosnado_05.ogg"),
	],
	"gemido": [
		preload("res://audio/voz_padre/gemido_01.ogg"),
		preload("res://audio/voz_padre/gemido_02.ogg"),
		preload("res://audio/voz_padre/gemido_03.ogg"),
		preload("res://audio/voz_padre/gemido_04.ogg"),
	],
	"grito_captura": [
		preload("res://audio/voz_padre/grito_captura_01.ogg"),
		preload("res://audio/voz_padre/grito_captura_02.ogg"),
		preload("res://audio/voz_padre/grito_captura_03.ogg"),
	],
	"grito_perseguicao": [
		preload("res://audio/voz_padre/grito_perseguicao_01.ogg"),
		preload("res://audio/voz_padre/grito_perseguicao_02.ogg"),
	],
	"passos": [
		preload("res://audio/voz_padre/passos_01.ogg"),
		preload("res://audio/voz_padre/passos_02.ogg"),
		preload("res://audio/voz_padre/passos_03.ogg"),
		preload("res://audio/voz_padre/passos_04.ogg"),
	],
}

static func lista(tipo: String) -> Array:
	return (SONS.get(tipo, []) as Array).duplicate()

static var _ultimo: Dictionary = {}

# Sorteia um som do tipo, sem repetir o último que tocou desse tipo
static func sortear(tipo: String) -> AudioStream:
	var l: Array = SONS.get(tipo, [])
	if l.is_empty():
		return null
	var i: int = randi() % l.size()
	if l.size() > 1 and i == int(_ultimo.get(tipo, -1)):
		i = (i + 1 + randi() % (l.size() - 1)) % l.size()
	_ultimo[tipo] = i
	return l[i]
