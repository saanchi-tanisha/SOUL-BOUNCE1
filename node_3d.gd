extends Node2D

const W := 1152.0
const H := 648.0
const BASE_PAD := 110.0
const R := 10.0
const START_YEARS := 60
const START_PATIENCE := 5
const PLAYER_X := 60.0
const DEATH_X := W - 60.0
const MAX_SPEED := 1500.0
const JUICE_NEEDED := 5
const HITS_PER_LEVEL := 6
const MAX_LEVEL := 12
const SPACE_ALT := 500.0
const MIX := 16000

enum State { TITLE, PLAY, OVER }
var state := State.TITLE

var ball := Vector2(W / 2, H / 2)
var vel := Vector2.ZERO
var player_y := H / 2
var mouse_y := H / 2
var death_y := H / 2
var death_err := 0.0
var years := START_YEARS
var patience := START_PATIENCE
var hitstop := 0.0
var shake := 0.0
var flash := 0.0
var t := 0.0
var mood := "smug"
var mood_timer := 0.0
var curse := ""
var empowered := false
var trail: Array[Vector2] = []
var breath_window := 0.0
var breath_cd := 0.0
var serve_timer := 0.0
var over_delay := 0.0
var won := false
var rally := 0
var best_rally := 0

var particles: Array = []
var rings: Array = []
var popups: Array = []
var punch := 0.0
var juice_ready := false
var juice_time := 0.0
var juice_streak := 0
var banner := ""
var banner_t := 0.0

var level := 1
var hits_total := 0
var alt := 0.0
var warp := 0.0
var scroll := 0.0
var stars: Array = []

var font: Font
var textures := {}
var sfx := {}
var music: AudioStreamPlayer


# ---------------------------------------------------------------- setup

func _ready() -> void:
	font = ThemeDB.fallback_font
	if ResourceLoader.exists("res://art/font.ttf"):
		font = load("res://art/font.ttf")
	for m in ["smug", "sweat", "angry"]:
		var path := "res://art/death_%s.png" % m
		if ResourceLoader.exists(path):
			textures[m] = load(path)
	for i in 110:
		stars.append({"x": randf() * W, "y": randf() * H, "d": randf_range(0.2, 1.0)})
	_setup_audio()


func _setup_audio() -> void:
	var gen := {
		"hit": _wav(_tone(320.0, 110.0, 0.09, 0, 0.5)),
		"miss": _wav(_tone(420.0, 70.0, 0.3, 0, 0.5)),
		"laugh": _wav(_laugh()),
		"breath": _wav(_tone(180.0, 1000.0, 0.35, 0, 0.45)),
		"win": _wav(_arp([523.0, 659.0, 784.0, 1047.0], 0.09)),
		"lose": _wav(_cat([_tone(300.0, 60.0, 0.5, 0, 0.5), _tone(200.0, 40.0, 0.6, 2, 0.4)])),
		"juice": _wav(_tone(300.0, 1300.0, 0.4, 1, 0.5)),
		"levelup": _wav(_arp([392.0, 523.0, 659.0, 784.0], 0.07)),
	}
	for n in gen:
		sfx[n] = _make_player(n, gen[n])
	music = _make_player("music", _make_music())
	music.volume_db = -10.0
	music.finished.connect(music.play)


func _make_player(n: String, fallback: AudioStream = null) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.stream = fallback
	for ext in ["wav", "ogg", "mp3"]:
		var path := "res://audio/%s.%s" % [n, ext]
		if ResourceLoader.exists(path):
			p.stream = load(path)
			break
	return p


func play(n: String) -> void:
	if sfx.has(n) and sfx[n].stream:
		sfx[n].play()


# ---------------------------------------------------------------- audio synth

