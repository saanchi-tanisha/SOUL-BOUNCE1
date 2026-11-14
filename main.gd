extends Node2D
# =====================================================================
# SOUL BOUNCE  -  SIMPLIFIED EDITION (Godot 4)
#
# THE IDEA (say this in one breath):
#   You are a soul escaping Death. You bounce upward on your own.
#   Land on imps to stomp them (+1 year). Touch an imp or the rising
#   fire and you lose years. Climb 1800 km before your years run out.
#
# HOW THE DIFFICULTY WORKS (the key design point):
#   * Your SPEED never changes. Bounce power, gravity and music tempo
#     stay (almost) the same on every level.
#   * The WORLD gets tighter instead: smaller platforms, more imps,
#     more moving / crumbling platforms, a slightly faster fire, and
#     years that drain a bit sooner.
#   * Level = how high you are. Every 450 px (135 km) is one level.
#   * One small rule per level: L2 adds moving platforms, L3 adds
#     crumbling platforms. Nothing else changes per level.
#   * Two big moments sit on top of that (never at the same time):
#       SOUL FRENZY       rifts at 450, 900 and 1350 km: golden souls
#                         rain down slowly. Catch 6 = wings + score x.
#       DEATH'S LAST STAND  from 1500 km Death stops chasing and smashes
#                         the screen with his hand. Every hit is warned
#                         by a red column first, so it is a skill check,
#                         not a speed check.
#
# FILE MAP (top to bottom):
#   1 constants + variables   2 setup   3 save/load   4 audio
#   5 game flow (start/end/level generation)   6 effects
#   7 input   8 game logic (the main loop)   9 drawing
#
# ALL ASSETS ARE OPTIONAL. Put images in res://art/ and sounds in
# res://audio/ using the names in ART_NAMES / SFX_NAMES. Missing files
# fall back to built-in pixel drawings and synthesized sounds.
# =====================================================================

# ---- switches you may want to change --------------------------------
const PIXEL_PERFECT := true    # true = crisp low-res look, false = smooth hi-res art
const SAVE_PATH := "user://soul_bounce.cfg"

# ---- DIFFICULTY KNOBS (tune the whole game from here) ---------------
const MAX_LEVEL := 12          # difficulty stops growing at this level
const LEVEL_PX := 450.0        # one level every 450 px (= 135 km)
const GOAL := 6000.0           # 6000 px = 1800 km. Reach it and you win
const SHIELD_STOMPS := 5       # stomp this many imps to earn a shield
const FRENZY_AT := [1500.0, 3000.0, 4500.0]   # px = 450, 900, 1350 km
const FRENZY_TIME := 10.0      # seconds a frenzy lasts
const SOUL_FULL := 6           # golden souls needed for wings + multiplier
const LAST_STAND_PX := 5000.0  # 5000 px = 1500 km: Death's Last Stand begins
const HAND_WARN := 1.2         # seconds the red warning shows before the hand hits
const HAND_DAMAGE := 4         # years lost if the hand hits you
const LEVEL_TIPS := {2: "BLUE PLATFORMS MOVE", 3: "BROWN PLATFORMS CRUMBLE"}

# ---- world and physics (the game runs in a 384x216 pixel space) -----
const W := 384.0               # screen width
const H := 216.0               # screen height
const GRAV := 630.0            # gravity
const BV := 325.0              # normal bounce power (same on every level!)
const SV := 500.0              # spring platform bounce
const SLV := 565.0             # speed of a slam dive
const PR := 7.0                # player radius
const START := 60              # years you start with (and the maximum)
const MIX := 16000             # audio sample rate

# ---- asset names (file name without extension) ----------------------
const ART_NAMES := [
	"player", "imp", "platform", "spring", "abyss", "bg_hell", "bg_space",
	"death", "death_smug", "death_sweat", "death_angry",
	"coin", "hourglass", "wings", "soul",
]
const SFX_NAMES := [
	"bounce", "stomp", "slam", "hurt", "laugh", "win", "lose", "juice",
	"levelup", "coin", "pickup",
]

const BODY_COLS := ["e8f6ff", "ffd23f", "ff6bd6", "3dff8a", "ff9a3b", "b04dff"]
const GLOW_COLS := ["9ae6ff", "ffe9a0", "ff9ae6", "9affc0", "ffc080", "d8a8ff"]
const HATS := ["none", "halo", "horns", "crown", "cap", "shades"]

enum State { TITLE, PLAY, OVER, CUSTOM }

# colour palette (small on purpose: gold = good, red = danger, green = heal)
var C_CREAM := Color("f4ecd8")
var C_DARK := Color("120c14")
var C_GOLD := Color("ffd23f")
var C_GREEN := Color("3dff8a")
var C_RED := Color("ff3b4e")
var C_CYAN := Color("7fe3ff")
var C_PURPLE := Color("b04dff")

var state := State.TITLE
var paused := false

# ---- the player (the soul) -------------------------------------------
var ux := W / 2          # player x (glides toward tx)
var tx := W / 2          # target x (mouse or arrow keys)
var py := 0.0            # player y in the world (UP IS NEGATIVE)
var ppy := 0.0           # y one frame ago (used to detect landing)
var vy := 0.0            # vertical speed
var slam := false        # true while diving down after a click
var inv := 0.0           # invincibility seconds left (after being hit)
var sq := 0.0            # squash-and-stretch animation amount

# ---- the world ---------------------------------------------------------
var cam := -150.0        # camera y (follows the player upward)
var best := 0.0          # highest point reached, in px (positive number)
var abyss := 173.0       # world y of the rising fire; Death rides on it
var top_y := 0.0         # y of the highest platform generated so far
var last_k := "n"        # kind of the last platform (stops two crumbles in a row)

# ---- progress and stats ------------------------------------------------
var years := START       # your life. Drains over time. 0 = game over
var yt := 0.0            # timer for the slow year drain
var lvl := 1             # current level (from your altitude)
var score := 0
var combo := 0           # stomps in a row without touching a platform
var bcombo := 0          # best combo this run
var stomps := 0          # imps stomped this run
var coins := 0
var wing := 0.0          # seconds of wings left
var shield_ready := false    # true = next hit is blocked
var shield_count := 0        # stomps counted toward the next shield
var play_t := 0.0        # seconds since this run began (for hints)
var won := false

# ---- big moments (Soul Frenzy and Death's Last Stand) ---------------
var frenzy_t := 0.0      # seconds of frenzy left (0 = no frenzy)
var frenzy_idx := 0      # which rift opens next (index into FRENZY_AT)
var rain_t := 0.0        # timer between falling souls
var soul_meter := 0      # golden souls caught in this frenzy
var mult := 1            # score multiplier (only above 1 after a frenzy reward)
var rift := 0.0          # short golden flash when a rift opens
var last_stand := false  # true from 1500 km on
var hand_t := 0.0        # timer until Death's next hand
var hands: Array = []    # active hands: {x, t (seconds since warning), hit, s}

# ---- feedback / juice ----------------------------------------------------
var shk := 0.0           # screen shake
var fl := 0.0            # red flash after a hit
var tt := 0.0            # global clock for animations
var mood := "smug"       # Death's face: smug / sweat / angry
var mt := 0.0            # how long Death keeps that mood
var od := 0.0            # delay before "click to play again" works
var ban := ""            # banner text
var bt := 0.0            # banner time left

var best_km := 0
var best_score := 0

var plats: Array = []    # platforms
var imps: Array = []     # enemies
var picks: Array = []    # pickups (coins, hourglass, wings)
var parts: Array = []    # particles
var pops: Array = []     # floating text
var rings: Array = []    # expanding rings
var trail: Array[Vector2] = []
var stars: Array = []

var crt := false         # scanline filter (C key). Off by default: cleaner picture
var skin_body := 0
var skin_glow := 0
var skin_hat := 0

var font: Font
var textures := {}
var sfx := {}
var music: AudioStreamPlayer
var music_on := true
var custom_music := false
var mbuf := PackedFloat32Array()


# ====================================================================
#  SETUP
# ====================================================================

