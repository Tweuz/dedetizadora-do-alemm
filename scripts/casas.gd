extends RefCounted
# As 3 casas (cripta, casa do coveiro, galpão) ficam LONGE da entrada e longe umas das outras.
# O cenário (cemiterio.tscn) e boa parte do código ainda usam as posições ANTIGAS; DESLOC é o quanto cada casa
# andou. O mapa_expansao._mover_casas() move os nós; o resto do código soma DESLOC às coordenadas antigas.
# Antigas: cripta (-18,-24), coveiro (-18,16), galpão (18,16). Novas: cripta (-32,-105), coveiro (-58,-11), galpão (59,-24).

const DESLOC := {
	"cripta": Vector3(-14, 0, -81),
	"coveiro": Vector3(-40, 0, -27),
	"galpao": Vector3(41, 0, -40),
}
# Retângulos antigos (x, z, largura, altura) que pertencem a cada casa (casa + arredores + poste)
const RETS := {
	"cripta": Rect2(-26, -30, 16, 13),
	"coveiro": Rect2(-26, 8, 16, 15),
	"galpao": Rect2(10, 8, 16, 15),
}

static func d(nome: String) -> Vector3:
	return DESLOC[nome]

# Retângulo NOVO (já deslocado) de cada casa, com folga
static func ret_novo(nome: String, folga: float = 0.0) -> Rect2:
	var r: Rect2 = RETS[nome]
	var dd: Vector3 = DESLOC[nome]
	return Rect2(r.position.x + dd.x - folga, r.position.y + dd.z - folga, r.size.x + 2.0 * folga, r.size.y + 2.0 * folga)