func _wav(data: PackedFloat32Array, looped := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clamp(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX
	w.stereo = false
	w.data = bytes
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size()
	return w


func _tone(f0: float, f1: float, dur: float, kind := 0, vol := 0.5) -> PackedFloat32Array:
	var n := int(dur * MIX)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var k: float = float(i) / n
		var f: float = lerp(f0, f1, k)
		phase += f / MIX
		var s: float
		match kind:
			0:
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			1:
				s = sin(phase * TAU)
			_:
				s = randf() * 2.0 - 1.0
		out[i] = s * vol * (1.0 - k)
	return out


func _silence(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * MIX))
	return out


func _cat(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts:
		out.append_array(p)
	return out


func _arp(freqs: Array, dur: float) -> PackedFloat32Array:
	var parts: Array = []
	for f in freqs:
		parts.append(_tone(f, f, dur, 0, 0.35))
	return _cat(parts)


func _laugh() -> PackedFloat32Array:
	var parts: Array = []
	for i in 4:
		parts.append(_tone(300.0 - i * 25.0, 220.0 - i * 25.0, 0.09, 0, 0.4))
		parts.append(_silence(0.05))
	return _cat(parts)


func _make_music() -> AudioStreamWAV:
	var bpm := 128.0
	var step_len: float = 60.0 / bpm / 2.0
	var step_n := int(step_len * MIX)
	var bass := [110.0, 87.3, 130.8, 98.0]
	var chords := [[220.0, 261.6, 329.6], [174.6, 220.0, 261.6], [261.6, 329.6, 392.0], [196.0, 246.9, 293.7]]
	var arp_pat := [0, 1, 2, 1, 2, 1, 0, 1]
	var data := PackedFloat32Array()
	data.resize(step_n * 32)
	for st in 32:
		var bar: int = floori(st / 8.0)
		var beat: int = st % 8
		var bf: float = bass[bar]
		var af: float = chords[bar][arp_pat[beat]] * 2.0
		for i in step_n:
			var tt: float = float(i) / MIX
			var ta: float = float(st * step_n + i) / MIX
			var k: float = float(i) / step_n
			var s := 0.0
			s += (0.18 if fmod(bf * ta, 1.0) < 0.5 else -0.18) * (1.0 - k * 0.5)
			s += (0.1 if fmod(af * ta, 1.0) < 0.25 else -0.1) * (1.0 - k)
			if beat % 4 == 0:
				s += sin(TAU * (50.0 + 90.0 * exp(-tt * 30.0)) * tt) * 0.5 * exp(-tt * 9.0)
			if beat % 2 == 1:
				s += (randf() * 2.0 - 1.0) * 0.07 * exp(-tt * 50.0)
			data[st * step_n + i] = s
	return _wav(data, true)


# ---------------------------------------------------------------- game flow

func pad_h() -> float:
	# your paddle shrinks as you age
	return lerp(50.0, BASE_PAD, clamp(float(years) / START_YEARS, 0.0, 1.0))


func max_speed() -> float:
	return MAX_SPEED + level * 50.0


func _start_game() -> void:
	state = State.PLAY
	years = START_YEARS
	patience = START_PATIENCE
	rally = 0
	best_rally = 0
	mood = "smug"
	flash = 0.0
	breath_window = 0.0
	breath_cd = 0.0
	juice_ready = false
	juice_time = 0.0
	juice_streak = 0
	level = 1
	hits_total = 0
	alt = 0.0
	warp = 0.0
	particles.clear()
	rings.clear()
	popups.clear()
	music.pitch_scale = 1.0
	_serve()
	if music.stream and not music.playing:
		music.play()


func _serve() -> void:
	ball = Vector2(W / 2, H / 2)
	vel = Vector2.ZERO
	serve_timer = 0.9
	curse = ""
	empowered = false
	trail.clear()
	death_err = randf_range(-45.0, 45.0)


func _end(win: bool) -> void:
	juice_time = 0.0
	state = State.OVER
	won = win
	over_delay = 0.7
	vel = Vector2.ZERO
	flash = 1.0
	shake = 20.0
	mood = "angry" if win else "smug"
	mood_timer = 999.0
	play("win" if win else "lose")


func _check_level() -> void:
	var nl: int = mini(1 + floori(hits_total / float(HITS_PER_LEVEL)), MAX_LEVEL)
	if nl <= level:
		return
	level = nl
	warp = 1.0
	alt += 40.0
	years = mini(years + 2, START_YEARS)
	music.pitch_scale = 1.0 + (level - 1) * 0.025
	shake = 18.0
	punch = 0.1
	flash = 0.6
	hitstop = 0.08
	burst(Vector2(W / 2, H / 2), 70, Color("7fd8ff"), 900.0, 1.0)
	ring(Vector2(W / 2, H / 2), Color("7fd8ff"), 700.0)
	show_banner("LEVEL %d: FASTER!" % level)
	pop("+2 YEARS", Vector2(PLAYER_X + 40, player_y - 70), Color("39ff88"), 40)
	play("levelup")


func _default_mood() -> String:
	return "sweat" if patience <= 2 else "smug"


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse_y = get_local_mouse_position().y

	var drink := false
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		drink = true
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_E or e.keycode == KEY_SHIFT):
		drink = true
	if drink:
		if state == State.PLAY:
			_drink_juice()
		return

	var pressed := false
	if e is InputEventMouseButton and e.pressed:
		pressed = true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE:
		pressed = true
	if not pressed:
		return
	match state:
		State.TITLE:
			_start_game()
		State.PLAY:
			_try_breath()
		State.OVER:
			if over_delay <= 0.0:
				_start_game()


func _try_breath() -> void:
	if years <= 10 and breath_cd <= 0.0:
		breath_window = 0.25
		breath_cd = 0.8


func _process(delta: float) -> void:
	t += delta
	scroll += delta * (40.0 + level * 30.0) * (1.0 + warp * 8.0)
	warp = max(0.0, warp - delta * 0.8)
	shake = max(0.0, shake - delta * 40.0)
	flash = max(0.0, flash - delta * 2.5)
	if hitstop > 0.0:
		hitstop -= delta
		queue_redraw()
		return
	mood_timer -= delta
	_update_fx(delta)
	breath_window -= delta
	breath_cd -= delta
	over_delay -= delta
	_move_player(delta)
	if state == State.PLAY:
		_update_play(delta)
	queue_redraw()


func _move_player(delta: float) -> void:
	var kb := Input.get_axis("ui_up", "ui_down")
	if kb != 0.0:
		player_y += kb * 750.0 * delta
		mouse_y = player_y
	else:
		player_y = lerp(player_y, mouse_y, 1.0 - exp(-25.0 * delta))
	var ph := pad_h()
	player_y = clamp(player_y, ph / 2, H - ph / 2)


func _update_play(delta: float) -> void:
	alt += delta * (10.0 + level * 5.0)

	# Death AI: speed-capped, with a random aim error. Gets faster each level.
	var spd: float = 280.0 + (START_YEARS - years) * 3.0 + level * 30.0
	var target := H / 2
	if vel.x > 0.0:
		target = ball.y + death_err
	death_y = move_toward(death_y, target, spd * delta)
	death_y = clamp(death_y, BASE_PAD / 2, H - BASE_PAD / 2)

	if mood_timer <= 0.0:
		mood = _default_mood()

	if serve_timer > 0.0:
		serve_timer -= delta
		if serve_timer <= 0.0:
			vel = Vector2(450.0 + level * 35.0, randf_range(-150.0, 150.0))
		return

	if curse == "curve":
		vel.y += sin(t * 8.0) * 900.0 * delta

	ball += vel * delta
	trail.append(ball)
	if trail.size() > 14:
		trail.pop_front()

	if ball.y < R or ball.y > H - R:
		vel.y = -vel.y
		ball.y = clamp(ball.y, R, H - R)

	var ph := pad_h()
	if vel.x < 0.0 and ball.x - R < PLAYER_X + 8.0 and ball.x > PLAYER_X - 25.0 \
			and abs(ball.y - player_y) < ph / 2 + R:
		_player_hit(ph)
	elif vel.x > 0.0 and ball.x + R > DEATH_X - 8.0 and ball.x < DEATH_X + 25.0 \
			and abs(ball.y - death_y) < BASE_PAD / 2 + R:
		_death_hit()

	# Protection juice shield
	if juice_time > 0.0 and vel.x < 0.0 and ball.x < 28.0:
		vel.x = abs(vel.x) * 1.1
		ball.x = 28.0
		shake = 16.0
		punch = 0.08
		hitstop = 0.06
		burst(Vector2(18, ball.y), 30, Color("39ff88"), 600.0)
		ring(Vector2(18, ball.y), Color("39ff88"), 200.0)
		pop("SAVED!", Vector2(120, clamp(ball.y, 120.0, H - 60.0)), Color("39ff88"), 48)
		play("breath")

	if ball.x < -30.0:
		years -= 5
		shake = 16.0
		flash = 1.0
		mood = "smug"
		mood_timer = 1.5
		rally = 0
		juice_streak = 0
		punch = 0.1
		burst(Vector2(30, ball.y), 50, Color("ff3b3b"), 900.0, 0.9)
		ring(Vector2(30, ball.y), Color("ff3b3b"), 400.0)
		pop("-5 YEARS", Vector2(150, clamp(ball.y, 120.0, H - 60.0)), Color("ff3b3b"), 56)
		play("laugh")
		if years <= 0:
			years = 0
			_end(false)
		else:
			_serve()
	elif ball.x > W + 30.0:
		patience -= 2 if empowered else 1
		shake = 14.0
		mood = "angry"
		mood_timer = 1.5
		play("miss")
		punch = 0.1
		burst(Vector2(W - 40, ball.y), 50, Color("ffd23f"), 900.0, 0.9)
		ring(Vector2(W - 40, ball.y), Color("ffd23f"), 400.0)
		pop("DEATH FUMBLES!", Vector2(W - 420, clamp(ball.y, 120.0, H - 60.0)), Color("ffd23f"), 48)
		if patience <= 0:
			patience = 0
			_end(true)
		else:
			_serve()


func _player_hit(ph: float) -> void:
	var off: float = clamp((ball.y - player_y) / (ph / 2), -1.0, 1.0)
	var speed: float = min(vel.length() * 1.06, max_speed())
	var is_breath := breath_window > 0.0 and years <= 10
	if is_breath:
		speed = min(speed * 2.0, 2000.0 + level * 50.0)
		empowered = true
		breath_window = 0.0
		shake = 22.0
		hitstop = 0.12
		flash = 1.0
		play("breath")
	else:
		if juice_time <= 0.0:
			years -= 1          # every return costs a year
		empowered = false
		shake = 8.0
		hitstop = 0.05
		play("hit")
	vel = Vector2(1.0, off * 0.9).normalized() * speed
	ball.x = PLAYER_X + 8.0 + R
	curse = ""
	death_err = randf_range(-45.0, 45.0)
	rally += 1
	hits_total += 1
	best_rally = max(best_rally, rally)
	var hp := Vector2(PLAYER_X + 12, ball.y)
	burst(hp, 14 + int(speed / 100.0), Color("ffe9a0"), 300.0 + speed * 0.3)
	ring(hp, Color("f2e9d8"), 120.0 + speed * 0.1)
	punch = 0.03 + speed / 40000.0
	if rally >= 3:
		pop("x%d" % rally, hp + Vector2(30, -30), Color("ffd23f"), 30 + mini(rally, 20) * 2)
	if is_breath:
		pop("LAST BREATH!!", Vector2(W / 2 - 200, H / 2), Color("ffd23f"), 64)
		show_banner("LAST BREATH!")
		burst(hp, 80, Color("ffd23f"), 1000.0, 1.0)
	if juice_time <= 0.0 and not juice_ready:
		juice_streak += 1
		if juice_streak >= JUICE_NEEDED:
			juice_ready = true
			juice_streak = 0
			show_banner("JUICE READY!  PRESS E / RIGHT-CLICK")
			play("win")
	if vel.length() > 900.0 and mood_timer <= 0.0:
		mood = "sweat"
		mood_timer = 0.8
	if years <= 0:
		years = 0
		_end(false)
	else:
		_check_level()


func _death_hit() -> void:
	var off: float = clamp((ball.y - death_y) / (BASE_PAD / 2), -1.0, 1.0)
	var speed: float = min(vel.length() * 1.04, max_speed())
	vel = Vector2(-1.0, off * 0.7).normalized() * speed
	ball.x = DEATH_X - 8.0 - R
	empowered = false
	curse = ""
	if randf() < minf(0.25 + level * 0.06, 0.8):
		curse = ["curve", "fast", "ghost"].pick_random()
	if curse == "fast":
		vel = (vel * 1.25).limit_length(max_speed() + 400.0)
	if curse == "ghost":
		burst(Vector2(DEATH_X - 12, ball.y), 12, Color("b84dff"), 400.0)
	if curse != "":
		pop(curse.to_upper() + "!", Vector2(W / 2 - 80, H - 70), Color("b84dff"), 44)
	shake = 6.0
	hitstop = 0.04
	play("hit")


# ---------------------------------------------------------------- FX + JUICE

func burst(pos: Vector2, count: int, col: Color, spd := 500.0, life := 0.6) -> void:
	for i in count:
		var a := randf() * TAU
		var s := randf_range(0.2, 1.0) * spd
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * s,
			"life": life * randf_range(0.5, 1.0), "full": life, "col": col,
			"sz": randf_range(3.0, 9.0)})


