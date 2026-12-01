extends Node2D
class_name PlayerShip

signal destroyed

var speed: float = 510.0
var tilt: float = 0.0
var invulnerable: float = 0.0
var gesture_x: float = 0.5
var gesture_active: bool = false
var gesture_enabled: bool = false
var fire_requested: bool = false
var engine_phase: float = 0.0

func _process(delta: float) -> void:
    engine_phase += delta * 14.0
    if invulnerable > 0.0:
        invulnerable = maxf(0.0, invulnerable - delta)
    var direction := Input.get_axis("move_left", "move_right")
    if gesture_enabled and gesture_active:
        var target_x := lerpf(48.0, 1232.0, clampf(gesture_x, 0.0, 1.0))
        position.x = lerpf(position.x, target_x, 1.0 - exp(-delta * 9.0))
        direction = clampf((target_x - position.x) / 140.0, -1.0, 1.0)
    else:
        position.x += direction * speed * delta
    position.x = clampf(position.x, 42.0, 1238.0)
    tilt = lerpf(tilt, direction * 0.24, 1.0 - exp(-delta * 10.0))
    queue_redraw()

func _draw() -> void:
    if invulnerable > 0.0 and int(Time.get_ticks_msec() / 85) % 2 == 0:
        return
    var flame := 18.0 + sin(engine_phase) * 5.0
    draw_circle(Vector2(0, 4), 35, Color(0.03, 0.55, 1.0, 0.10))
    draw_colored_polygon(PackedVector2Array([
        Vector2(-12, 16), Vector2(-7, 16 + flame), Vector2(-1, 21),
        Vector2(3, 16 + flame * 0.82), Vector2(12, 16)
    ]), Color(0.05, 0.72, 1.0, 0.82))
    draw_colored_polygon(PackedVector2Array([
        Vector2(-5, 17), Vector2(-1, 17 + flame * 0.58), Vector2(4, 17)
    ]), Color(0.75, 0.98, 1.0, 0.95))
    draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE)
    # Scafo originale a strati: silhouette, pannelli e cabina.
    draw_colored_polygon(PackedVector2Array([
        Vector2(0,-37), Vector2(12,-10), Vector2(34,13), Vector2(11,10),
        Vector2(5,25), Vector2(-5,25), Vector2(-11,10), Vector2(-34,13), Vector2(-12,-10)
    ]), Color("#102b59"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(0,-34), Vector2(8,-7), Vector2(25,10), Vector2(7,8),
        Vector2(0,20), Vector2(-7,8), Vector2(-25,10), Vector2(-8,-7)
    ]), Color("#24c9ed"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(0,-28), Vector2(4,-5), Vector2(0,12), Vector2(-4,-5)
    ]), Color("#e6ffff"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(-22,8), Vector2(-11,1), Vector2(-8,12), Vector2(-18,15)
    ]), Color("#b83fe5"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(22,8), Vector2(11,1), Vector2(8,12), Vector2(18,15)
    ]), Color("#b83fe5"))
    draw_line(Vector2(-19,12), Vector2(-8,5), Color("#ff72d2"), 2.0)
    draw_line(Vector2(19,12), Vector2(8,5), Color("#ff72d2"), 2.0)
    draw_circle(Vector2(0,-8), 4.0, Color("#ffffff"))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
