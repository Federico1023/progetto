extends Node2D

const PLAYER_SCENE_SCRIPT = preload("res://scripts/player.gd")
const ENEMY_SCENE_SCRIPT = preload("res://scripts/enemy.gd")
const BOLT_SCRIPT = preload("res://scripts/bullet.gd")
const W: float = 1280.0
const H: float = 720.0
const UDP_PORT: int = 4242

enum Screen { TITLE, HOWTO, SETTINGS, PLAYING, PAUSED, GAME_OVER, SCORES }
var screen: Screen = Screen.TITLE
var player: PlayerShip
var enemies: Array[EnemyShip] = []
var friendly_bolts: Array[EnergyBolt] = []
var hostile_bolts: Array[EnergyBolt] = []
var stars: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var scores: Array[Dictionary] = []
var score: int = 0
var lives: int = 3
var seconds_left: float = 90.0
var spawn_clock: float = 0.8
var fire_clock: float = 0.0
var combo: int = 0
var combo_clock: float = 0.0
var elapsed: float = 0.0
var shake: float = 0.0
var banner_text: String = ""
var banner_clock: float = 0.0
var selected_quality: int = 1
var gesture_requested: bool = false
var gesture_found: bool = false
var gesture_pinch: bool = false
var gesture_x: float = 0.5
var gesture_packets: int = 0
var gesture_rate: float = 0.0
var udp := PacketPeerUDP.new()
var udp_open: bool = false
var tracker_pid: int = -1
var diagnostics: bool = false
var boss_spawned: bool = false
var settings_music: bool = true
var nickname: String = "PILOTA"

func _ready() -> void:
	_setup_input()
	randomize()
	for i in range(150):
		stars.append({
			"p": Vector2(randf_range(0,W), randf_range(0,H)),
			"size": randf_range(0.7,2.1),
			"speed": randf_range(12.0,82.0),
			"alpha": randf_range(0.2,0.9),
			"phase": randf_range(0,TAU)
		})
	player = PLAYER_SCENE_SCRIPT.new()
	player.position = Vector2(W * 0.5, H - 92)
	add_child(player)
	player.visible = false
	_load_scores()
	var err := udp.bind(UDP_PORT, "127.0.0.1")
	udp_open = err == OK
	_banner("TECHLAB SOMASCHI  //  SYSTEM ONLINE", 2.5)

func _exit_tree() -> void:
	if tracker_pid != -1:
		OS.kill(tracker_pid)

func _setup_input() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("shoot", [KEY_SPACE])
	_add_key_action("ui_accept", [KEY_ENTER, KEY_KP_ENTER])
	_add_key_action("ui_cancel", [KEY_ESCAPE])
	_add_key_action("toggle_diagnostics", [KEY_F3])

func _add_key_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)

func _process(delta: float) -> void:
	elapsed += delta
	_update_stars(delta)
	_read_gesture_udp()
	if Input.is_action_just_pressed("toggle_diagnostics"):
		diagnostics = not diagnostics
	if banner_clock > 0.0:
		banner_clock = maxf(0.0, banner_clock - delta)
	shake = maxf(0.0, shake - delta * 22.0)
	if screen == Screen.PLAYING:
		_game_update(delta)
	queue_redraw()

func _update_stars(delta: float) -> void:
	for s in stars:
		s.p.y += s.speed * delta
		s.phase += delta
		if s.p.y > H + 3:
			s.p.y = -3
			s.p.x = randf_range(0,W)

func _read_gesture_udp() -> void:
	if not udp_open:
		return
	while udp.get_available_packet_count() > 0:
		var packet := udp.get_packet()
		var parsed = JSON.parse_string(packet.get_string_from_utf8())
		if parsed is Dictionary:
			gesture_found = bool(parsed.get("found", false))
			gesture_x = clampf(float(parsed.get("x", 0.5)), 0.0, 1.0)
			gesture_pinch = bool(parsed.get("pinch", false))
			gesture_packets += 1
			if gesture_requested and gesture_found:
				player.gesture_enabled = true
				player.gesture_active = true
				player.gesture_x = gesture_x
			else:
				player.gesture_active = false
			if gesture_requested and gesture_pinch and gesture_found:
				player.fire_requested = true
			else:
				player.fire_requested = false