func ring(pos: Vector2, col: Color, mx := 300.0) -> void:
	rings.append({"pos": pos, "mx": mx, "col": col, "life": 0.4})


func pop(txt: String, pos: Vector2, col: Color, sz := 40) -> void:
	popups.append({"txt": txt, "pos": pos, "col": col, "sz": sz, "life": 0.9})


func show_banner(txt: String) -> void:
	banner = txt
	banner_t = 1.2


func _update_fx(delta: float) -> void:
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 0.96
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0.0)
	for r in rings:
		r.life -= delta
	rings = rings.filter(func(r): return r.life > 0.0)
	for q in popups:
		q.life -= delta
	popups = popups.filter(func(q): return q.life > 0.0)
	punch = max(0.0, punch - delta * 0.8)
	banner_t = max(0.0, banner_t - delta)
	if state == State.PLAY:
		juice_time = max(0.0, juice_time - delta)


func _drink_juice() -> void:
	if not juice_ready:
		return
	juice_ready = false
	juice_time = 6.0
	punch = 0.12
	flash = 1.0
	shake = 18.0
	hitstop = 0.1
	burst(Vector2(PLAYER_X, player_y), 60, Color("39ff88"), 800.0, 0.9)
	ring(Vector2(PLAYER_X, player_y), Color("39ff88"), 500.0)
	show_banner("PROTECTION JUICE!")
	play("juice")


