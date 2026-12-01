extends Node2D
class_name EnemyShip

var kind: int = 0
var hp: int = 1
var points: int = 100
var hit_radius: float = 21.0
var glow: Color = Color.CYAN
var speed: float = 105.0
var phase: float = 0.0
var age: float = 0.0
var drift: float = 55.0
var shot_clock: float = 2.0
var is_boss: bool = false

func configure(type_id: int, difficulty: float, boss: bool = false) -> void:
    kind = type_id
    is_boss = boss
    phase = randf() * TAU
    if boss:
        hp = 32
        points = 2500
        hit_radius = 61.0
        speed = 34.0
        drift = 140.0
        glow = Color("#ff8b38")
        scale = Vector2(1.65, 1.65)
    else:
        match kind:
            0:
                hp = 1; points = 100; speed = 100.0 + difficulty * 0.22
                hit_radius = 20.0; glow = Color("#ff4fc8"); drift = 70.0
            1:
                hp = 2; points = 220; speed = 76.0 + difficulty * 0.17
                hit_radius = 27.0; glow = Color("#a36bff"); drift = 48.0
            _:
                hp = 3; points = 360; speed = 63.0 + difficulty * 0.13
                hit_radius = 31.0; glow = Color("#ff9d45"); drift = 35.0
    shot_clock = randf_range(1.6, 3.2)

func update_enemy(delta: float) -> bool:
    age += delta
    position.y += speed * delta
    position.x += sin(age * (1.7 if not is_boss else 0.85) + phase) * drift * delta
    if is_boss:
        position.y = minf(position.y, 155.0)
        position.x = clampf(position.x, 120.0, 1160.0)
    shot_clock -= delta
    queue_redraw()
    return shot_clock <= 0.0

func reset_shot_clock() -> void:
    shot_clock = randf_range(1.5, 2.7) if not is_boss else 0.9

func _draw() -> void:
    draw_circle(Vector2.ZERO, hit_radius + 10.0, Color(glow, 0.10))
    if is_boss:
        draw_colored_polygon(PackedVector2Array([
            Vector2(0,56), Vector2(66,22), Vector2(57,-31), Vector2(25,-48),
            Vector2(0,-31), Vector2(-25,-48), Vector2(-57,-31), Vector2(-66,22)
        ]), Color("#522b31"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(0,43), Vector2(50,14), Vector2(40,-25), Vector2(0,-38),
            Vector2(-40,-25), Vector2(-50,14)
        ]), glow)
        draw_circle(Vector2.ZERO, 13.0, Color("#fff1cc"))
        draw_line(Vector2(-52,18), Vector2(52,18), Color("#ffe4a3"), 3.0)
        return
    match kind:
        0:
            draw_colored_polygon(PackedVector2Array([
                Vector2(0,24), Vector2(25,-8), Vector2(11,-4), Vector2(0,-23),
                Vector2(-11,-4), Vector2(-25,-8)
            ]), Color("#76265f"))
            draw_colored_polygon(PackedVector2Array([
                Vector2(0,17), Vector2(17,-6), Vector2(0,-17), Vector2(-17,-6)
            ]), glow)
            draw_line(Vector2(-12,0), Vector2(12,0), Color.WHITE, 2.0)
        1:
            draw_colored_polygon(PackedVector2Array([
                Vector2(0,28), Vector2(31,4), Vector2(20,-19), Vector2(0,-12),
                Vector2(-20,-19), Vector2(-31,4)
            ]), Color("#38266f"))
            draw_colored_polygon(PackedVector2Array([
                Vector2(0,18), Vector2(22,2), Vector2(0,-20), Vector2(-22,2)
            ]), glow)
            draw_circle(Vector2.ZERO, 5.0, Color("#f5eaff"))
        _:
            draw_colored_polygon(PackedVector2Array([
                Vector2(0,30), Vector2(34,12), Vector2(27,-16), Vector2(10,-25),
                Vector2(0,-12), Vector2(-10,-25), Vector2(-27,-16), Vector2(-34,12)
            ]), Color("#653b22"))
            draw_colored_polygon(PackedVector2Array([
                Vector2(0,22), Vector2(25,7), Vector2(18,-12), Vector2(0,-18),
                Vector2(-18,-12), Vector2(-25,7)
            ]), glow)
            draw_circle(Vector2.ZERO, 7.0, Color("#fff0d6"))
