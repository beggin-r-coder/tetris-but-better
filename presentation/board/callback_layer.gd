class_name CallbackLayer
extends Node2D
## A drawing layer whose _draw is delegated to a Callable. Lets one controller
## own several canvas items (each with its own material) without subclassing.

var draw_callback: Callable


func _draw() -> void:
	if draw_callback.is_valid():
		draw_callback.call(self)
