extends SceneTree
# Lógica pura da noite: catálogo, diretor de medo (simulação de noites inteiras) e Observador.
const Catalogo = preload("res://scripts/noite_catalogo.gd")
const Diretor = preload("res://scripts/diretor_medo.gd")
const Obs = preload("res://scripts/observador_logica.gd")
var falhas := 0
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("FALHA: ", m)

func jogadores(calmo: bool, n: int = 2) -> Array:
	var r: Array = []
	for i in n:
		r.append({"id": i + 1, "vivo": true, "distancia_cacador": 999.0 if calmo else 8.0,
			"perseguido": not calmo, "escondido": false, "no_escuro": false, "sozinho": false})
	return r

# Simula uma noite de 18 min com tensão calma e devolve o diretor
func noite(semente: int, dif: int) -> Object:
	var d = Diretor.new()
	d.iniciar(semente, dif)
	var t := 0.0
	while t < 1080.0:
		d.atualizar(0.5, jogadores(true))
		t += 0.5
	return d

func _initialize() -> void:
	# --- Catálogo
	var a: Array = Catalogo.sortear_chamados(42, 12)
	var b: Array = Catalogo.sortear_chamados(42, 12)
	ok(a == b, "sorteio de chamados é determinístico")
	ok(a.size() == 12, "sorteia a quantidade pedida")
	for i in range(1, a.size()):
		ok(a[i] != a[i - 1], "não repete o mesmo chamado seguido (posição %d)" % i)
	var np: int = Catalogo.chamados_prontos().size()
	for i in np:
		ok(a.slice(0, np).has(Catalogo.chamados_prontos()[i]), "os %d primeiros usam todos os chamados" % np)
	ok(Catalogo.sortear_regra(5, 1) == "nao_correr", "no solo a regra 'nao_sozinho' não vale")
	var regras := {}
	for s in 40:
		regras[Catalogo.sortear_regra(s, 3)] = true
	ok(regras.size() == 2, "em grupo as duas regras aparecem")

	# --- Diretor: ritmo
	var d = noite(7, 1)
	var iguais := noite(7, 1)
	ok(d.registro == iguais.registro, "diretor é determinístico com a mesma semente")
	ok(d.registro.size() > 8, "uma noite tem eventos (%d)" % d.registro.size())
	ok(float(d.registro[0]["t"]) >= 60.0, "nada no primeiro minuto (primeiro em %.0f s)" % float(d.registro[0]["t"]))
	var grandes: Array = []
	var menores := 0
	for e in d.registro:
		if int(e["tamanho"]) == 2:
			grandes.append(float(e["t"]))
		else:
			menores += 1
	ok(grandes.size() >= 3 and grandes.size() <= 9, "grandes por noite entre 3 e 9 (%d)" % grandes.size())
	ok(menores > 6, "tem sustos pequenos entre os grandes (%d)" % menores)
	ok(d.registro.size() >= 14 and d.registro.size() <= 50, "ritmo: um evento a cada ~20-70 s (%d em 18 min)" % d.registro.size())
	for i in range(1, grandes.size()):
		ok(grandes[i] - grandes[i - 1] >= 149.0, "grandes espaçados >= 150 s (%.0f)" % (grandes[i] - grandes[i - 1]))
	ok(int(d.usados.get("apagao", 0)) <= 2, "apagão no máximo 2x")
	# Dificuldade: mais grandes no pesadelo (somando várias sementes)
	var soma_dif := [0, 0, 0]
	for s in 12:
		for dif in 3:
			for e in noite(100 + s, dif).registro:
				if int(e["tamanho"]) == 2:
					soma_dif[dif] += 1
	ok(soma_dif[0] < soma_dif[2], "pesadelo tem mais sustos grandes que casual (%s)" % str(soma_dif))

	# --- Diretor: respiro depois de muito tempo tenso
	var r = Diretor.new()
	r.iniciar(3, 1)
	var t := 0.0
	while t < 100.0:
		r.atualizar(0.5, jogadores(true)); t += 0.5
	var inicio_respiro := -1.0
	var eventos_no_respiro := 0
	var n_antes: int = r.registro.size()
	var tt := 0.0
	while tt < 90.0:
		var out: Array = r.atualizar(0.5, jogadores(false))
		if inicio_respiro < 0.0 and r.t_respiro > 0.0:
			inicio_respiro = tt
		if inicio_respiro >= 0.0 and tt - inicio_respiro < 19.0 and out.size() > 0:
			eventos_no_respiro += 1
		tt += 0.5
	ok(inicio_respiro > 0.0, "respiro começa depois de ficar muito tenso (em %.0f s)" % inicio_respiro)
	ok(eventos_no_respiro == 0, "nenhum susto durante o respiro")

	# --- Diretor: mortos não levam susto
	var m = Diretor.new()
	m.iniciar(9, 1)
	var js := jogadores(true, 2)
	js[0]["vivo"] = false
	t = 0.0
	while t < 600.0:
		m.atualizar(0.5, js); t += 0.5
	var errado := false
	for e in m.registro:
		if int(e["alvo"]) == 1:
			errado = true
	ok(m.registro.size() > 0 and not errado, "susto só vai para jogador vivo")

	# --- Observador: olhar direto -> some devagar -> sumiu
	var o = Obs.new()
	ok(not o.ativo(), "começa ausente")
	o.aparecer(1)
	var evs: Array = []
	var x := 0.0
	while x < 1.4:
		evs.append(o.atualizar(0.1, true, 8.0)); x += 0.1
	ok(evs.count("desvanecer") == 0, "olhou pouco: ainda encara")
	for i in 3:
		evs.append(o.atualizar(0.1, true, 8.0))
	ok(evs.count("desvanecer") == 1, "olhou 1,5 s: começa a sumir")
	var sumiu_em := 0.0
	var desv := false
	var tempo := 0.0
	var fim := ""
	while tempo < 6.0 and fim == "":
		fim = o.atualizar(0.1, true, 8.0); tempo += 0.1
	ok(fim == "sumiu" and tempo > 3.3 and tempo < 3.7, "some devagar (%.1f s) e só então avisa 'sumiu'" % tempo)
	ok(not o.ativo(), "depois de sumir fica ausente")
	# Ignorado
	o.aparecer(1)
	fim = ""
	tempo = 0.0
	while tempo < 40.0 and fim == "":
		fim = o.atualizar(0.1, false, 8.0); tempo += 0.1
	ok(fim == "ignorado" and tempo > 24.0 and tempo < 26.0, "ninguém notou: some em ~25 s (%s %.1f)" % [fim, tempo])
	# Piscar de olhar: olhar intermitente não conta tudo
	o.aparecer(1)
	var desvanecido := false
	for i in 40:
		var rr: String = o.atualizar(0.1, i % 2 == 0, 8.0)
		if rr == "desvanecer":
			desvanecido = true
	ok(not desvanecido, "olhar de relance não faz sumir")
	# Chegou perto demais
	o.aparecer(1)
	ok(o.atualizar(0.1, false, 1.5) == "desvanecer", "perto demais: começa a sumir")
	print("NOITE LÓGICA: ", "OK" if falhas == 0 else "%d falhas" % falhas)
	quit(falhas)
