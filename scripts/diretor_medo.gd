extends RefCounted

# ==============================================================================
# DIRETOR DE MEDO (só o servidor usa)
# ==============================================================================
# Mede a tensão de cada jogador e decide QUANDO soltar um susto, para o ritmo ficar:
# silêncio -> clima -> susto -> respiro. Não toca em nós: recebe dados dos jogadores
# e devolve decisões. Assim dá para simular uma noite inteira em teste.
#
# Cada jogador chega como Dictionary:
#   id (int), vivo (bool), distancia_cacador (float, 999 se não existe), perseguido (bool),
#   escondido (bool), no_escuro (bool), sozinho (bool)

const Catalogo := preload("res://scripts/noite_catalogo.gd")

const PRIMEIRO_MINUTO := 60.0          # nada acontece no começo
const TENSAO_ALTA := 70.0
const ALTO_MAX := 25.0                 # tempo seguido muito tenso antes de forçar um respiro
const RESPIRO := 20.0
const INTERVALO_GRANDE := [180.0, 150.0, 110.0]   # por dificuldade (casual, médio, pesadelo)
const COOLDOWN_OBSERVADOR := 75.0

var rng := RandomNumberGenerator.new()
var dificuldade: int = 1
var t_total: float = 0.0
var t_desde_grande: float = 0.0
var t_evento: float = 12.0
var t_respiro: float = 0.0
var t_alto: float = 0.0
var t_obs: float = 999.0
var tensao: Dictionary = {}            # id -> 0..100
var usados: Dictionary = {}            # evento -> vezes
var registro: Array = []               # [{t, id, tamanho, alvo}] para teste e relatório
var observador_ocupado: bool = false   # o Noite avisa se já tem um Observador na casa

func iniciar(semente: int, dif: int) -> void:
	rng.seed = semente + 31337
	dificuldade = clampi(dif, 0, 2)
	t_total = 0.0
	t_desde_grande = 60.0     # o primeiro grande pode vir um pouco antes do intervalo cheio
	t_evento = rng.randf_range(10.0, 16.0)
	t_respiro = 0.0
	t_alto = 0.0
	t_obs = 999.0
	tensao.clear()
	usados.clear()
	registro.clear()

func tensao_de(id: int) -> float:
	return float(tensao.get(id, 0.0))

func tensao_maxima() -> float:
	var m := 0.0
	for k in tensao:
		m = maxf(m, float(tensao[k]))
	return m

# Alvo da tensão (0..100) de um jogador agora
func _alvo_tensao(j: Dictionary) -> float:
	var t := 8.0
	var d: float = float(j.get("distancia_cacador", 999.0))
	if d < 12.0:
		t += 45.0
	elif d < 25.0:
		t += 25.0
	elif d < 40.0:
		t += 10.0
	if j.get("perseguido", false):
		t += 40.0
	if j.get("escondido", false):
		t += 10.0
	if j.get("no_escuro", false):
		t += 12.0
	if j.get("sozinho", false):
		t += 8.0
	return clampf(t, 0.0, 100.0)

func atualizar(delta: float, jogadores: Array) -> Array:
	t_total += delta
	t_desde_grande += delta
	t_obs += delta
	t_respiro = maxf(0.0, t_respiro - delta)
	# Tensão: sobe rápido, desce devagar
	var vivos: Array = []
	for j in jogadores:
		if not j.get("vivo", true):
			continue
		vivos.append(j)
		var id: int = int(j.get("id", 0))
		var atual: float = tensao_de(id)
		var alvo: float = _alvo_tensao(j)
		var taxa: float = 0.35 if alvo > atual else 0.12
		tensao[id] = clampf(atual + (alvo - atual) * minf(1.0, delta * taxa), 0.0, 100.0)
	if vivos.is_empty():
		return []
	# Muito tempo tenso demais: respiro (pausa de sustos)
	if tensao_maxima() > TENSAO_ALTA:
		t_alto += delta
	else:
		t_alto = maxf(0.0, t_alto - delta * 2.0)
	if t_alto > ALTO_MAX:
		t_respiro = RESPIRO
		t_alto = 0.0
	if t_total < PRIMEIRO_MINUTO or t_respiro > 0.0:
		return []
	t_evento -= delta
	if t_evento > 0.0:
		return []
	# Hora de um evento
	var alvo_j: Dictionary = _escolher_alvo(vivos)
	var id_alvo: int = int(alvo_j.get("id", 0))
	var intervalo: float = INTERVALO_GRANDE[dificuldade]
	var grande_ok: bool = t_desde_grande >= intervalo and tensao_de(id_alvo) < 55.0
	var ev: String = _escolher_evento(grande_ok)
	if ev == "":
		t_evento = 4.0
		return []
	var tam: int = int(Catalogo.EVENTOS[ev]["tamanho"])
	usados[ev] = int(usados.get(ev, 0)) + 1
	if tam == 2:
		t_desde_grande = 0.0
		if ev == "observador":
			t_obs = 0.0
	# Depois de um susto, silêncio proporcional (maior o susto, maior a pausa)
	var base: float = [22.0, 36.0, 55.0][tam]
	t_evento = base * rng.randf_range(0.8, 1.4) * [1.3, 1.0, 0.75][dificuldade]
	if rng.randf() < 0.2:
		t_evento *= 2.0      # silêncio longo de vez em quando (é o que faz esperar o pior)
	registro.append({"t": t_total, "id": ev, "tamanho": tam, "alvo": id_alvo})
	return [{"id": ev, "alvo": id_alvo, "tamanho": tam}]

func _escolher_alvo(vivos: Array) -> Dictionary:
	# Quem está mais calmo leva o susto (quem já está em perigo não precisa de mais)
	var pesos: Array = []
	var soma := 0.0
	for j in vivos:
		var w: float = 10.0 + maxf(0.0, 90.0 - tensao_de(int(j.get("id", 0))))
		pesos.append(w)
		soma += w
	var x: float = rng.randf() * soma
	for i in vivos.size():
		x -= float(pesos[i])
		if x <= 0.0:
			return vivos[i]
	return vivos[vivos.size() - 1]

func _escolher_evento(grande_ok: bool) -> String:
	var opcoes: Array = []
	var soma := 0.0
	for k in Catalogo.EVENTOS:
		var d: Dictionary = Catalogo.EVENTOS[k]
		if int(d["tamanho"]) == 2 and not grande_ok:
			continue
		var mx: int = int(d["max"])
		if mx > 0 and int(usados.get(k, 0)) >= mx:
			continue
		if k == "observador" and (observador_ocupado or t_obs < COOLDOWN_OBSERVADOR):
			continue
		opcoes.append(k)
		soma += float(d["peso"])
	if opcoes.is_empty():
		return ""
	var x: float = rng.randf() * soma
	for k in opcoes:
		x -= float(Catalogo.EVENTOS[k]["peso"])
		if x <= 0.0:
			return k
	return opcoes[opcoes.size() - 1]
