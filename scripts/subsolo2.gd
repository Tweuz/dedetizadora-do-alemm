extends RefCounted
# 2º SUBSOLO (nível y -7). Entrada: escada que desce da sala do pentagrama (parede norte, x 24..26).
# Salas: A (casa de força, fusíveis) no centro, B (oeste), C (leste), D (norte, com o cofre do fundo).
# Geometria em mapa_expansao._subsolo_fundo(); objetos dos puzzles em puzzles_mundo._construir_subsolo_fundo().

const Y := -7.0                 # topo do piso
const Y_TOPO := -3.5            # piso do subsolo 1
const RAMPA_X0 := 24.0
const RAMPA_X1 := 26.0
const RAMPA_Z_TOPO := -38.0
const RAMPA_Z_FIM := -47.5

# Salas (x, z, largura, profundidade) — área interna do piso
const SALA_A := Rect2(14.0, -58.0, 22.0, 10.0)   # x 14..36, z -58..-48 (Rect2: posição, tamanho)
const SALA_B := Rect2(1.0, -64.0, 12.5, 16.0)    # x 1..13.5, z -64..-48
const SALA_C := Rect2(36.5, -64.0, 13.0, 16.0)   # x 36.5..49.5, z -64..-48
const SALA_D := Rect2(16.0, -78.0, 18.0, 19.5)   # x 16..34, z -78..-58.5

# Fusíveis (5 interruptores no painel da parede norte da sala A)
static func fus_pos(i: int) -> Vector3:
	return Vector3(28.6 + 1.1 * float(i), -5.9, -57.7)

const PORTA_COFRE_POS := Vector3(25.0, -5.6, -72.25)   # porta que sobe (cela do fundo da sala D)
const PERTENCE_POS := Vector3(25.0, -6.55, -75.5)
# Pontos por onde o padre patrulha lá embaixo
const PATRULHA: Array[Vector3] = [Vector3(25, -7, -53), Vector3(7, -7, -56), Vector3(43, -7, -56), Vector3(25, -7, -66)]

# Centro (x, z) das salas, para os testes
static func centros() -> Array[Vector3]:
	return [Vector3(25, Y, -53), Vector3(7, Y, -56), Vector3(43, Y, -56), Vector3(25, Y, -68)]