func _game_update(delta: float) -> void:
	seconds_left -= delta
	spawn_clock -= delta
	fire_clock -= delta
	combo_clock -= delta
	if combo_clock <= 0:
		combo = 0
	if seconds_left <= 0:
		seconds_left = 0
		_finish_game()
		return
	if spawn_clock <= 0.0 and not boss_spawned:
		_spawn_enemy()
		spawn_clock = maxf(0.38, 1.05 - (90.0-seconds_left)*0.006) * randf_range(0.8,1.2)
	if seconds_left <= 55.0 and not boss_spawned:
		boss_spawned = true
		_spawn_boss()
	var firing := Input.is_action_pressed("shoot") or player.fire_requested
	if firing and fire_clock <= 0.0:
		_fire_player()
		fire_clock = 0.19
	_update_bolts(delta)
	_update_enemies(delta)
	_update_particles(delta)
	if player.invulnerable > 0:
		pass

func _spawn_enemy() -> void:
	var e: EnemyShip = ENEMY_SCENE_SCRIPT.new()
	e.configure(randi_range(0,2), 90.0-seconds_left)
	e.position = Vector2(randf_range(75,W-75), -48)
	add_child(e)
	enemies.append(e)

func _spawn_boss() -> void:
	var b: EnemyShip = ENEMY_SCENE_SCRIPT.new()
	b.configure(2, 0, true)
	b.position = Vector2(W*0.5, -90)
	add_child(b)
	enemies.append(b)
	_banner("WARNING  //  ELITE HOSTILE DETECTED", 3.0)

func _fire_player() -> void:
	var b: EnergyBolt = BOLT_SCRIPT.new()
	b.position = player.position + Vector2(0,-31)
	b.velocity = Vector2(0,-760)
	b.friendly = true
	add_child(b)
	friendly_bolts.append(b)
	_burst(b.position + Vector2(0,9), Color("#5cecff"), 3, 45.0)

func _fire_enemy(e: EnemyShip) -> void:
	var b: EnergyBolt = BOLT_SCRIPT.new()
	b.position = e.position + Vector2(0, e.hit_radius*0.55)
	b.velocity = Vector2(0, 260 if not e.is_boss else 330)
	b.friendly = false
	b.tint = Color("#ff6bb8")
	b.radius = 5.0
	add_child(b)
	hostile_bolts.append(b)

func _update_bolts(delta: float) -> void:
	for b in friendly_bolts.duplicate():
		if not is_instance_valid(b):
			friendly_bolts.erase(b); continue
		b.position += b.velocity * delta
		if b.position.y < -35:
			friendly_bolts.erase(b); b.queue_free(); continue
		for e in enemies.duplicate():
			if not is_instance_valid(e):
				enemies.erase(e); continue
			if b.position.distance_to(e.position) <= e.hit_radius + 9.0:
				e.hp -= 1
				friendly_bolts.erase(b); b.queue_free()
				_burst(b.position, Color("#7cf4ff"), 5, 80.0)
				if e.hp <= 0:
					score += e.points * (1 + mini(combo, 8))
					combo += 1
					combo_clock = 2.4
					_burst(e.position, e.glow, 24 if not e.is_boss else 75, 200.0)
					shake = 0.22 if not e.is_boss else 0.8
					if e.is_boss:
						_banner("ELITE DESTROYED  //  +2500", 3.0)
						boss_spawned = true
					enemies.erase(e)
					e.queue_free()
				break
	for b in hostile_bolts.duplicate():
		if not is_instance_valid(b):
			hostile_bolts.erase(b); continue
		b.position += b.velocity * delta
		if b.position.y > H+35:
			hostile_bolts.erase(b); b.queue_free()
		elif player.visible and player.invulnerable <= 0 and b.position.distance_to(player.position) < 23:
			hostile_bolts.erase(b); b.queue_free()
			_damage_player()

func _update_enemies(delta: float) -> void:
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			enemies.erase(e); continue
		if e.update_enemy(delta):
			e.reset_shot_clock()
			_fire_enemy(e)
		if e.position.y > H+65:
			enemies.erase(e); e.queue_free()
		elif player.visible and player.invulnerable <= 0 and e.position.distance_to(player.position) < e.hit_radius+22:
			enemies.erase(e); e.queue_free()
			_damage_player()

func _damage_player() -> void:
	lives -= 1
	player.invulnerable = 1.6
	shake = 0.48
	_burst(player.position, Color("#ff4f91"), 32, 230.0)
	player.position = Vector2(W*0.5, H-92)
	if lives <= 0:
		_finish_game()