func _ready() -> void:
	if PIXEL_PERFECT:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var win := get_window()
	win.content_scale_size = Vector2i(int(W), int(H))
	if PIXEL_PERFECT:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	else:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	if not OS.has_feature("web"):
		win.size = Vector2i(1152, 648)
	RenderingServer.set_default_clear_color(Color("0d0618"))

	font = ThemeDB.fallback_font
	if ResourceLoader.exists("res://art/font.ttf"):
		font = load("res://art/font.ttf")
	for n in ART_NAMES:
		for ext in ["png", "webp", "jpg"]:
			var path := "res://art/%s.%s" % [n, ext]
			if ResourceLoader.exists(path):
				textures[n] = load(path)
				break
	for i in 70:
		stars.append({"x": randf() * W, "y": randf() * H, "d": randf_range(0.2, 1.0)})
	_load_save()
	_setup_audio()


# ====================================================================
#  SAVE / LOAD  (best score and your look are kept between sessions)
# ====================================================================


func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	best_km = int(cf.get_value("best", "km", 0))
	best_score = int(cf.get_value("best", "score", 0))
	skin_body = int(cf.get_value("skin", "body", 0)) % BODY_COLS.size()
	skin_glow = int(cf.get_value("skin", "glow", 0)) % GLOW_COLS.size()
	skin_hat = int(cf.get_value("skin", "hat", 0)) % HATS.size()


func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("best", "km", best_km)
	cf.set_value("best", "score", best_score)
	cf.set_value("skin", "body", skin_body)
	cf.set_value("skin", "glow", skin_glow)
	cf.set_value("skin", "hat", skin_hat)
	cf.save(SAVE_PATH)


# ====================================================================
#  AUDIO  (your files first, built-in synth as fallback)
# ====================================================================

func _setup_audio() -> void:
	# every sound effect is generated from simple waves (no files needed)
	var gen := {
		"bounce": _wav(_tone(260.0, 520.0, 0.1, 1, 0.5)),
		"stomp": _wav(_tone(320.0, 90.0, 0.12, 0, 0.5)),
		"slam": _wav(_tone(900.0, 100.0, 0.18, 2, 0.35)),
		"hurt": _wav(_tone(420.0, 70.0, 0.3, 0, 0.5)),
		"laugh": _wav(_laugh()),
		"win": _wav(_arp([523.0, 659.0, 784.0, 1047.0], 0.09)),
		"lose": _wav(_cat([_tone(300.0, 60.0, 0.5, 0, 0.5), _tone(200.0, 40.0, 0.6, 2, 0.4)])),
		"juice": _wav(_tone(300.0, 1300.0, 0.4, 1, 0.5)),
		"levelup": _wav(_arp([392.0, 523.0, 659.0, 784.0], 0.07)),
		"coin": _wav(_tone(900.0, 1400.0, 0.08, 0, 0.35)),
		"pickup": _wav(_arp([660.0, 880.0, 1320.0], 0.06)),
	}
	for n in SFX_NAMES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		p.stream = gen[n]
		for ext in ["wav", "ogg", "mp3"]:
			var path := "res://audio/%s.%s" % [n, ext]
			if ResourceLoader.exists(path):
				p.stream = load(path)
				break
		sfx[n] = p

	music = AudioStreamPlayer.new()
	add_child(music)
	music.volume_db = -10.0
	custom_music = false
	for ext in ["ogg", "mp3", "wav"]:
		var mpath := "res://audio/music.%s" % ext
		if ResourceLoader.exists(mpath):
			music.stream = load(mpath)
			custom_music = true
			break
	if custom_music:
		var ogg := music.stream as AudioStreamOggVorbis
		if ogg != null:
			ogg.loop = true
		var mp3 := music.stream as AudioStreamMP3
		if mp3 != null:
			mp3.loop = true
	else:
		music.stream = _make_music()
	music.finished.connect(music.play)


func snd(n: String) -> void:
	if sfx.has(n):
		var p: AudioStreamPlayer = sfx[n]
		if p.stream != null:
			p.play()


# ---- low-level sound synthesis (unchanged from your version) --------