# ---------------------------------------------------------------- drawing

func _text(s: String, y: float, size: int, col := Color("f2e9d8")) -> void:
	draw_string(font, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, col)


func _draw_background() -> void:
	var sk: float = clamp(alt / SPACE_ALT, 0.0, 1.0)
	var top_c: Color = Color("2a1458").lerp(Color("02010a"), sk)
	var bot_c: Color = Color("c4455a").lerp(Color("0b0716"), clamp(sk * 1.3, 0.0, 1.0))
	var strips := 18
	var sh: float = (H + 80.0) / strips
	for i in strips:
		var c: Color = top_c.lerp(bot_c, float(i) / (strips - 1))
		draw_rect(Rect2(-40, -40 + i * sh, W + 80, sh + 1.0), c)

	# stars (rush past faster as you level up)
	for s in stars:
		var sy: float = fmod(s.y + scroll * s.d, H)
		var tail: float = 2.0 + warp * 70.0 * s.d + (level - 1) * 1.5 * s.d
		var a: float = (0.2 + 0.8 * sk) * s.d
		draw_line(Vector2(s.x, sy - tail), Vector2(s.x, sy), Color(1, 1, 1, a), 1.0 + s.d * 1.5)

	# Earth falls away below you
	var ey: float = H + 900.0 + alt * 0.8
	if ey - 1100.0 < H:
		draw_circle(Vector2(W / 2, ey), 1140.0, Color(0.4, 0.7, 1.0, 0.18))
		draw_circle(Vector2(W / 2, ey), 1100.0, Color("1d3b6e"))

	# planet, then moon, drift down as you climb
	var pa: float = alt - 150.0
	if pa > 0.0:
		_draw_ringed_planet(Vector2(W * 0.68, -220.0 + fmod(pa, 1100.0) * 1.1), 80.0)
	var ma: float = alt - 400.0
	if ma > 0.0:
		var mc := Vector2(W * 0.18, -120.0 + fmod(ma, 1400.0))
		draw_circle(mc, 40.0, Color("b9b4c2"))
		draw_circle(mc + Vector2(-12, -8), 8.0, Color("9a95a5"))
		draw_circle(mc + Vector2(14, 12), 11.0, Color("9a95a5"))

	for i in range(0, int(H), 40):
		draw_rect(Rect2(W / 2 - 2, i, 4, 20), Color(1, 1, 1, 0.07))

	var rk: float = clamp(float(rally) / 20.0, 0.0, 1.0)
	if rk > 0.0:
		draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(0.6, 0.0, 0.1, rk * 0.18))
	if juice_time > 0.0:
		draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(0.1, 0.8, 0.4, 0.12))


