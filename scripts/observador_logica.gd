extends RefCounted

# ==============================================================================
# OBSERVADOR (lógica pura): aparece parado, encara; se o jogador olha direto ele
# SOME DEVAGAR e só quando some por completo as luzes piscam.
# ==============================================================================
# atualizar() devolve "" ou um aviso para o Noite: "desvanecer", "sumiu", "ignorado".

enum Estado { AUSENTE, ENCARANDO, DESVANECENDO }

const OLHAR_PARA_SUMIR := 1.5     # segundos olhando direto
const DURACAO_FADE := 3.5         # some devagar
const IGNORADO_MAX := 25.0        # ninguém notou: some sozinho (e a tensão sobe)
const PERTO_MIN := 2.5            # chegou perto demais: começa a sumir

var estado: int = Estado.AUSENTE
var t_estado: float = 0.0
var t_olhado: float = 0.0
var alvo: int = 0
var visto_alguma_vez: bool = false

func aparecer(peer: int) -> void:
	estado = Estado.ENCARANDO
	t_estado = 0.0
	t_olhado = 0.0
	alvo = peer
	visto_alguma_vez = false

func ativo() -> bool:
	return estado != Estado.AUSENTE

func atualizar(delta: float, olhado: bool, distancia: float) -> String:
	if estado == Estado.AUSENTE:
		return ""
	t_estado += delta
	if estado == Estado.ENCARANDO:
		if olhado:
			t_olhado += delta
			visto_alguma_vez = true
		else:
			t_olhado = maxf(0.0, t_olhado - delta * 0.5)
		if t_olhado >= OLHAR_PARA_SUMIR or distancia < PERTO_MIN:
			estado = Estado.DESVANECENDO
			t_estado = 0.0
			return "desvanecer"
		if t_estado >= IGNORADO_MAX:
			estado = Estado.AUSENTE
			return "ignorado"
		return ""
	# DESVANECENDO
	if t_estado >= DURACAO_FADE:
		estado = Estado.AUSENTE
		return "sumiu"
	return ""
