# Kit Navigx — script à poser sur un objet qui flotte (barque) : il monte, descend et roule avec la houle.
extends Node3D
# Fait danser doucement un objet posé sur l'eau (barque) : il monte et descend avec la houle et roule un peu.
var base := Vector3.ZERO
var rot0 := Vector3.ZERO
var t := 0.0
var phase := 0.0


func _ready() -> void:
	base = position
	rot0 = rotation
	phase = randf() * TAU


func _process(delta: float) -> void:
	if t == 0.0:
		_ready()   # le script peut être posé après l'entrée dans l'arbre
	t += delta
	position = base + Vector3(0, sin(t * 0.9 + phase) * 0.08, 0)
	rotation = rot0 + Vector3(sin(t * 0.7 + phase) * 0.035, 0, sin(t * 1.1 + phase * 0.5) * 0.05)