func _draw_ringed_planet(c: Vector2, r: float) -> void:
	var back := PackedVector2Array()
	var front := PackedVector2Array()
	for i in 25:
		var k: float = float(i) / 24.0
		var ab: float = PI + PI * k
		var af: float = PI * k
		back.append(c + Vector2(cos(ab) * r * 1.9, sin(ab) * r * 0.45).rotated(-0.25))
		front.append(c + Vector2(cos(af) * r * 1.9, sin(af) * r * 0.45).rotated(-0.25))
	draw_polyline(back, Color("d8b07a"), 5.0)
	draw_circle(c, r, Color("7a4fb0"))
	draw_arc(c, r * 0.6, 0.3, 2.6, 16, Color("9a6fd0"), 8.0)
	draw_polyline(front, Color("d8b07a"), 5.0)


func _draw_skull(c: Vector2, r: float, alive: bool) -> void:
	if not alive:
		draw_arc(c, r, 0.0, TAU, 16, Color(1, 1, 1, 0.18), 2.0)
		return
	draw_circle(c, r, Color("f2e9d8"))
	draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.5), Vector2(r, r * 0.7)), Color("f2e9d8"))
	draw_circle(c + Vector2(-r * 0.38, -r * 0.1), r * 0.26, Color("120c14"))
	draw_circle(c + Vector2(r * 0.38, -r * 0.1), r * 0.26, Color("120c14"))


