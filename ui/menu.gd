extends Control

const Identidade = preload("res://scripts/identidade.gd")

# ==============================================================================
# MENU PRINCIPAL DE MULTIPLAYER
# ==============================================================================

# Sinais emitidos quando o usuário clica nos botões do menu
signal host_requested(player_name: String, dificuldade: int)
signal join_requested(ip: String, player_name: String)

# Referências aos elementos visuais da interface
@onready var name_line_edit: LineEdit = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/NameContainer/NameLineEdit
@onready var host_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/HostButton
@onready var join_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/JoinContainer/JoinButton
@onready var ip_line_edit: LineEdit = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/JoinContainer/IpLineEdit
@onready var status_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/StatusLabel

var dificuldade_opcoes: OptionButton = null

func _ready() -> void:
	# Campo de nome some: mostra só "Jogando como: <nome>"
	name_line_edit.visible = false
	var rot_nome := name_line_edit.get_parent().get_node_or_null("NameLabel") as Label
	if rot_nome:
		rot_nome.text = "Jogando como: " + Identidade.nome()
	# Seletor de dificuldade (vale pra partida de quem cria a sala)
	var caixa := host_button.get_parent()
	var rotulo := Label.new()
	rotulo.text = "Dificuldade (quem cria a sala escolhe):"
	rotulo.add_theme_font_size_override("font_size", 14)
	dificuldade_opcoes = OptionButton.new()
	dificuldade_opcoes.custom_minimum_size = Vector2(0, 34)
	dificuldade_opcoes.add_item("Casual - mais tranquilo, com dicas na tela", 0)
	dificuldade_opcoes.add_item("Médio - desafio normal, poucas dicas", 1)
	dificuldade_opcoes.add_item("Pesadelo - mais rápido e atento, sem dicas", 2)
	dificuldade_opcoes.select(1)
	var idx: int = host_button.get_index()
	caixa.add_child(rotulo)
	caixa.move_child(rotulo, idx)
	caixa.add_child(dificuldade_opcoes)
	caixa.move_child(dificuldade_opcoes, idx + 1)
	# Conecta os eventos de clique dos botões aos métodos deste script
	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	
	# Permite que o jogador pressione Enter no campo de texto para conectar diretamente
	ip_line_edit.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())

func get_player_name() -> String:
	# O nome não é digitado: vem da Steam (ou do usuário do computador, nos testes)
	return Identidade.nome()

func _on_host_pressed() -> void:
	var p_name = get_player_name()
	set_status("Iniciando servidor (Host)...")
	host_requested.emit(p_name, dificuldade_opcoes.get_selected_id() if dificuldade_opcoes else 1)

func _on_join_pressed() -> void:
	var ip: String = ip_line_edit.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	
	var p_name = get_player_name()
	set_status("Tentando conectar a " + ip + " como " + p_name + "...")
	join_requested.emit(ip, p_name)

# Atualiza a mensagem de status exibida para o usuário
func set_status(text: String) -> void:
	if status_label:
		status_label.text = text
