# Ajouté par Navigx : fait balancer doucement les plantes et les arbres (un seul script pour tous).
class_name NavigxVent
extends Node

var _plantes: Array[Node3D] = []
var _depart: Array[Basis] = []
var _phase: Array[float] = []


func suivre(liste: Array[Node3D]) -> void:
	for t in liste:
		if is_instance_valid(t):
			_plantes.append(t)
			_depart.append(t.transform.basis)
			_phase.append(randf() * TAU)


func _process(_delta: float) -> void:
	var temps := Time.get_ticks_msec() / 1000.0
	for i in _plantes.size():
		var t := _plantes[i]
		if not is_instance_valid(t):
			continue
		var a := deg_to_rad(sin(temps * 1.3 + _phase[i]) * 1.6 + sin(temps * 2.9 + _phase[i] * 2.0) * 0.5)
		t.transform.basis = Basis.from_euler(Vector3(a, 0, a * 0.6)) * _depart[i]
