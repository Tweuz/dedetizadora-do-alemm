extends RefCounted
# Falas do padre. %s vira o nome do jogador (vem da Steam / Identidade).
# Ficam curtas e secas de propósito: quem joga em call escuta o outro rir e se arrepiar.

# Perto do jogador, sem estar caçando de verdade
const PERTO: Array[String] = [
	"Sinto o cheiro de medo, %s.",
	"Seu coração está tão alto, %s...",
	"Eu estou aqui do lado, %s.",
	"Você respira alto demais, %s.",
	"Não adianta tremer, %s.",
	"Quase consigo te tocar, %s.",
	"Ninguém vem te ajudar, %s.",
	"Que cheiro bom de medo...",
	"Eu ouço você pensando, %s.",
	"Não olhe pra trás, %s.",
]

# Perdeu o jogador de vista (busca) e ele está por perto
const PROCURANDO: Array[String] = [
	"Eu sei que você está por aqui, %s.",
	"Apareça, %s...",
	"Você não some, %s. Só se esconde.",
	"Eu vi você, %s. Vou achar de novo.",
	"Pode se esconder, %s. Eu tenho tempo.",
	"Eu sinto você, %s. Está perto.",
	"Saia daí, %s. Prometo ser rápido.",
	"Cada segundo escondido é um a menos, %s.",
]

# Começou a perseguição
const PERSEGUINDO: Array[String] = [
	"Corra, %s.",
	"Achei você, %s!",
	"Não adianta, %s!",
	"Isso, %s. Corra mais.",
]

static func escolher(lista: Array[String], nome: String) -> String:
	var f: String = lista[randi() % lista.size()]
	return f % nome if f.contains("%s") else f
