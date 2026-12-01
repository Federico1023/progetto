extends Node2D
class_name EnergyBolt

var velocity: Vector2 = Vector2(0, -720)
var friendly: bool = true
var radius: float = 6.0
var tint: Color = Color("#5cecff")

func _draw() -> void:
    draw_circle(Vector2.ZERO, radius + 5.0, Color(tint, 0.15))
    draw_line(Vector2(0, 10), Vector2(0, -13), Color(0.88, 1.0, 1.0), 4.0)
    draw_line(Vector2(0, 8), Vector2(0, -11), tint, 2.0)