func _burst(at: Vector2, color: Color, amount: int, force: float) -> void:
	var limit := 260 if selected_quality == 0 else (520 if selected_quality == 1 else 850)
	for i in range(amount):
		if particles.size() >= limit:
			break
		var angle := randf() * TAU
		var velocity := Vector2(cos(angle), sin(angle)) * randf_range(force*0.2, force)
		var life := randf_range(0.22,0.72)
		particles.append({"p":at,"v":velocity,"life":life,"max":life,"c":color,"r":randf_range(1.3,4.0)})

func _update_particles(delta: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.p += p.v * delta
		p.v *= 0.975
		if p.life <= 0:
			particles.remove_at(i)

func _finish_game() -> void:
	if screen == Screen.GAME_OVER:
		return
	screen = Screen.GAME_OVER
	player.visible = false
	_save_score()
	_banner("RUN COMPLETE", 2.0)

func _start_game() -> void:
	_clear_combat()
	score = 0
	lives = 3
	seconds_left = 90.0
	spawn_clock = 0.65
	fire_clock = 0.0
	combo = 0
	combo_clock = 0.0
	boss_spawned = false
	player.position = Vector2(W*0.5,H-92)
	player.visible = true
	player.invulnerable = 1.0
	screen = Screen.PLAYING
	_banner("3  •  2  •  1  •  GO!", 1.6)

func _clear_combat() -> void:
	for n in enemies + friendly_bolts + hostile_bolts:
		if is_instance_valid(n):
			n.queue_free()
	enemies.clear()
	friendly_bolts.clear()
	hostile_bolts.clear()
	particles.clear()

func _banner(text: String, duration: float) -> void:
	banner_text = text
	banner_clock = duration

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		match screen:
			Screen.TITLE: _start_game()
			Screen.HOWTO, Screen.SETTINGS, Screen.SCORES: screen = Screen.TITLE
			Screen.GAME_OVER: screen = Screen.TITLE
			Screen.PAUSED: screen = Screen.PLAYING
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H and (screen == Screen.TITLE or screen == Screen.PAUSED):
			screen = Screen.HOWTO
		elif event.keycode == KEY_O and (screen == Screen.TITLE or screen == Screen.PAUSED):
			screen = Screen.SETTINGS
		elif event.keycode == KEY_C and screen == Screen.TITLE:
			screen = Screen.SCORES
	if event.is_action_pressed("ui_cancel"):
		if screen == Screen.PLAYING:
			screen = Screen.PAUSED
		elif screen == Screen.PAUSED:
			screen = Screen.PLAYING
		elif screen != Screen.TITLE:
			screen = Screen.TITLE
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1 and screen == Screen.SETTINGS:
			selected_quality = 0
		elif event.keycode == KEY_2 and screen == Screen.SETTINGS:
			selected_quality = 1
		elif event.keycode == KEY_3 and screen == Screen.SETTINGS:
			selected_quality = 2
		elif event.keycode == KEY_G and screen == Screen.SETTINGS:
			gesture_requested = not gesture_requested
			player.gesture_enabled = gesture_requested
			if gesture_requested and tracker_pid == -1:
				var script_path := ProjectSettings.globalize_path("res://gesture/hand_tracker.py")
				tracker_pid = OS.create_process("python", [script_path, str(OS.get_process_id())])
			elif not gesture_requested and tracker_pid != -1:
				OS.kill(tracker_pid)
				tracker_pid = -1

func _load_scores() -> void:
	scores.clear()
	if FileAccess.file_exists("user://scores.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("user://scores.json"))
		if parsed is Array:
			for item in parsed:
				if item is Dictionary:
					scores.append(item)
	scores.sort_custom(func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))

func _save_score() -> void:
	scores.append({"name":nickname,"score":score,"date":Time.get_date_string_from_system()})
	scores.sort_custom(func(a,b): return int(a.get("score",0)) > int(b.get("score",0)))
	while scores.size() > 10:
		scores.pop_back()
	var f := FileAccess.open("user://scores.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(scores, "\t"))

func _draw() -> void:
	draw_rect(Rect2(0,0,W,H), Color("#060a1d"))
	_draw_space()
	var offset := Vector2(randf_range(-shake,shake)*12.0, randf_range(-shake,shake)*12.0)
	for p in particles:
		var alpha := clampf(float(p.life)/float(p.max),0.0,1.0)
		draw_circle(p.p+offset, float(p.r)*alpha, Color(p.c,alpha))
	match screen:
		Screen.TITLE: _draw_title()
		Screen.HOWTO: _draw_howto()
		Screen.SETTINGS: _draw_settings()
		Screen.PLAYING: _draw_hud()
		Screen.PAUSED: _draw_pause()
		Screen.GAME_OVER: _draw_game_over()
		Screen.SCORES: _draw_scores()
	if banner_clock > 0 and screen == Screen.PLAYING:
		draw_string(ThemeDB.fallback_font, Vector2(0,340), banner_text, HORIZONTAL_ALIGNMENT_CENTER, W, 24, Color(0.65,0.96,1.0, minf(1.0,banner_clock)))

func _draw_space() -> void:
	for i in range(8):
		var x := fposmod(i*193.0 + sin(elapsed*0.13+i)*65.0, W)
		var y := fposmod(i*131.0 + elapsed*(3.0+i*0.7), H)
		draw_circle(Vector2(x,y), 85.0 + (i%3)*22.0, Color(0.12,0.16,0.48,0.035))
	for s in stars:
		var twinkle := 0.65 + 0.35*sin(float(s.phase)*3.0)
		draw_circle(s.p, float(s.size), Color(0.52,0.82,1.0,float(s.alpha)*twinkle))
		if selected_quality > 0 and float(s.size) > 1.65:
			draw_line(s.p, s.p+Vector2(0,float(s.size)*3), Color(0.2,0.65,1.0,0.22), 1.0)
	draw_line(Vector2(24,22),Vector2(250,22),Color(0.1,0.75,1,0.32),2.0)
	draw_line(Vector2(W-250,22),Vector2(W-24,22),Color(0.1,0.75,1,0.32),2.0)

func _draw_title() -> void:
	_center_text("T E C H L A B   S O M A S C H I", 176, 16, Color("#54dfff"))
	_center_text("SPACE", 285, 76, Color("#e3fbff"))
	_center_text("GESTURES", 360, 72, Color("#2acdf4"))
	_center_text("NEXT GENERATION  //  ARCADE DEFENSE", 400, 17, Color("#bd70ff"))
	_center_text("INVIO  •  GIOCA", 510, 25, Color("#ffb34f"))
	_center_text("H  COME SI GIOCA     C  CLASSIFICA     O  IMPOSTAZIONI", 560, 16, Color("#91a9ce"))
	_center_text("A/D o FRECCE  •  SPAZIO PER SPARARE  •  ESC PAUSA", 610, 15, Color("#607da7"))
	_center_text("POWERED BY TECHLAB SOMASCHI", 665, 13, Color("#45618e"))

func _draw_hud() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(32,55), "SCORE", 0, 150, 14, Color("#54dfff"))
	draw_string(ThemeDB.fallback_font, Vector2(32,88), str(score).pad_zeros(7), 0, 220, 27, Color("#e6fbff"))
	draw_string(ThemeDB.fallback_font, Vector2(570,52), "TIME", 0, 140, 13, Color("#54dfff"))
	draw_string(ThemeDB.fallback_font, Vector2(570,88), str(ceili(seconds_left)).pad_zeros(2), 0, 140, 27, Color("#ffb34f"))
	draw_string(ThemeDB.fallback_font, Vector2(1080,55), "SHIELDS", 0, 150, 13, Color("#54dfff"))
	for i in range(lives):
		var x := 1090.0 + i*34.0
		draw_colored_polygon(PackedVector2Array([Vector2(x,70),Vector2(x+11,96),Vector2(x+22,70)]),Color("#39dfff"))
	if combo > 1:
		draw_string(ThemeDB.fallback_font, Vector2(32,120), "COMBO  x"+str(1+mini(combo,8)), 0, 190, 16, Color("#ff62c9"))
	var status := "HAND LINKED" if gesture_requested and gesture_found else ("HAND SEARCHING" if gesture_requested else "KEYBOARD MODE")
	var status_color := Color("#63f2bd") if gesture_requested and gesture_found else Color("#7994b8")
	draw_string(ThemeDB.fallback_font, Vector2(32,680), status, 0, 250, 13, status_color)
	draw_string(ThemeDB.fallback_font, Vector2(950,680), "SPACE: FIRE   •   ESC: PAUSE", 0, 300, 13, Color("#718bb0"))
	if diagnostics:
		draw_rect(Rect2(990,112,250,92),Color(0.02,0.04,0.1,0.86))
		draw_string(ThemeDB.fallback_font,Vector2(1005,137),"FPS: "+str(Engine.get_frames_per_second()),0,220,14,Color.WHITE)
		draw_string(ThemeDB.fallback_font,Vector2(1005,160),"UDP: "+("OK" if udp_open else "OFF"),0,220,14,Color.WHITE)
		draw_string(ThemeDB.fallback_font,Vector2(1005,183),"PACKETS: "+str(gesture_packets),0,220,14,Color.WHITE)

func _draw_howto() -> void:
	_panel_title("COME SI GIOCA")
	_center_text("MUOVI: A / D oppure FRECCE", 290, 24, Color("#a9eaff"))
	_center_text("SPARA: tieni premuto SPAZIO", 340, 24, Color("#a9eaff"))
	_center_text("WEBCAM: attiva G nelle impostazioni (pizzico pollice-indice per sparare)", 390, 18, Color("#c59aff"))
	_center_text("Hai 3 vite e 90 secondi. Elimina i nemici e fai combo!", 450, 19, Color("#ffbd67"))
	_center_text("INVIO PER TORNARE", 570, 20, Color("#ffffff"))

func _draw_settings() -> void:
	_panel_title("IMPOSTAZIONI")
	_center_text("QUALITA' GRAFICA", 270, 22, Color("#66ddff"))
	_center_text("1  BASSA       2  MEDIA       3  ALTA", 320, 22, Color("#ffffff"))
	_center_text("ATTUALE: "+["BASSA","MEDIA","ALTA"][selected_quality], 365, 18, Color("#ffbd67"))
	_center_text("G  WEBCAM: "+("ATTIVA" if gesture_requested else "DISATTIVA"), 425, 20, Color("#c69aff"))
	_center_text("Premi G per avviare o chiudere automaticamente il tracker webcam.", 470, 15, Color("#91a9ce"))
	_center_text("F3 DURANTE LA PARTITA: DIAGNOSTICA", 520, 17, Color("#91a9ce"))
	_center_text("INVIO PER TORNARE", 600, 20, Color("#ffffff"))

func _draw_pause() -> void:
	draw_rect(Rect2(0,0,W,H),Color(0.01,0.02,0.07,0.78))
	_center_text("PAUSA", 310, 48, Color("#60eaff"))
	_center_text("INVIO O ESC PER RIPRENDERE", 390, 22, Color.WHITE)
	_center_text("H: ISTRUZIONI    O: IMPOSTAZIONI", 440, 16, Color("#9ab1d5"))

func _draw_game_over() -> void:
	draw_rect(Rect2(0,0,W,H),Color(0.01,0.02,0.07,0.82))
	_center_text("MISSIONE TERMINATA", 270, 42, Color("#54dfff"))
	_center_text("PUNTEGGIO  "+str(score), 345, 30, Color("#ffb34f"))
	_center_text("RECORD PERSONALE  "+str(scores[0].get("score",0) if scores.size()>0 else 0), 395, 18, Color("#c69aff"))
	_center_text("INVIO PER TORNARE AL MENU", 485, 21, Color.WHITE)

func _draw_scores() -> void:
	_panel_title("CLASSIFICA  //  TOP 10")
	for i in range(mini(scores.size(),10)):
		var row: Dictionary = scores[i]
		var y := 260.0 + i*34.0
		draw_string(ThemeDB.fallback_font,Vector2(380,y),str(i+1).pad_zeros(2),0,70,19,Color("#55dfff"))
		draw_string(ThemeDB.fallback_font,Vector2(470,y),str(row.get("name","PILOTA")),0,250,19,Color("#eafaff"))
		draw_string(ThemeDB.fallback_font,Vector2(790,y),str(row.get("score",0)),0,160,19,Color("#ffb34f"))
	_center_text("INVIO PER TORNARE", 650, 18, Color.WHITE)

func _panel_title(text: String) -> void:
	_center_text("SPACE GESTURES", 170, 24, Color("#53ddff"))
	_center_text(text, 220, 30, Color("#e8faff"))

func _center_text(text: String, y: float, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0,y), text, HORIZONTAL_ALIGNMENT_CENTER, W, size, color)
