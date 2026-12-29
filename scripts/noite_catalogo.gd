extends RefCounted

# ==============================================================================
# CATÁLOGO DA NOITE (Vigília): chamados, regras e eventos do diretor
# ==============================================================================
# Só dados e sorteio (sem nós), para dar para testar sem abrir o jogo.
# "pronto": true = a lógica já existe em noite.gd. Só os prontos entram no sorteio.

const CHAMADOS := {
	"velas": {
		"nome": "Acender as velas do velório",
		"grupo": "chamado_velas",
		"limite": 150.0,
		"dica": "As velas da capela se apagaram. Acenda as três na frente do caixão.",
		"pronto": true,
	},
	"rezar": {
		"nome": "Rezar no altar da cripta",
		"grupo": "chamado_altar",
		"limite": 150.0,
		"dica": "Desça ao porão e reze no altar da cripta. Fique parado e não olhe pra trás.",
		"pronto": true,
	},
	"agua": {
		"nome": "Levar a água do poço à cripta",
		"grupo": "chamado_poco",
		"limite": 170.0,
		"dica": "Pegue a água benta no poço do quintal e leve ao altar da cripta, no porão, sem correr.",
		"pronto": true,
	},
	"sino": {
		"nome": "Tocar a sineta do quintal",
		"grupo": "chamado_sino",
		"limite": 150.0,
		"dica": "Toque a sineta no fundo do quintal. O som vai longe: o padre vai ouvir.",
		"pronto": true,
	},
	"espelhos": {
		"nome": "Cobrir os espelhos do quarto",
		"grupo": "chamado_espelhos",
		"limite": 140.0,
		"dica": "Suba ao quarto e cubra os dois espelhos com o pano.",
		"pronto": true,
	},
	"fusiveis": {
		"nome": "Religar os fusíveis do porão",
		"grupo": "chamado_fusiveis",
		"limite": 160.0,
		"dica": "Desça ao porão e religue os três fusíveis na ordem certa. Errou, recomeça.",
		"pronto": true,
	},
	"radio": {
		"nome": "Desligar o rádio do quarto",
		"grupo": "chamado_radio",
		"limite": 130.0,
		"dica": "O rádio do quarto ligou sozinho. Desligue antes que algo responda.",
		"pronto": true,
	},
}

# Regras da noite (cartaz na entrada). "multi": só vale com 2+ jogadores.
const REGRAS := {
	"nao_correr": {"texto": "Não corra dentro da casa.", "multi": false, "pronta": true},
	"nao_sozinho": {"texto": "Nunca fique sozinho por muito tempo.", "multi": true, "pronta": true},
}

# Eventos do diretor de medo. tamanho: 0 menor, 1 médio, 2 grande.
# max: quantas vezes por noite (0 = sem limite). peso: chance relativa.
const EVENTOS := {
	"passos": {"tamanho": 0, "peso": 3.0, "max": 0},
	"rangido": {"tamanho": 0, "peso": 3.0, "max": 0},
	"sussurro": {"tamanho": 0, "peso": 2.0, "max": 0},
	"luz_piscar_local": {"tamanho": 0, "peso": 3.0, "max": 0},
	"pancada": {"tamanho": 1, "peso": 2.0, "max": 0},
	"vento": {"tamanho": 1, "peso": 1.5, "max": 0},
	"apagao": {"tamanho": 2, "peso": 1.0, "max": 2},
	"observador": {"tamanho": 2, "peso": 3.0, "max": 0},
}

static func chamados_prontos() -> Array:
	var r: Array = []
	for k in CHAMADOS:
		if CHAMADOS[k].get("pronto", false):
			r.append(k)
	r.sort()
	return r

# Sorteia qtd chamados sem repetir até usar todos os prontos (aí recomeça a fila).
static func sortear_chamados(semente: int, qtd: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var fila: Array = []
	var saida: Array = []
	while saida.size() < qtd:
		if fila.is_empty():
			fila = chamados_prontos()
			_embaralhar(fila, r)
			# não repete o mesmo seguido na virada da fila
			if not saida.is_empty() and fila.size() > 1 and fila[0] == saida[saida.size() - 1]:
				fila.append(fila.pop_front())
		saida.append(fila.pop_front())
	return saida

static func sortear_regra(semente: int, jogadores: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = semente + 777
	var ok: Array = []
	for k in REGRAS:
		var d: Dictionary = REGRAS[k]
		if d.get("pronta", false) and (jogadores >= 2 or not d.get("multi", false)):
			ok.append(k)
	ok.sort()
	return ok[r.randi() % ok.size()]

static func _embaralhar(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = r.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