func _draw_death_full(c: Vector2, r: float) -> void:
	# hooded robe (behind everything)
	var robe := Color("1b1226")
	draw_circle(c + Vector2(0, -r * 0.05), r * 1.22, robe)
	draw_arc(c + Vector2(0, -r * 0.05), r * 1.22, 0.0, TAU, 32, Color("3b2a5a"), 3.0)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 1.5, r * 2.6), c + Vector2(-r * 0.7, r * 0.4),
		c + Vector2(r * 0.7, r * 0.4), c + Vector2(r * 1.5, r * 2.6)]), robe)

	# scythe
	var hx: float = c.x + r * 1.45
	var top: float = c.y - r * 1.5
	draw_line(Vector2(hx, c.y + r * 2.0), Vector2(hx, top), Color("6b4a2b"), 5.0)
	draw_arc(Vector2(hx, top + r), r, PI, PI * 1.5, 14, Color("cfd8e6"), 6.0)

	# skull necklace, sits BEHIND the face
	var nc := c + Vector2(0, r * 0.1)
	draw_arc(nc, r * 1.05, 0.25, PI - 0.25, 24, Color("8a7a6a"), 3.0)
	for i in START_PATIENCE:
		var a: float = lerp(0.45, PI - 0.45, float(i) / (START_PATIENCE - 1))
		var spos := nc + Vector2(cos(a), sin(a)) * r * 1.05
		_draw_skull(spos, r * 0.25, i < patience)

	# face on top
	_draw_death(c, r)


func _draw_death(c: Vector2, r: float) -> void:
	if textures.has(mood):
		draw_texture_rect(textures[mood], Rect2(c - Vector2(r, r), Vector2(r * 2, r * 2)), false)
		return
	var dark := Color("120c14")
	var tint: Color = {"smug": Color("f2e9d8"), "sweat": Color("cfe6ff"), "angry": Color("ffb0a0")}[mood]
	draw_circle(c, r, tint)
	draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.6), Vector2(r, r * 0.55)), tint)
	var ey := c.y - r * 0.1
	for s in [-1.0, 1.0]:
		var ec := Vector2(c.x + s * r * 0.42, ey)
		draw_circle(ec, r * 0.26, dark)
		if mood == "angry":
			draw_circle(ec, r * 0.1, Color("ff3030"))
			draw_line(Vector2(c.x + s * r * 0.75, ey - r * 0.45), Vector2(c.x + s * r * 0.15, ey - r * 0.2), dark, 5.0)
		if mood == "smug":
			draw_rect(Rect2(ec - Vector2(r * 0.3, r * 0.3), Vector2(r * 0.6, r * 0.28)), tint)
	match mood:
		"smug":
			draw_arc(c + Vector2(0, r * 0.62), r * 0.4, 0.2, PI - 0.2, 12, dark, 3.0)
		"sweat":
			draw_line(Vector2(c.x - r * 0.3, c.y + r * 0.75), Vector2(c.x + r * 0.3, c.y + r * 0.75), dark, 3.0)
			draw_circle(c + Vector2(r * 0.9, -r * 0.5 + fmod(t * 40.0, r * 0.4)), r * 0.12, Color("6ab0ff"))
		"angry":
			draw_arc(c + Vector2(0, r * 1.0), r * 0.4, PI + 0.3, TAU - 0.3, 12, dark, 3.0)


