extends "res://scripts/lamp_post.gd"

# ==============================================================================
# POSTE DE ILUMINAÇÃO DEFEITUOSO (PISCA DE FORMA IRREGULAR O TEMPO TODO)
# ==============================================================================

@export var min_flicker_delay: float = 0.04
@export var max_flicker_delay: float = 0.32
@export var darkness_chance: float = 0.38

var _timer: Timer

func _ready() -> void:
	super._ready()
	# Timer filho: se o poste for liberado, o timer vai junto (sem await solto)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_piscar)
	add_child(_timer)
	_timer.start(randf_range(min_flicker_delay, max_flicker_delay))

func _piscar() -> void:
	# Alterna o estado com piscares curtos e falhas
	set_light_enabled(randf() > darkness_chance)
	_timer.start(randf_range(min_flicker_delay, max_flicker_delay))
