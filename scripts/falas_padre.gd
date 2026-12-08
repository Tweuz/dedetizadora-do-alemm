extends RefCounted
# Falas do padre. %s vira o nome do jogador (vem da Steam / Identidade).
# Curtas, secas e pessoais: quem joga em call escuta o outro se arrepiar.

# Perto do jogador, sem estar caçando de verdade
const PERTO: Array[String] = [
	"Você está respirando, %s. Eu escuto cada vez.",
	"Seu medo tem gosto de cinza, %s.",
	"Eu já estive atrás de você, %s.",
	"Fica quieto, %s. Assim dói menos.",
	"Seu coração bate no meu ouvido, %s.",
	"Quem entra aqui fica, %s.",
	"Eu conheço o seu nome, %s. Ele me chamou.",
	"Chegou tão longe, %s... e ainda acha que está sozinho.",
	"Não vire, %s. Estou na sua sombra.",
	"Ouviu isso, %s? Fui eu.",
	"A igreja lembra de você, %s.",
	"Reza, %s. Ninguém vai ouvir.",
]

# Perdeu o jogador de vista (busca) e ele está por perto
const PROCURANDO: Array[String] = [
	"Eu vi você, %s. Eu sempre vejo.",
	"Onde você foi, %s? Só preciso de um segundo.",
	"Esconder é só esperar, %s. E eu espero bem.",
	"A madeira te denuncia, %s.",
	"Sai daí, %s. Eu não vou te machucar... muito.",
	"Quanto mais você segura o ar, mais alto ele grita, %s.",
	"Cada porta fechada eu abro, %s.",
	"Você deixou cheiro, %s. Eu sigo.",
]

# Começou a perseguição
const PERSEGUINDO: Array[String] = [
	"Corre, %s!",
	"Achei!",
	"Eu avisei, %s!",
	"Não adianta correr, %s!",
]

# Começo da perseguição (sempre uma destas, com o nome)
const VOU_PEGAR: Array[String] = [
	"Vou te pegar, %s.",
	"Vou te pegar, %s... eu sempre pego.",
	"Vou te pegar, %s!",
	"Corre, %s. Eu gosto quando corre. Vou te pegar.",
]

# Ele sabe (ou desconfia) que o jogador se escondeu num armário e debocha antes de abrir
const ESCONDERIJO: Array[String] = [
	"Nossa... onde será que o %s se escondeu?",
	"Não tem ninguém aqui, né, %s?",
	"Aqui dentro está tão quietinho, %s.",
	"Eu ouvi a madeira ranger, %s. Só a madeira, claro.",
	"Será que é aqui, %s? Ou será que é aqui?",
	"Eu espero, %s. Eu tenho a eternidade.",
]

# Ele fica de longe olhando enquanto o jogador mexe num puzzle (sussurro)
const OBSERVANDO: Array[String] = [
	"Continue, %s. Eu gosto de assistir.",
	"Quase lá, %s... quase.",
	"Isso, %s. Abre. Eu espero.",
	"Cada coisa que você mexe me chama, %s.",
	"Ele deixou isso pra você, %s. Ou pra mim.",
	"Não pare, %s. Estou aprendendo com você.",
	"Que mãos nervosas, %s.",
	"Olhe pra trás, %s. Só uma vez.",
]

# Primeira captura: ele agarra, joga na jaula e tranca
const CAPTURA_PEGOU: Array[String] = [
	"Minha, %s.",
	"Agora você fica, %s.",
	"Chega de correr, %s.",
	"Disseram que alguém viria. Era você, %s.",
	"Quietinho, %s. A jaula é fria, mas você se acostuma.",
]

# Segunda captura: deixa o jogador na jaula sem trancar (o cadeado já foi quebrado)
const CAPTURA_DEIXAR: Array[String] = [
	"Eu nem vou trancar, %s. Você não vai sair.",
	"A porta está aberta, %s. Tente. Eu quero ver.",
	"Fica aí, %s. Eu volto quando o escuro acabar.",
	"Pode esperar seus amigos, %s. Eu gosto de plateia.",
	"Dessa vez eu só encosto a porta, %s. O medo tranca melhor que ferro.",
]

# Voz gravada (IA, Kokoro; ver assets/LICENCAS.md): um arquivo por frase, SEM o nome do jogador
# (o nome fica só na legenda). audio/voz_padre/fala/<LISTA>_<NN>.ogg
const LISTAS := ["PERTO", "PROCURANDO", "PERSEGUINDO", "VOU_PEGAR", "ESCONDERIJO", "OBSERVANDO", "CAPTURA_PEGOU", "CAPTURA_DEIXAR"]

static func listas_todas() -> Dictionary:
	return {"PERTO": PERTO, "PROCURANDO": PROCURANDO, "PERSEGUINDO": PERSEGUINDO, "VOU_PEGAR": VOU_PEGAR,
		"ESCONDERIJO": ESCONDERIJO, "OBSERVANDO": OBSERVANDO, "CAPTURA_PEGOU": CAPTURA_PEGOU, "CAPTURA_DEIXAR": CAPTURA_DEIXAR}

# Caminho do áudio da frase de índice i dessa lista ("" se a lista não for conhecida)
static func caminho_audio(lista: Array[String], i: int) -> String:
	var todas: Dictionary = listas_todas()
	for k in todas:
		if todas[k] == lista:
			return "res://audio/voz_padre/fala/%s_%02d.ogg" % [k, i]
	return ""

static func escolher(lista: Array[String], nome: String) -> String:
	var f: String = lista[randi() % lista.size()]
	return f % nome if f.contains("%s") else f
