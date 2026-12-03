class_name DrawProxy
extends Node2D
## Runs a Callable inside _draw (used to bake the level / parallax art into SubViewports once).

var fn: Callable

func _draw() -> void:
	if fn.is_valid(): fn.call(self)