func _wav(data: PackedFloat32Array, looped := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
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
		phase += lerpf(f0, f1, k) / MIX
		var s: float
		match kind:
			0:
				s = 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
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


func _cat(parts_in: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts_in:
		out.append_array(p)
	return out


func _arp(freqs: Array, dur: float) -> PackedFloat32Array:
	var out_parts: Array = []
	for f in freqs:
		out_parts.append(_tone(f, f, dur, 0, 0.35))
	return _cat(out_parts)


func _laugh() -> PackedFloat32Array:
	var out_parts: Array = []
	for i in 4:
		out_parts.append(_tone(300.0 - i * 25.0, 220.0 - i * 25.0, 0.09, 0, 0.4))
		out_parts.append(_silence(0.05))
	return _cat(out_parts)


func _mf(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


# adds one note into the music buffer (kind: 0 square, 1 sine, 3 triangle, 4 hi-hat noise)
func _put(start: int, f0: float, f1: float, dur: float, kind: int, vol: float) -> void:
	var n := int(dur * MIX)
	var size := mbuf.size()
	var phase := 0.0
	var prev := 0.0
	for i in n:
		var k: float = float(i) / n
		phase += lerpf(f0, f1, k) / MIX
		var s: float
		match kind:
			0:
				s = 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
			1:
				s = sin(phase * TAU)
			3:
				s = 4.0 * absf(fposmod(phase, 1.0) - 0.5) - 1.0
			_:
				var r: float = randf() * 2.0 - 1.0
				s = r - prev
				prev = r
		mbuf[(start + i) % size] += s * vol * (1.0 - k)


# same chiptune pattern as the HTML version (bass, arpeggio, lead, kick, snare, hats)
func _make_music() -> AudioStreamWAV:
	var step_n := int(0.125 * MIX)
	mbuf = PackedFloat32Array()
	mbuf.resize(step_n * 64)
	var bass := [45, 41, 48, 43]
	var ch := [[57, 60, 64], [53, 57, 60], [60, 64, 67], [55, 59, 62]]
	var arp_i := [0, 1, 2, 1, 2, 1, 0, 1]
	var ld := [0, -1, 2, -1, 4, -1, 3, -1, 2, -1, 1, -1, 0, -1, 3, -1]
	var pent := [69, 72, 74, 76, 79]
	for st in 64:
		var bar: int = (st >> 4) & 3
		var k: int = st & 15
		var t0: int = st * step_n
		if k % 2 == 0:
			var bn: int = bass[bar] + (12 if k % 8 == 6 else 0)
			_put(t0, _mf(bn), _mf(bn), 0.2, 3, 0.3)
		var an: int = ch[bar][arp_i[k & 7]] + 12
		_put(t0, _mf(an), _mf(an), 0.1, 0, 0.07)
		var l: int = ld[k]
		if l >= 0:
			var ln: int = pent[(l + bar) % 5]
			_put(t0, _mf(ln), _mf(ln), 0.14, 0, 0.05)
		if k % 4 == 0:
			_put(t0, 130.0, 40.0, 0.14, 1, 0.5)
		if k % 8 == 4:
			_put(t0, 0.0, 0.0, 0.12, 4, 0.18)
			_put(t0, 220.0, 110.0, 0.08, 3, 0.15)
		if k % 2 == 1:
			_put(t0, 0.0, 0.0, 0.04, 4, 0.07)
	return _wav(mbuf, true)


func _update_music_tempo(dt: float) -> void:
	if custom_music or not music.playing:
		return
	# barely changes: 1.00 at level 1 -> 1.10 at the top level
	var target: float = 1.0 + 0.1 * _diff(lvl)
	music.pitch_scale = lerpf(music.pitch_scale, target, minf(1.0, dt * 3.0))


# ====================================================================
#  GAME FLOW
# ====================================================================

func _km() -> int:
	return int(floorf(best * 0.3))


# difficulty as a number: 0.0 at level 1 -> 1.0 at MAX_LEVEL.
# Everything that gets harder uses lerpf(easy_value, hard_value, _diff(level)).
func _diff(l: int) -> float:
	return float(l - 1) / float(MAX_LEVEL - 1)


func _start() -> void:
	state = State.PLAY
	paused = false
	years = START
	yt = 0.0
	lvl = 1
	combo = 0
	bcombo = 0
	stomps = 0
	slam = false
	inv = 0.0
	sq = 0.0
	ux = W / 2
	tx = W / 2
	py = 0.0
	ppy = 0.0
	vy = 0.0
	cam = -150.0
	best = 0.0
	abyss = 173.0
	fl = 0.0
	mood = "smug"
	mt = 0.0
	shield_ready = false
	shield_count = 0
	coins = 0
	wing = 0.0
	score = 0
	play_t = 0.0
	won = false
	frenzy_t = 0.0
	frenzy_idx = 0
	rain_t = 0.0
	soul_meter = 0
	mult = 1
	rift = 0.0
	last_stand = false
	hand_t = 0.0
	hands.clear()
	plats.clear()
	imps.clear()
	picks.clear()
	parts.clear()
	pops.clear()
	rings.clear()
	trail.clear()
	ban = ""
	bt = 0.0
	plats.append({"x": W / 2 - 33.0, "y": 10.0, "w": 66.0, "k": "n", "a": true, "vx": 0.0})
	top_y = 10.0
	last_k = "n"
	_fill()
	music.stream_paused = false
	music.pitch_scale = 1.0
	music.play()
	banner("GO! BOUNCE UP!")


func _end(win: bool) -> void:
	state = State.OVER
	won = win
	od = 0.7
	fl = 0.0 if win else 1.0
	shk = 7.0
	mood = "angry" if win else "smug"
	mt = 999.0
	music.stop()
	var changed := false
	if _km() > best_km:
		best_km = _km()
		changed = true
	if score > best_score:
		best_score = score
		changed = true
	if changed:
		_save()
	snd("win" if win else "lose")


# Builds the tower. Called every frame: it adds platforms above the
# screen until there are enough, and removes ones far below.
# Each new platform's difficulty comes from ITS OWN altitude (gl).
func _fill() -> void:
	while top_y > cam - 100.0:
		var gl: int = mini(1 + int(-top_y / LEVEL_PX), MAX_LEVEL)
		var d: float = _diff(gl)
		# gap to the previous platform. Max 66 px, always below the jump height (~84 px)
		top_y -= randf_range(lerpf(30.0, 38.0, d), lerpf(46.0, 66.0, d))
		# platforms shrink with level
		var w: float = randf_range(lerpf(44.0, 28.0, d), lerpf(58.0, 40.0, d))
		var X: float = randf_range(10.0, W - 10.0 - w)
		# kinds: n normal, m moving (level 2+), f crumbling (level 3+), s spring
		var kind := "n"
		var r := randf()
		var m_chance: float = lerpf(0.10, 0.22, d) if gl >= 2 else 0.0
		var f_chance: float = lerpf(0.10, 0.20, d) if gl >= 3 else 0.0
		if r < m_chance:
			kind = "m"
		elif r < m_chance + f_chance and last_k != "f":
			kind = "f"
		elif r > 0.92 and -top_y < LAST_STAND_PX:
			kind = "s"
		last_k = kind
		var vx := 0.0
		if kind == "m":
			vx = randf_range(lerpf(24.0, 32.0, d), lerpf(34.0, 44.0, d)) * (1.0 if randf() < 0.5 else -1.0)
		plats.append({"x": X, "y": top_y, "w": w, "k": kind, "a": true, "vx": vx})
		# an imp patrols some platforms (more of them at higher levels, but not faster)
		if kind != "f" and randf() < lerpf(0.12, 0.38, d):
			var sp: float = randf_range(lerpf(22.0, 32.0, d), lerpf(30.0, 44.0, d))
			imps.append({"x": X + w / 2.0, "y": top_y - 17.0,
				"vx": sp * (1.0 if randf() < 0.5 else -1.0),
				"x0": maxf(14.0, X - 20.0), "x1": minf(W - 14.0, X + w + 20.0),
				"a": true, "ph": randf() * 6.0})
		else:
			_spawn(X, w, top_y)
	var lim: float = cam + H + 80.0
	plats = plats.filter(func(q): return q.y < lim and q.a)
	imps = imps.filter(func(q): return q.y < lim and q.a)
	picks = picks.filter(func(q): return q.y < lim and q.a)


func _add_pick(kind: String, X: float, Y: float, fy := 0.0) -> void:
	picks.append({"k": kind, "x": X, "y": Y, "a": true, "ph": randf() * 6.0, "fy": fy})


# puts a pickup above a platform: 3 coins in an arc, sometimes an hourglass or wings
func _spawn(X: float, w: float, y: float) -> void:
	if randf() > 0.6:
		return
	var cx: float = clampf(X + w / 2.0 + randf_range(-20.0, 20.0), 17.0, W - 17.0)
	var r := randf()
	if r < 0.06:
		_add_pick("hourglass", cx, y - 32.0)
	elif r < 0.10:
		_add_pick("wings", cx, y - 32.0)
	else:
		for i in 3:
			var ox: float = (i - 1) * 15.0
			var oy: float = (1 - absi(i - 1)) * 8.0
			_add_pick("coin", clampf(cx + ox, 14.0, W - 14.0), y - 28.0 - oy)


# ====================================================================
#  FX  (small bursts, rings and floating text - kept light on purpose)
# ====================================================================


func burst(X: float, Y: float, n: int, c: Color, sp := 167.0, l := 0.6) -> void:
	for i in n:
		var a := randf() * TAU
		var s := randf_range(0.2, 1.0) * sp
		parts.append({"x": X, "y": Y, "vx": cos(a) * s, "vy": sin(a) * s,
			"l": l * randf_range(0.5, 1.0), "f": l, "c": c, "s": randf_range(1.0, 3.0)})


func ring(X: float, Y: float, c: Color, mx := 100.0) -> void:
	rings.append({"x": X, "y": Y, "mx": mx, "c": c, "l": 0.4})


func pop(s: String, X: float, Y: float, c: Color, sz := 8) -> void:
	pops.append({"s": s, "x": X, "y": Y, "c": c, "sz": sz, "l": 0.9})


func banner(s: String) -> void:
	ban = s
	bt = 1.2


func _fx(dt: float) -> void:
	var dk: float = pow(0.96, dt * 60.0)
	for p in parts:
		p.x += p.vx * dt
		p.y += p.vy * dt
		p.vx *= dk
		p.vy *= dk
		p.l -= dt
	parts = parts.filter(func(q): return q.l > 0.0)
	for r in rings:
		r.l -= dt
	rings = rings.filter(func(q): return q.l > 0.0)
	for q in pops:
		q.l -= dt
	pops = pops.filter(func(q): return q.l > 0.0)
	bt = maxf(0.0, bt - dt)


# ====================================================================
#  INPUT   (mouse / arrows = steer, click or SPACE = slam)
# ====================================================================

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		tx = get_local_mouse_position().x
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		tx = get_local_mouse_position().x
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_press()
		return
	var kk := e as InputEventKey
	if kk != null and kk.pressed and not kk.echo:
		_key(kk.keycode)


func _key(code: int) -> void:
	if code == KEY_SPACE:
		_press()
	elif code == KEY_M:
		music_on = not music_on
		music.volume_db = -10.0 if music_on else -80.0
	elif code == KEY_C:
		crt = not crt
	elif code == KEY_F:
		var win := get_window()
		if win.mode == Window.MODE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
		else:
			win.mode = Window.MODE_FULLSCREEN
	elif code == KEY_P or code == KEY_ESCAPE:
		if state == State.PLAY:
			paused = not paused
			music.stream_paused = paused
		elif state == State.CUSTOM:
			state = State.TITLE
	elif code == KEY_TAB:
		if state == State.TITLE:
			state = State.CUSTOM
		elif state == State.CUSTOM:
			state = State.TITLE
	elif state == State.CUSTOM:
		if code == KEY_1:
			skin_body = (skin_body + 1) % BODY_COLS.size()
			_save()
		elif code == KEY_2:
			skin_glow = (skin_glow + 1) % GLOW_COLS.size()
			_save()
		elif code == KEY_3:
			skin_hat = (skin_hat + 1) % HATS.size()
			_save()


# click / SPACE does a different thing on each screen
func _press() -> void:
	if state == State.TITLE:
		_start()
	elif state == State.PLAY:
		if not paused:
			_do_slam()
	elif state == State.OVER:
		if od <= 0.0:
			_start()


# dive straight down: kills imps you touch and gives a bigger bounce on landing
func _do_slam() -> void:
	if slam or vy < -83.0 or wing > 0.0:
		return
	slam = true
	vy = SLV
	snd("slam")


# ====================================================================
#  GAME LOGIC  (_process runs every frame, _tick is one step of play)
# ====================================================================

func _process(delta: float) -> void:
	var dt: float = minf(delta, 1.0 / 30.0)
	tt += dt
	if paused:
		queue_redraw()
		return
	_update_music_tempo(dt)
	shk = maxf(0.0, shk - dt * 13.0)
	fl = maxf(0.0, fl - dt * 2.5)
	rift = maxf(0.0, rift - dt)
	mt -= dt
	inv = maxf(0.0, inv - dt)
	sq = maxf(0.0, sq - dt * 2.5)
	od -= dt
	_fx(dt)
	if state == State.PLAY:
		_tick(dt)
	queue_redraw()


func _tick(dt: float) -> void:
	play_t += dt

	# --- steering: mouse sets tx, arrow keys / A D push it
	var kb := 0.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		kb += 1.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		kb -= 1.0
	if kb != 0.0:
		tx += kb * 300.0 * dt
	tx = clampf(tx, PR, W - PR)
	ux += (tx - ux) * (1.0 - exp(-22.0 * dt))
	if mt <= 0.0:
		# Death sweats while you hold a shield, otherwise he smirks
		mood = "angry" if last_stand else ("sweat" if shield_ready else "smug")

	# --- time drains your life: 1 year every 3 s (2.2 s at the top level)
	yt += dt
	var drain: float = lerpf(3.0, 2.2, _diff(lvl))
	if yt >= drain:
		yt -= drain
		years -= 1
		if years <= 0:
			years = 0
			_end(false)
			return

	# --- blue platforms slide left and right
	for p in plats:
		if p.k == "m":
			p.x += p.vx * dt
			if p.x < 7.0 or p.x + p.w > W - 7.0:
				p.vx = -p.vx

	# --- physics
	ppy = py
	vy = minf(vy + GRAV * dt, 767.0)
	if wing > 0.0:
		wing = maxf(0.0, wing - dt)
		vy = minf(vy, -210.0)          # wings = steady flight upward
		inv = maxf(inv, 0.1)
		slam = false
	py += vy * dt
	best = maxf(best, -py)
	trail.append(Vector2(ux, py))
	if trail.size() > 8:
		trail.pop_front()

	# --- landing: only while falling, and only if we crossed a platform's top this frame
	if vy > 0.0:
		for p in plats:
			if not p.a:
				continue
			if ppy + PR <= p.y + 1.3 and py + PR >= p.y and ux + PR * 0.6 > p.x and ux - PR * 0.6 < p.x + p.w:
				_land(p)
				break

	# --- imps: stomp from above = kill, any other touch = hurt
	for im in imps:
		if not im.a:
			continue
		im.x += im.vx * dt
		if im.x < im.x0 or im.x > im.x1:
			im.vx = -im.vx
		var d: float = Vector2(ux - im.x, py - im.y).length()
		if d < PR + 9.0:
			if (vy > 0.0 and py < im.y - 1.3) or slam or wing > 0.0:
				_kill(im)
				if wing <= 0.0:
					vy = -370.0
				slam = false
			elif inv <= 0.0:
				_hurt(3, false)
	if state != State.PLAY:
		return

	# --- pickups
	for k in picks:
		if not k.a:
			continue
		if k.fy != 0.0:
			k.y += k.fy * dt           # golden souls drift downward
		var d2: float = Vector2(ux - k.x, py - k.y).length()
		if d2 < PR + (10.0 if k.k == "soul" else 8.0):
			_collect(k)

	# --- the rising fire (and Death). Speed depends on level but stays gentle.
	abyss -= lerpf(7.0, 24.0, _diff(lvl)) * dt
	abyss = minf(abyss, cam + H + 20.0)
	if py + PR > abyss:
		_hurt(5, true)
		if state != State.PLAY:
			return

	# --- camera follows you up (never down)
	if py - cam < 87.0:
		cam = py - 87.0
	_fill()
	_check_level()
	_tick_events(dt)

	# --- reached the top = you win
	if best >= GOAL:
		score += 3000
		_end(true)


# ---------------------------------------------------------------- big moments

func _tick_events(dt: float) -> void:
	# Soul Frenzy: a rift opens at 450, 900 and 1350 km
	if frenzy_t > 0.0:
		frenzy_t -= dt
		rain_t -= dt
		if rain_t <= 0.0:
			rain_t = randf_range(0.6, 0.9)
			_spawn_soul()
		if frenzy_t <= 0.0:
			_end_frenzy()
	elif not last_stand and frenzy_idx < FRENZY_AT.size() and best >= FRENZY_AT[frenzy_idx]:
		_start_frenzy()
	# Death's Last Stand: starts once, never during a frenzy
	if not last_stand and frenzy_t <= 0.0 and best >= LAST_STAND_PX:
		last_stand = true
		hand_t = 2.5
		banner("DEATH'S LAST STAND! DODGE THE RED WARNINGS")
		bt = 3.0
		mood = "angry"
		mt = 2.0
		snd("laugh")
	if last_stand:
		_tick_hands(dt)


func _start_frenzy() -> void:
	frenzy_t = FRENZY_TIME
	frenzy_idx += 1
	soul_meter = 0
	mult = 1
	rain_t = 0.4
	rift = 1.0
	shk = 4.0
	banner("SOUL FRENZY! CATCH THE GOLDEN SOULS")
	bt = 2.6
	snd("levelup")


func _end_frenzy() -> void:
	frenzy_t = 0.0
	mult = 1
	soul_meter = 0
	for k in picks:
		if k.k == "soul":
			k.a = false
	banner("THE RIFT CLOSES")


# one golden soul falls from above. At most 6 on screen at once.
func _spawn_soul() -> void:
	var count := 0
	for k in picks:
		if k.a and k.k == "soul":
			count += 1
	if count >= 6:
		return
	_add_pick("soul", randf_range(20.0, W - 20.0), cam - 14.0, randf_range(45.0, 65.0))


# Death's hand: a red column warns for HAND_WARN seconds, then it slams down.
# One hand at a time until 1650 km, then two columns at once.
func _tick_hands(dt: float) -> void:
	hand_t -= dt
	if hand_t <= 0.0:
		hand_t = randf_range(2.8, 3.6)
		hands.append({"x": clampf(ux + randf_range(-30.0, 30.0), 24.0, W - 24.0), "t": 0.0, "hit": false, "s": false})
		if best >= 5500.0:
			hands.append({"x": randf_range(24.0, W - 24.0), "t": 0.0, "hit": false, "s": false})
	for h in hands:
		h.t += dt
		if h.t >= HAND_WARN and not h.s:
			h.s = true
			shk = maxf(shk, 3.0)
			snd("slam")
		if h.t >= HAND_WARN and h.t < HAND_WARN + 0.35 and not h.hit:
			if absf(ux - h.x) < 22.0 and inv <= 0.0:
				h.hit = true
				_hurt(HAND_DAMAGE, false)
	hands = hands.filter(func(q): return q.t < HAND_WARN + 0.4)


# you touched a platform: bounce!
func _land(p: Dictionary) -> void:
	py = p.y - PR
	var v: float = BV
	var X: float = ux
	var Y: float = p.y - cam
	if p.k == "s":
		v = SV
		pop("BOING!", X - 14.0, Y - 14.0, C_GREEN)
	if slam:
		# slam landing: bigger bounce + a shockwave that kills nearby imps
		v *= 1.15
		shk = 3.0
		ring(X, Y, C_GOLD, 80.0)
		burst(X, Y, 20, C_GOLD, 200.0)
		for im in imps:
			if im.a and Vector2(im.x - X, im.y - p.y).length() < 80.0:
				_kill(im)
		slam = false
	if p.k == "f":
		p.a = false                    # brown platforms crumble after one bounce
		burst(X, Y, 10, Color("b08a60"), 110.0)
	vy = -v
	combo = 0
	sq = 0.35
	shk = maxf(shk, 1.0)
	burst(X, Y, 6, Color("ffe9a0"), 90.0)
	ring(X, Y, C_CREAM, 24.0)
	snd("bounce")


# an imp died (stomp, slam, wings)
func _kill(im: Dictionary) -> void:
	im.a = false
	combo += 1
	stomps += 1
	bcombo = maxi(bcombo, combo)
	years = mini(years + 1, START)
	var X: float = im.x
	var Y: float = im.y - cam
	burst(X, Y, 14, C_PURPLE, 160.0)
	ring(X, Y, C_PURPLE, 40.0)
	pop("+1 YEAR", X - 10.0, Y - 10.0, C_GREEN)
	score += (50 + 25 * (combo - 1)) * mult
	if combo >= 2:
		pop("COMBO x%d" % combo, X - 16.0, Y - 24.0, C_GOLD)
	mood = "angry"
	mt = 1.0
	shk = maxf(shk, 2.0)
	snd("stomp")
	# every 5 stomps earns a shield (blocks the next hit, automatically)
	if not shield_ready:
		shield_count += 1
		if shield_count >= SHIELD_STOMPS:
			shield_ready = true
			shield_count = 0
			banner("SHIELD READY! IT BLOCKS ONE HIT")
			snd("juice")


# you got hurt. n = years lost. from_a = true when it was the fire
func _hurt(n: int, from_a: bool) -> void:
	var X: float = ux
	var Y: float = py - cam
	if shield_ready:
		# the shield absorbs the hit and is used up
		shield_ready = false
		vy = -380.0
		inv = 1.0
		shk = 4.0
		burst(X, Y, 24, C_GREEN, 180.0)
		ring(X, Y, C_GREEN, 70.0)
		pop("SHIELD BLOCKED IT!", X - 40.0, Y - 18.0, C_GREEN)
		snd("juice")
		if from_a:
			abyss = py + 160.0
		return
	years -= n
	vy = -440.0 if from_a else -380.0
	inv = 1.2
	combo = 0
	shield_count = 0
	slam = false
	mood = "smug"
	mt = 1.5
	shk = 5.0
	fl = 0.8
	burst(X, Y, 30, C_RED, 220.0, 0.8)
	ring(X, Y, C_RED, 90.0)
	pop("-%d YEARS" % n, X - 20.0, Y - 24.0, C_RED, 16)
	if from_a:
		pop("BOUNCE BACK!", W / 2 - 48.0, H / 2, C_GOLD)
		abyss = py + 173.0
	snd("laugh" if from_a else "hurt")
	if years <= 0:
		years = 0
		_end(false)


func _collect(k: Dictionary) -> void:
	k.a = false
	var X: float = k.x
	var Y: float = k.y - cam
	var kind: String = k.k
	if kind == "coin":
		coins += 1
		score += 10 * mult
		pop("+1", X - 4.0, Y - 8.0, C_GOLD)
		snd("coin")
		if coins % 10 == 0:
			years = mini(years + 1, START)
			pop("+1 YEAR", X - 12.0, Y - 20.0, C_GREEN)
	elif kind == "soul":
		score += 100 * mult
		pop("+1 SOUL", X - 14.0, Y - 10.0, C_GOLD)
		snd("coin")
		if frenzy_t > 0.0:
			soul_meter += 1
			if soul_meter >= SOUL_FULL:
				# meter full: golden wings, +2 years, higher score multiplier
				soul_meter = 0
				mult = mini(mult + 1, 3)
				wing = maxf(wing, 2.5)
				inv = maxf(inv, 2.5)
				years = mini(years + 2, START)
				banner("GOLDEN WINGS!  SCORE x%d" % mult)
				snd("levelup")
				ring(X, Y, C_GOLD, 140.0)
				for i in 3:
					burst(randf_range(50.0, W - 50.0), randf_range(30.0, 110.0), 20, C_GOLD, 160.0, 0.8)
	elif kind == "hourglass":
		years = mini(years + 4, START)
		pop("+4 YEARS", X - 16.0, Y - 12.0, C_GREEN)
		snd("pickup")
	else:
		wing = 2.5
		pop("WINGS!", X - 14.0, Y - 12.0, C_CYAN)
		snd("pickup")
	burst(X, Y, 8, Color.WHITE, 110.0, 0.4)


# level = how high you have been. Each new level gives +3 years.
func _check_level() -> void:
	var n: int = mini(1 + int(best / LEVEL_PX), MAX_LEVEL)
	if n <= lvl:
		return
	lvl = n
	years = mini(years + 3, START)
	var tip: String = LEVEL_TIPS.get(lvl, "")
	if tip == "":
		banner("LEVEL %d   +3 YEARS" % lvl)
	else:
		banner("LEVEL %d: %s" % [lvl, tip])
		bt = 2.6
	ring(W / 2, H / 2, C_CYAN, 160.0)
	burst(W / 2, H / 2, 24, C_CYAN, 200.0, 0.8)
	snd("levelup")


# ====================================================================
#  DRAWING HELPERS  (rectangles, discs, rings, text - unchanged)
# ====================================================================


func rc(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


func ell(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	if rx < 0.5 or ry < 0.5:
		return
	var n := ceili(ry)
	for j in range(-n, n + 1):
		var u: float = 1.0 - float(j * j) / (ry * ry)
		if u < 0.0:
			continue
		var w: float = rx * sqrt(u)
		rc(cx - w, cy + j, 2.0 * w, 1.0, c)


func disc(cx: float, cy: float, q: float, c: Color) -> void:
	ell(cx, cy, q, q, c)


func ring_pts(cx: float, cy: float, q: float, c: Color, n := 28) -> void:
	for i in n:
		var a: float = float(i) / n * TAU
		rc(cx + cos(a) * q, cy + sin(a) * q, 2.0, 2.0, c)


# text with a 1px shadow. al: 0 left, 1 center, 2 right
func txt(s: String, X: float, Y: float, sz: int, c: Color, al := 0) -> void:
	var asc: float = font.get_ascent(sz)
	var p := Vector2(roundf(X), roundf(Y) + roundf(asc))
	var sh := Color(0, 0, 0, c.a)
	if al == 1:
		p.x -= 200.0
		draw_string(font, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_CENTER, 400.0, sz, sh)
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, 400.0, sz, c)
	elif al == 2:
		p.x -= 400.0
		draw_string(font, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_RIGHT, 400.0, sz, sh)
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_RIGHT, 400.0, sz, c)
	else:
		draw_string(font, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, sh)
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)


func _tex(tname: String, r: Rect2, mod := Color.WHITE) -> bool:
	if not textures.has(tname):
		return false
	var t: Texture2D = textures[tname]
	draw_texture_rect(t, r, false, mod)
	return true


# ====================================================================
#  BACKGROUND  (one calm change only: hell -> space as you climb)
# ====================================================================

func _draw_bg() -> void:
	var sk: float = clampf(best / 3600.0, 0.0, 1.0)   # 0 = hell, 1 = space
	var ta := Color8(58, 10, 20).lerp(Color8(2, 1, 10), sk)
	var tb := Color8(210, 81, 46).lerp(Color8(11, 7, 22), clampf(sk * 1.3, 0.0, 1.0))
	var n := 14
	var bh: float = H / n
	for i in n:
		rc(0, i * bh, W, bh + 1.0, ta.lerp(tb, float(i) / (n - 1)))
	if textures.has("bg_hell"):
		_tex("bg_hell", Rect2(0, 0, W, H), Color(1, 1, 1, 1.0 - sk))
	if textures.has("bg_space"):
		_tex("bg_space", Rect2(0, 0, W, H), Color(1, 1, 1, sk))

	# embers in hell, stars in space (slow, never stretched)
	for s in stars:
		var sy: float = fposmod(s.y - tt * 12.0 * s.d * (1.0 - sk) - cam * 0.12 * s.d, H)
		var al: float = (0.25 + 0.75 * s.d) * ((1.0 - sk) if sk < 0.5 else sk)
		var scol := Color("ffb347") if sk < 0.5 else Color.WHITE
		var sw: float = 2.0 if s.d > 0.7 else 1.0
		rc(s.x, sy, sw, 1.0 + (1.0 if s.d > 0.7 else 0.0), Color(scol, al))

	# hell skyline: only visible at the very start, scrolls away as you leave
	var alt: float = -cam - 150.0
	var by: float = H - 14.0 + alt * 0.25
	if by < H + 40.0 and sk < 1.0:
		var sil := Color(0.102, 0.02, 0.063, 1.0 - sk)
		for i in range(0, int(W), 4):
			var h: float = 14.0 + 9.0 * sin((i + alt * 0.1) * 0.06) + 6.0 * sin(i * 0.17)
			rc(i, by - h, 4, h + 40.0, sil)

	# frenzy = soft golden tint (the only background change). Wings = faint cyan.
	if frenzy_t > 0.0:
		rc(0, 0, W, H, Color(1.0, 0.85, 0.3, 0.07))
	if wing > 0.0:
		rc(0, 0, W, H, Color(0.4, 0.8, 1.0, 0.08))


# ====================================================================
#  CHARACTERS AND OBJECTS
# ====================================================================


func _draw_skull(X: float, Y: float, q: float, alive: bool) -> void:
	if not alive:
		disc(X, Y, q, Color(1, 1, 1, 0.25))
		return
	disc(X, Y, q, C_CREAM)
	rc(X - q * 0.5, Y + q * 0.5, q, q * 0.7, C_CREAM)
	rc(X - q * 0.5, Y - q * 0.2, q * 0.35, q * 0.4, C_DARK)
	rc(X + q * 0.15, Y - q * 0.2, q * 0.35, q * 0.4, C_DARK)


func _draw_death(cx: float, cy: float, r: float) -> void:
	var has_art: bool = textures.has("death_" + mood) or textures.has("death")
	if not has_art:
		disc(cx, cy - 1.0, r * 1.22, Color("1b1226"))
		rc(cx + r * 1.45, cy - r * 1.5, 2, r * 3.4, Color("6b4a2b"))
		for i in 11:
			rc(cx + r * 1.45 - i * 2.2, cy - r * 1.5 + i * i * 0.12, 3, 2, Color("cfd8e6"))
	# skull necklace BEHIND the face = your remaining life
	var lv: int = ceili(float(years) / 12.0)
	for i in 5:
		var a: float = 0.45 + (3.14 - 0.9) * i / 4.0
		_draw_skull(cx + cos(a) * r * 1.05, cy + r * 0.1 + sin(a) * r * 1.05, r * 0.25, i < lv)
	if has_art:
		var tn := "death_" + mood
		if not textures.has(tn):
			tn = "death"
		_tex(tn, Rect2(cx - r * 1.3, cy - r * 1.3, r * 2.6, r * 2.6))
		return
	var tint: Color = C_CREAM
	if mood == "sweat":
		tint = Color("cfe6ff")
	elif mood == "angry":
		tint = Color("ffb0a0")
	disc(cx, cy, r, tint)
	rc(cx - r * 0.5, cy + r * 0.6, r, r * 0.5, tint)
	for s in [-1, 1]:
		var ex: float = cx + s * r * 0.42
		var ey: float = cy - r * 0.1
		disc(ex, ey, r * 0.26, C_DARK)
		if mood == "angry":
			disc(ex, ey, r * 0.1, Color("ff3030"))
			rc(ex - r * 0.25, ey - r * 0.45, r * 0.5, 2, C_DARK)
		if mood == "smug":
			rc(ex - r * 0.3, ey - r * 0.3, r * 0.6, r * 0.28, tint)
	if mood == "smug":
		rc(cx - r * 0.3, cy + r * 0.65, r * 0.6, 2, C_DARK)
	elif mood == "sweat":
		rc(cx - r * 0.3, cy + r * 0.75, r * 0.6, 2, C_DARK)
		disc(cx + r * 0.9, cy - r * 0.5 + fmod(tt * 14.0, r * 0.4), r * 0.12, Color("6ab0ff"))
	elif mood == "angry":
		rc(cx - r * 0.3, cy + r * 0.8, r * 0.6, 2, C_DARK)
		rc(cx - r * 0.3, cy + r * 0.7, 2, 2, C_DARK)
		rc(cx + r * 0.3 - 2.0, cy + r * 0.7, 2, 2, C_DARK)


func _draw_abyss() -> void:
	var ay: float = abyss - cam
	if ay > H + 90.0:
		return
	# Death floats on the fire; his necklace of skulls = your years left
	_draw_death(W / 2 + sin(tt * 0.7) * 73.0, ay - 3.0 + sin(tt * 2.0) * 3.0, 33.0)
	if textures.has("abyss"):
		_tex("abyss", Rect2(0, ay - 8.0, W, maxf(H - ay + 68.0, 12.0)))
		return
	rc(0, ay, W, H - ay + 60.0, Color("1a0508"))
	for i in 6:
		rc(0, ay - i * 5.0, W, 5, Color(1.0, 0.3, 0.1, 0.07 * (6 - i)))
	for i in range(0, int(W), 4):
		var fh: float = 3.0 + absf(sin(tt * 4.0 + i * 0.4)) * 5.0 + sin(tt * 3.0 + i * 0.06) * 2.0
		var fc := Color("e8602c") if i % 8 != 0 else Color("ffb347")
		rc(i, ay - fh, 4, fh + 3.0, fc)


func _draw_plat(p: Dictionary) -> void:
	var y: float = p.y - cam
	if y < -20.0 or y > H + 10.0:
		return
	var k: String = p.k
	var X: float = p.x
	var w: float = p.w
	var tn := "spring" if k == "s" else "platform"
	if textures.has(tn):
		var mod := Color.WHITE
		if k == "f":
			mod = Color(1.0, 0.75, 0.6, 0.9)
		elif k == "m":
			mod = Color(0.65, 0.9, 1.0)
		_tex(tn, Rect2(roundf(X), roundf(y) - 2.0, roundf(w), 10.0), mod)
		return
	var c0 := Color("f4ecd8")
	var c1 := Color("9a8a78")
	var c2 := Color("4a3a40")
	if k == "f":
		c0 = Color("c9a070")
		c1 = Color("8a6a40")
		c2 = Color("4a3020")
	elif k == "m":
		c0 = Color("9fe9ff")
		c1 = Color("3a7fb0")
		c2 = Color("1a3a58")
	elif k == "s":
		c0 = Color("6dffa8")
		c1 = Color("2fa860")
		c2 = Color("145030")
	rc(X, y, w, 2, c0)
	rc(X, y + 2, w, 4, c1)
	rc(X, y + 6, w, 2, c2)
	for i in range(8, int(w), 10):
		rc(X + i, y + 2, 1, 4, c2)
	if k == "s":
		var m: float = X + w / 2.0
		for i in 3:
			rc(m - 4 + (i % 2) * 2, y - 2 - i * 2, 8, 1, C_CREAM)
	if k == "f":
		rc(X + w * 0.4, y, 1, 6, C_DARK)
		rc(X + w * 0.7, y + 1, 1, 5, C_DARK)
	if k == "m":
		rc(X + 2, y + 3, 3, 1, c0)
		rc(X + w - 5, y + 3, 3, 1, c0)


func _draw_imp(im: Dictionary) -> void:
	var y: float = im.y - cam + sin(tt * 4.0 + im.ph) * 2.0
	if y < -30.0 or y > H + 30.0:
		return
	var X: float = im.x
	if _tex("imp", Rect2(X - 12.0, y - 14.0, 24.0, 24.0)):
		return
	# built-in imp: purple body, little horns, yellow eyes
	var hc2 := Color("5a1a9a")
	rc(X - 8, y - 10, 3, 6, hc2)
	rc(X + 5, y - 10, 3, 6, hc2)
	rc(X - 6, y - 14, 2, 4, hc2)
	rc(X + 4, y - 14, 2, 4, hc2)
	disc(X, y, 8, Color("8a2be2"))
	rc(X - 4, y - 3, 3, 3, Color("ffe14d"))
	rc(X + 1, y - 3, 3, 3, Color("ffe14d"))
	rc(X - 3, y + 3, 6, 2, C_DARK)


# pickups: coin (gold), hourglass (green, +4 years), wings (cyan, short flight)
func _draw_pick(k: Dictionary) -> void:
	var y: float = k.y - cam + sin(tt * 4.0 + k.ph) * 2.0
	if y < -20.0 or y > H + 20.0:
		return
	var X: float = k.x
	var kind: String = k.k
	var c: Color = C_GOLD
	if kind == "hourglass":
		c = C_GREEN
	elif kind == "wings":
		c = C_CYAN
	elif kind == "soul":
		c = Color("fff2a8")
	var gr: float = 7.0 if kind == "coin" else 10.0
	disc(X, y, gr, Color(c, 0.22 + 0.1 * sin(tt * 6.0)))

	var sz := Vector2(16, 16)
	if kind == "coin":
		sz = Vector2(12, 12)
	if _tex(kind, Rect2(X - sz.x / 2.0, y - sz.y / 2.0, sz.x, sz.y)):
		return

	if kind == "coin":
		var cw: float = absf(cos(tt * 4.0 + k.ph)) * 4.0 + 1.0
		ell(X, y, cw, 5, C_GOLD)
		rc(X - cw / 2.0, y - 3, 1, 5, Color("fff6b0"))
	elif kind == "hourglass":
		rc(X - 5, y - 7, 10, 2, c)
		rc(X - 5, y + 5, 10, 2, c)
		for j in 5:
			rc(X - (5 - j), y - 5 + j, 2 * (5 - j) + 1, 1, Color("c8ffd8"))
			rc(X - j, y + j, 2 * j + 1, 1, c)
	elif kind == "soul":
		disc(X, y, 5, Color(1.0, 0.95, 0.6, 0.95))
		disc(X, y - 1, 2, Color.WHITE)
		rc(X - 1, y + 4, 2, 4, Color(1.0, 0.9, 0.5, 0.6))
		rc(X, y + 8, 1, 3, Color(1.0, 0.9, 0.5, 0.35))
	else:
		for d in [-1, 1]:
			for i in 6:
				rc(X + d * (1 + i * 1.4) - 1, y - 3 - (i - 2 if i > 2 else 0) + i * 0.5, 2, 4, Color.WHITE if i % 2 == 1 else c)


func _draw_acc(X: float, Y: float, ry: float) -> void:
	var a: String = HATS[skin_hat]
	var t: float = Y - ry
	if a == "halo":
		rc(X - 6, t - 6, 12, 2, C_GOLD)
		rc(X - 7, t - 5, 1, 1, C_GOLD)
		rc(X + 6, t - 5, 1, 1, C_GOLD)
	elif a == "horns":
		for d in [-1, 1]:
			rc(X + d * 5 - 1, t - 4, 2, 5, C_RED)
			rc(X + d * 6 - 1, t - 6, 2, 3, C_RED)
	elif a == "crown":
		rc(X - 6, t - 3, 12, 4, C_GOLD)
		for d in [-5, -1, 3]:
			rc(X + d, t - 6, 2, 3, C_GOLD)
	elif a == "cap":
		rc(X - 6, t - 2, 12, 4, Color("3a7fff"))
		rc(X - 8, t + 1, 6, 1, Color("3a7fff"))
	elif a == "shades":
		rc(X - 6, Y - 3, 12, 3, C_DARK)
		rc(X - 5, Y - 2, 3, 1, C_CYAN)
		rc(X + 2, Y - 2, 3, 1, C_CYAN)


# the soul itself (also used by the customize preview)
func _draw_me(X: float, Y: float, rx: float, ry: float) -> void:
	var bs: String = BODY_COLS[skin_body]
	var gs: String = GLOW_COLS[skin_glow]
	var body := Color(bs)
	var glow := Color(gs)
	ell(X, Y, rx * 1.35, ry * 1.35, Color(glow, 0.2))
	if textures.has("player"):
		_tex("player", Rect2(roundf(X - rx * 1.5), roundf(Y - ry * 1.5), roundf(rx * 3.0), roundf(ry * 3.0)))
	else:
		ell(X, Y, rx, ry, body)
		for i in 4:
			var w: float = rx * 1.6 * (1.0 - i / 4.0)
			rc(X - w / 2.0 + sin(tt * 8.0 + i) * 2.0, Y + ry + i * 3 - 1, w, 3, body)
		rc(X - 4, Y - 2, 2, 3, C_DARK)
		rc(X + 2, Y - 2, 2, 3, C_DARK)
		rc(X - 2, Y + 3, 4, 1, C_DARK)
	_draw_acc(X, Y, ry)


func _draw_player() -> void:
	var sy: float = py - cam
	var n := trail.size()
	var gs: String = GLOW_COLS[skin_glow]
	# short soft trail in your glow colour
	for i in n:
		var tp: Vector2 = trail[i]
		var rad: float = PR * float(i) / n * 0.8
		var tc := Color(gs)
		tc.a = 0.25
		disc(tp.x, tp.y - cam, rad, tc)
	# flicker while invincible
	if inv > 0.0 and wing <= 0.0 and int(tt * 20.0) % 2 == 0:
		return
	var s: float = clampf(absf(vy) / 770.0, 0.0, 0.3)
	var rx: float = PR * (1.0 - s + sq)
	var ry: float = PR * (1.0 + s - sq)
	var X: float = ux
	if slam:
		rc(X - 1, sy - PR - 24.0, 2, 22, C_GOLD)
	# wings blink during their last 0.8 s = a warning that flight ends
	if wing > 0.0 and (wing > 0.8 or int(tt * 10.0) % 2 == 0):
		var f: float = sin(tt * 18.0) * 3.0
		var wc := Color("d8f2ff")
		for d in [-1, 1]:
			for i in 10:
				rc(X + d * (PR + i * 1.4) - 1, sy - i * 0.8 + f * i / 10.0, 2, 3 + i * 0.5, wc)
	# shield = a green bubble around you
	if shield_ready:
		disc(X, sy, 12.0, Color(C_GREEN, 0.15))
		ring_pts(X, sy, 12.0 + sin(tt * 5.0), Color(C_GREEN, 0.9), 24)
	_draw_me(X, sy, rx, ry)


# ====================================================================
#  SCREENS
# ====================================================================

func _draw() -> void:
	var o := Vector2.ZERO
	if shk > 0.0:
		o = Vector2(roundf(randf_range(-shk, shk)), roundf(randf_range(-shk, shk)))
	draw_set_transform(o, 0.0, Vector2.ONE)
	_draw_bg()
	if state == State.TITLE:
		_draw_title()
	elif state == State.CUSTOM:
		_draw_custom()
	else:
		_draw_game()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if crt:
		_draw_crt()


# the whole game explained in 4 lines
func _draw_title() -> void:
	_draw_death(W / 2, 62.0, 17.0)
	txt("SOUL BOUNCE", W / 2, 4, 24, C_RED, 1)
	rc(14, 88, W - 28, 76, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(14, 88, W - 28, 76), Color(0.478, 0.31, 0.69, 0.9), false, 1.0)
	txt("ESCAPE DEATH: CLIMB 1800 KM", W / 2, 92, 8, C_GOLD, 1)
	txt("MOVE: MOUSE OR ARROW KEYS", W / 2, 106, 8, C_CREAM, 1)
	txt("LAND ON IMPS FROM ABOVE: +1 YEAR", W / 2, 117, 8, C_GREEN, 1)
	txt("TOUCH IMPS OR THE FIRE: LOSE YEARS", W / 2, 128, 8, C_RED, 1)
	txt("CLICK OR SPACE: SLAM DOWN", W / 2, 139, 8, C_CYAN, 1)
	txt("M MUSIC   P PAUSE   F FULLSCREEN   TAB LOOK", W / 2, 151, 8, Color("cfc6b4"), 1)
	if best_km > 0:
		txt("BEST %d KM   SCORE %d" % [best_km, best_score], W / 2, 172, 8, C_CYAN, 1)
	if int(tt * 2.0) % 2 == 0:
		txt("CLICK OR SPACE TO START", W / 2, 198, 8, Color.WHITE, 1)


func _draw_custom() -> void:
	rc(0, 0, W, H, Color(0, 0, 0, 0.6))
	txt("CUSTOMIZE", W / 2, 14, 16, Color.WHITE, 1)
	draw_set_transform(Vector2(W * 0.5, 84.0), 0.0, Vector2(3, 3))
	_draw_me(0.0, 0.0, PR, PR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var hat: String = HATS[skin_hat]
	txt("1  BODY COLOR", W / 2, 128, 8, C_CREAM, 1)
	txt("2  GLOW COLOR", W / 2, 140, 8, C_CREAM, 1)
	txt("3  HAT: " + hat.to_upper(), W / 2, 152, 8, C_CREAM, 1)
	txt("OWN FACE: PUT player.png IN res://art", W / 2, 170, 8, C_CYAN, 1)
	txt("TAB OR ESC: BACK", W / 2, 190, 8, C_GOLD, 1)


# the golden crack that flashes for one second when a rift opens
func _draw_rift() -> void:
	if rift <= 0.0:
		return
	var a: float = clampf(rift, 0.0, 1.0)
	rc(0, 0, W, H, Color(1.0, 0.9, 0.5, a * 0.15))
	for i in 14:
		var nx: float = W / 2 + sin(i * 2.7 + 1.3) * 26.0
		rc(nx - 1.0, i * 16.0, 2.0, 17.0, Color(1, 1, 1, a))


# Death's hand: red warning column first, then a bone-coloured slam
func _draw_hands() -> void:
	for h in hands:
		var X: float = h.x
		if h.t < HAND_WARN:
			var k: float = h.t / HAND_WARN
			var blink: float = 1.0 if int(h.t * 10.0) % 2 == 0 else 0.6
			rc(X - 22, 0, 44, H, Color(1.0, 0.15, 0.2, (0.10 + 0.20 * k) * blink))
			rc(X - 22, 0, 1, H, Color(1.0, 0.3, 0.3, 0.7))
			rc(X + 21, 0, 1, H, Color(1.0, 0.3, 0.3, 0.7))
			txt("!", X, 24, 16, C_RED, 1)
		else:
			var fade: float = clampf(1.0 - (h.t - HAND_WARN) / 0.4, 0.0, 1.0)
			rc(X - 20, 0, 40, H, Color(C_CREAM, 0.85 * fade))
			for i in range(-12, 13, 8):
				rc(X + i, 0, 2, H, Color(C_DARK, 0.8 * fade))


func _draw_game() -> void:
	# draw order = back to front
	_draw_abyss()
	for p in plats:
		_draw_plat(p)
	for k in picks:
		if k.a:
			_draw_pick(k)
	for im in imps:
		if im.a:
			_draw_imp(im)
	_draw_player()

	for r in rings:
		var rk: float = 1.0 - r.l / 0.4
		var rcol: Color = r.c
		ring_pts(r.x, r.y, 3.0 + (r.mx - 3.0) * rk, Color(rcol, 1.0 - rk), 36)
	for p in parts:
		var pa: float = clampf(p.l / p.f, 0.0, 1.0)
		var pcol: Color = p.c
		var ps: float = p.s * pa
		rc(p.x, p.y, ps, ps, Color(pcol, pa))
	for q in pops:
		var qa: float = clampf(q.l / 0.9, 0.0, 1.0)
		var qcol: Color = q.c
		txt(q.s, q.x, q.y - (1.0 - qa) * 20.0, q.sz, Color(qcol, qa))

	_draw_hands()
	_draw_rift()
	_draw_hud()

	if fl > 0.0:
		rc(0, 0, W, H, Color(1, 0.1, 0.1, fl * 0.25))

	if paused:
		rc(0, 0, W, H, Color(0, 0, 0, 0.6))
		txt("PAUSED", W / 2, 90, 16, Color.WHITE, 1)
		txt("P OR ESC TO RESUME", W / 2, 116, 8, C_CREAM, 1)

	if state == State.OVER:
		rc(0, 0, W, H, Color(0, 0, 0, 0.65))
		if won:
			txt("YOU ESCAPED DEATH", W / 2, 50, 16, C_GOLD, 1)
			txt("YOU REACHED THE TOP: %d KM" % _km(), W / 2, 80, 8, C_CREAM, 1)
		else:
			txt("DEATH CLAIMED YOUR SOUL", W / 2, 50, 16, C_RED, 1)
			txt("YOU REACHED %d KM" % _km(), W / 2, 80, 8, C_CREAM, 1)
		txt("SCORE %d    BEST %d" % [score, best_score], W / 2, 96, 8, C_GOLD, 1)
		txt("IMPS %d   BEST COMBO %d   COINS %d   LEVEL %d" % [stomps, bcombo, coins, lvl], W / 2, 110, 8, C_CREAM, 1)
		txt("BEST %d KM" % best_km, W / 2, 126, 8, C_CYAN, 1)
		if od <= 0.0 and int(tt * 2.0) % 2 == 0:
			txt("CLICK TO PLAY AGAIN", W / 2, 160, 8, Color.WHITE, 1)


# A short tip at the bottom, only while it is useful
func _hint() -> String:
	if frenzy_t > FRENZY_TIME - 4.0:
		return "CATCH THE FALLING GOLDEN SOULS!"
	if play_t < 6.0:
		return "MOVE MOUSE TO STEER. BOUNCING IS AUTOMATIC!"
	if stomps == 0 and play_t < 60.0:
		for im in imps:
			var iy: float = im.y - cam
			if im.a and iy > 10.0 and iy < H - 30.0:
				return "LAND ON TOP OF AN IMP TO STOMP IT!"
	return ""


func _draw_hud() -> void:
	# top centre: your life
	var yc: Color = C_RED if years <= 10 else C_CREAM
	txt("YEARS LEFT", W / 2, 3, 8, yc, 1)
	txt(str(years), W / 2, 13, 16, yc, 1)
	txt("SCORE %d" % score, W - 6, 4, 8, C_GOLD, 2)

	# left column: level, progress to next level, altitude, coins
	txt("LEVEL %d/%d" % [lvl, MAX_LEVEL], 6, 4, 8, C_GOLD)
	var pr: float = 1.0 if lvl >= MAX_LEVEL else fmod(best, LEVEL_PX) / LEVEL_PX
	rc(6, 15, 56, 3, Color("3a2a50"))
	rc(6, 15, 56.0 * pr, 3, C_GOLD)
	txt("ALT %d KM" % _km(), 6, 22, 8, C_CYAN)
	txt("COINS %d" % coins, 6, 33, 8, C_GOLD)
	if wing > 0.0:
		txt("WINGS %.1f" % wing, 6, 44, 8, C_CYAN)
	if frenzy_t > 0.0:
		# top centre: time left (gold bar) and souls caught (cyan bar)
		txt("SOUL FRENZY   SCORE x%d" % mult, W / 2, 33, 8, C_GOLD, 1)
		rc(W / 2 - 50, 43, 100, 3, Color("3a2a50"))
		rc(W / 2 - 50, 43, 100.0 * frenzy_t / FRENZY_TIME, 3, C_GOLD)
		rc(W / 2 - 50, 48, 100, 3, Color("3a2a50"))
		rc(W / 2 - 50, 48, 100.0 * soul_meter / SOUL_FULL, 3, C_CYAN)
	if last_stand:
		txt("DEATH'S LAST STAND", W - 6, 14, 8, C_RED, 2)

	# right edge: climb meter. white = you, red = Death, gold = the top
	var mx := W - 10.0
	var m0 := 40.0
	var m1 := H - 20.0
	rc(mx - 1, m0, 2, m1 - m0, Color("4a3a60"))
	disc(mx, m0, 3, C_GOLD)
	disc(mx, m1 + (m0 - m1) * clampf(best / GOAL, 0.0, 1.0), 3, Color("e8f6ff"))
	disc(mx, m1 + (m0 - m1) * clampf(-abyss / GOAL, 0.0, 1.0), 3, C_RED)

	# bottom left: shield. 5 pips fill up as you stomp imps
	var sy0 := H - 26.0
	if shield_ready:
		var sc: Color = Color.WHITE if int(tt * 6.0) % 2 == 1 else C_GREEN
		txt("SHIELD READY!", 6, sy0, 8, sc)
	else:
		txt("STOMP IMPS = SHIELD", 6, sy0, 8, C_CREAM)
	for i in SHIELD_STOMPS:
		var on: bool = shield_ready or i < shield_count
		rc(6 + i * 9, sy0 + 11.0, 7, 5, C_GREEN if on else Color("3a2a50"))

	# banner (level-ups, shield ready...) and the helper hint
	if bt > 0.0:
		txt(ban, W / 2, 58, 8, Color(1.0, 0.95, 0.63, clampf(bt / 0.4, 0.0, 1.0)), 1)
	if state == State.PLAY:
		var hint: String = _hint()
		if hint != "":
			txt(hint, W / 2, H - 14.0, 8, C_CREAM, 1)


func _draw_crt() -> void:
	for sy in range(0, int(H), 3):
		rc(0, sy, W, 1, Color(0, 0, 0, 0.2))
	for i in 6:
		var a: float = 0.07 * (6 - i)
		rc(0, i * 3.0, W, 3, Color(0, 0, 0, a))
		rc(0, H - (i + 1) * 3.0, W, 3, Color(0, 0, 0, a))
		rc(i * 3.0, 0, 3, H, Color(0, 0, 0, a))
		rc(W - (i + 1) * 3.0, 0, 3, H, Color(0, 0, 0, a))