func _draw_player(ph: float) -> void:
	var sway: float = sin(t * 2.0) * 3.0
	var px: float = PLAYER_X + sway
	# rocket thruster
	var fl: float = 24.0 + level * 3.0 + randf() * 12.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(px - 8, player_y - 10), Vector2(px - 8, player_y + 10),
		Vector2(px - 8 - fl, player_y)]), Color(1.0, 0.55, 0.15, 0.8))
	draw_colored_polygon(PackedVector2Array([
		Vector2(px - 8, player_y - 5), Vector2(px - 8, player_y + 5),
		Vector2(px - 8 - fl * 0.55, player_y)]), Color(1.0, 0.9, 0.5, 0.9))
	var pcol := Color("f2e9d8").lerp(Color("ff6060"), 1.0 - clamp(float(years) / START_YEARS, 0.0, 1.0))
	draw_rect(Rect2(px - 8, player_y - ph / 2, 16, ph), pcol)
	if breath_window > 0.0:
		draw_rect(Rect2(px - 16, player_y - ph / 2 - 8, 32, ph + 16), Color(1, 0.85, 0.3, 0.5))


func _draw() -> void:
	var o := Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	var z := 1.0 + punch
	draw_set_transform(o + Vector2(W, H) / 2.0 * (1.0 - z), 0.0, Vector2(z, z))
	_draw_background()

	if state == State.TITLE:
		_draw_death_full(Vector2(W / 2, 300), 100.0)
		_text("MATCH POINT WITH DEATH", 110, 64, Color("ff3b3b"))
		_text("Every return costs a year. Each skull on his necklace is his patience.", 520, 24)
		_text("Mouse / Up-Down: move    Click / Space: Last Breath    E / Shift / Right-click: Juice", 555, 20)
		if int(t * 2.0) % 2 == 0:
			_text("CLICK TO START", 610, 32)
		return

	# speed lines
	var sp: float = vel.length()
	if sp > 800.0:
		var k: float = clamp((sp - 800.0) / 700.0, 0.0, 1.0)
		var step: float = floorf(t * 30.0)
		for i in 12:
			var ly: float = fmod(i * 173.0 + step * 59.0, H)
			var lx: float = fmod(i * 331.0 + step * 113.0, W)
			draw_line(Vector2(lx, ly), Vector2(lx - signf(vel.x) * (80.0 + 200.0 * k), ly), Color(1, 1, 1, 0.14 * k), 2.0)

	# Death floats; face and robe bob, paddle stays true to the hitbox
	var bob: float = sin(t * 2.2) * 8.0
	_draw_death_full(Vector2(W - 150, death_y + bob), 48.0)
	draw_rect(Rect2(DEATH_X - 8, death_y - BASE_PAD / 2, 16, BASE_PAD), Color("8a8a8a"))

	var ph := pad_h()
	_draw_player(ph)

	# Ball (ghost curse hides it mid-flight)
	var hidden := curse == "ghost" and ball.x > 300.0 and ball.x < 800.0
	if not hidden:
		for i in trail.size():
			draw_circle(trail[i], R * float(i) / trail.size(), Color(1, 0.2, 0.2, 0.5))
		var bcol := Color("ff3b3b")
		if empowered:
			bcol = Color("ffd23f")
		elif curse == "curve":
			bcol = Color("b84dff")
		elif curse == "fast":
			bcol = Color("ff9a3b")
		if vel.length() > 900.0:
			draw_circle(ball + Vector2(-5, 0), R, Color(1, 0, 0.3, 0.6))
			draw_circle(ball + Vector2(5, 0), R, Color(0, 1, 1, 0.6))
		draw_circle(ball, R, bcol)

	# Protection juice shield
	if juice_time > 0.0:
		var sa := 0.5 + 0.3 * sin(t * 20.0)
		if juice_time < 1.5 and int(t * 10.0) % 2 == 0:
			sa = 0.1
		draw_rect(Rect2(10, 0, 8, H), Color(0.22, 1.0, 0.53, sa))
		draw_rect(Rect2(0, 0, 40, H), Color(0.22, 1.0, 0.53, sa * 0.25))
		draw_rect(Rect2(PLAYER_X - 14, player_y - ph / 2 - 6, 28, ph + 12), Color(0.22, 1.0, 0.53, 0.35))

	for r in rings:
		var rk: float = 1.0 - r.life / 0.4
		draw_arc(r.pos, lerp(10.0, r.mx, rk), 0.0, TAU, 40, Color(r.col, 1.0 - rk), 4.0)

	for p in particles:
		var pa: float = clamp(p.life / p.full, 0.0, 1.0)
		var ps: float = p.sz * pa
		draw_rect(Rect2(p.pos - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), Color(p.col, pa))

	for q in popups:
		var qa: float = clamp(q.life / 0.9, 0.0, 1.0)
		var qs := int(q.sz * (1.0 + (1.0 - qa) * 0.4))
		var qp: Vector2 = q.pos + Vector2(0, -(1.0 - qa) * 60.0)
		draw_string_outline(font, qp, q.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, qs, 6, Color(0, 0, 0, qa))
		draw_string(font, qp, q.txt, HORIZONTAL_ALIGNMENT_LEFT, -1, qs, Color(q.col, qa))

	# HUD
	var ycol := Color("ff3b3b") if years <= 10 else Color("f2e9d8")
	_text("YEARS LEFT: %d" % years, 55, 38, ycol)
	draw_string(font, Vector2(24, 36), "LEVEL %d" % level, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ffd23f"))
	var prog: float = float(hits_total % HITS_PER_LEVEL) / HITS_PER_LEVEL
	if level >= MAX_LEVEL:
		prog = 1.0
	draw_rect(Rect2(24, 46, 160, 8), Color(1, 1, 1, 0.2))
	draw_rect(Rect2(24, 46, 160.0 * prog, 8), Color("ffd23f"))
	draw_string(font, Vector2(24, 80), "ALTITUDE %d KM" % int(alt), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("7fd8ff"))
	if years <= 10 and state == State.PLAY and int(t * 4.0) % 2 == 0:
		_text("LAST BREATH: CLICK / SPACE AS THE BALL HITS YOUR PADDLE", H - 20, 22, Color("ffd23f"))

	# Juice bottle
	var bx := 30.0
	var by := H - 110.0
	draw_rect(Rect2(bx, by, 36, 60), Color(1, 1, 1, 0.15))
	var fill := float(juice_streak) / JUICE_NEEDED
	if juice_ready:
		fill = 1.0
	if juice_time > 0.0:
		fill = juice_time / 6.0
	draw_rect(Rect2(bx, by + 60.0 * (1.0 - fill), 36, 60.0 * fill), Color("39ff88"))
	draw_rect(Rect2(bx + 8, by - 10, 20, 10), Color("f2e9d8"))
	var jtxt := "JUICE %d/%d" % [juice_streak, JUICE_NEEDED]
	var jcol := Color("f2e9d8")
	if juice_ready:
		jtxt = "READY! PRESS E / RIGHT-CLICK"
		jcol = Color("39ff88") if int(t * 6.0) % 2 == 0 else Color.WHITE
	elif juice_time > 0.0:
		jtxt = "SHIELD %.1fs" % juice_time
		jcol = Color("39ff88")
	draw_string(font, Vector2(bx + 50, by + 36), jtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, jcol)

	if banner_t > 0.0:
		var ba: float = clamp(banner_t / 0.4, 0.0, 1.0)
		var bs := int(54 + (1.2 - banner_t) * 30.0)
		draw_string_outline(font, Vector2(0, H / 2 - 120), banner, HORIZONTAL_ALIGNMENT_CENTER, W, bs, 8, Color(0, 0, 0, ba))
		draw_string(font, Vector2(0, H / 2 - 120), banner, HORIZONTAL_ALIGNMENT_CENTER, W, bs, Color(1, 0.95, 0.5, ba))

	if flash > 0.0:
		draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(1, 0.1, 0.1, flash * 0.25))

	if state == State.OVER:
		draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(0, 0, 0, 0.65))
		if won:
			_text("YOU CHEATED DEATH", 260, 64, Color("ffd23f"))
			_text("You still had %d years left." % years, 330, 30)
		else:
			_text("DEATH WINS", 260, 64, Color("ff3b3b"))
			_text("You wasted %d years on a game of tennis." % START_YEARS, 330, 30)
		_text("Best rally: %d    Level %d    Altitude %d km" % [best_rally, level, int(alt)], 380, 26)
		if over_delay <= 0.0 and int(t * 2.0) % 2 == 0:
			_text("CLICK TO PLAY AGAIN", 470, 32)
