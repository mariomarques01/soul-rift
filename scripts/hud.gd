class_name Hud extends Control
## Tudo que aparece na missão e a leitura de toque, teclado e mouse.

const B := { # deslocamento a partir do canto inferior direito, raio
	fire = [Vector2(-170, -165), 64.0], melee = [Vector2(-308, -92), 44.0], dodge = [Vector2(-66, -78), 46.0], reload = [Vector2(-62, -196), 32.0],
	blink = [Vector2(-318, -208), 42.0], burst = [Vector2(-232, -304), 42.0], demon = [Vector2(-106, -312), 46.0], use = [Vector2(-462, -138), 56.0] }
const KEYS := { melee = "F", dodge = "ESPAÇO", reload = "R", blink = "Q", burst = "E", demon = "G", use = "C" }
var player: Player
var mission: Mission
var touch := false
var fb: Font = load("res://assets/fonts/Rajdhani-Bold.ttf")
var ft: Font = load("res://assets/fonts/Cinzel.ttf")
const NONE := -0x7fffffff # nenhum dedo: há navegadores que numeram toques com negativos
var stick_id := NONE
var stick_o := Vector2.ZERO
var stick_p := Vector2.ZERO
var look_id := NONE
var btn_ids := {}          # índice do toque -> botão
var down := {}
var toasts: Array = []
var ttl := ["", "", 0.0]
var place_t := 0.0
var place_s := ""
var glitch := 0.0
var warn_a := 0.0
var warn_t := 0.0
var unlock_t := 0.0
var unlock_p := ""
var fade_v := 1.0
var fade_to := 0.0
var fade_sp := 1.5
var overlay: ColorRect
var om: ShaderMaterial
var pause: Control
var hp_s := 1.0
var captured_mouse := false
var bot := false
var t := 0.0
var lie := 0.0            # susto: a barra de vida mente
var fourth := ""          # susto: a entidade mexe na interface
var fourth_t := 0.0
var fps_low := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; touch = DisplayServer.is_touchscreen_available()
	overlay = ColorRect.new(); overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT); overlay.mouse_filter = MOUSE_FILTER_IGNORE; overlay.show_behind_parent = true; om = ShaderMaterial.new(); om.shader = load("res://shaders/screen.gdshader"); overlay.material = om; add_child(overlay)
	pause = PauseMenu.new(); pause.hud = self; pause.visible = false; get_parent().add_child.call_deferred(pause)
	if not touch: _mouse(true)

func _mouse(on: bool) -> void:
	if touch or bot or DisplayServer.get_name() == "headless": return
	captured_mouse = on; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
func _exit_tree() -> void: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT or w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_WM_GO_BACK_REQUEST: open_pause()

func open_pause() -> void:
	if bot or mission.over or not is_inside_tree() or get_tree().paused: return
	btn_ids.clear(); down.clear(); stick_id = NONE; look_id = NONE; pause.open(); get_tree().paused = true; _mouse(false)
func close_pause() -> void: pause.visible = false; get_tree().paused = false; _mouse(true)

func pos_of(b: String) -> Vector2: return size + B[b][0] * Game.opt.scale
func rad(b: String) -> float: return B[b][1] * Game.opt.scale
func shown(b: String) -> bool:
	match b:
		"blink": return Game.power_lv.blink > 0
		"burst": return Game.power_lv.burst > 0
		"demon": return player.corruption >= 76 and player.demon <= 0
		"use": return player.weak_target != null or not mission.cur.is_empty()
	return true
func release_use() -> void:
	down.erase("use")

func _input(e: InputEvent) -> void:
	if get_tree().paused: return
	if e is InputEventScreenTouch:
		touch = true; var p: Vector2 = e.position
		if e.pressed:
			if p.distance_to(Vector2(size.x - 44, 44)) < 40: open_pause(); return
			for b in B:
				if shown(b) and p.distance_to(pos_of(b)) < rad(b) * 1.18: btn_ids[e.index] = b; down[b] = true; return
			if p.x < size.x * .45:
				stick_id = e.index; stick_o = p; stick_p = p # o toque novo sempre assume: se um "soltar" se perder, o analógico não trava
			else: look_id = e.index
		else:
			if e.index == stick_id: stick_id = NONE
			if e.index == look_id: look_id = NONE
			if btn_ids.has(e.index): down.erase(btn_ids[e.index]); btn_ids.erase(e.index)
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			stick_p = e.position; var d := stick_p - stick_o; if d.length() > 85: stick_o = stick_p - d.normalized() * 85
		elif e.index == look_id or btn_ids.get(e.index, "") in ["fire", "use"]: _look(e.relative * .0052)
	elif e is InputEventMouseMotion and captured_mouse: _look(e.relative * .0026)
	elif e is InputEventMouseButton and e.pressed and not touch and not captured_mouse: _mouse(true)
	elif e.is_action_pressed("ui_cancel"): open_pause()

func _look(d: Vector2) -> void:
	if player.locked or player.dead: return
	# a mira freia um pouco sobre o alvo
	player.look(d * Game.opt.sens * (1.0 - .35 * Game.opt.assist if player.target else 1.0))

func _read() -> void:
	var c: Dictionary = player.cmd; var mv := Vector2.ZERO
	if stick_id != NONE: var d := (stick_p - stick_o) / 75.0; mv = d.limit_length(1) if d.length() > .14 else Vector2.ZERO
	var k := func(x): return Input.is_physical_key_pressed(x)
	mv += Vector2(int(k.call(KEY_D)) - int(k.call(KEY_A)), int(k.call(KEY_S)) - int(k.call(KEY_W))); c.move = mv.limit_length(1)
	c.fire = down.has("fire") or (captured_mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)); c.melee = down.has("melee") or k.call(KEY_F) or (captured_mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	c.dodge = down.has("dodge") or k.call(KEY_SPACE); c.reload = down.has("reload") or k.call(KEY_R); c.blink = down.has("blink") or k.call(KEY_Q); c.burst = down.has("burst") or k.call(KEY_E); c.demon = down.has("demon") or k.call(KEY_G); c.use = down.has("use") or k.call(KEY_C)

func toast(s: String, c := Color(.91, .93, .98), dur := 4.0) -> void:
	if toasts.size() > 1: toasts.pop_front()
	toasts.append({ s = s, c = c, t = 0.0, d = dur })
func title(a: String, b: String) -> void: ttl = [a, b, 3.6]
func place(s: String) -> void: place_s = s; place_t = 2.6
func unlock(p: String) -> void: unlock_p = p; unlock_t = 5.0
func warn_from(f: Node3D) -> void: var d := f.global_position - player.global_position; warn_a = atan2(d.x, -d.z) + player.yaw; warn_t = .9
func fade(v: float, dur: float) -> void: fade_to = v; fade_sp = 1.0 / dur

func _physics_process(_dt: float) -> void: if not bot: _read()
func _process(dt: float) -> void:
	t += dt; lie = maxf(0, lie - dt); fourth_t = maxf(0, fourth_t - dt); glitch = maxf(0, glitch - dt); warn_t = maxf(0, warn_t - dt); unlock_t = maxf(0, unlock_t - dt); place_t = maxf(0, place_t - dt); ttl[2] = maxf(0, ttl[2] - dt); fade_v = move_toward(fade_v, fade_to, dt * fade_sp)
	for x in toasts.duplicate(): x.t += dt; if x.t > x.d: toasts.erase(x)
	hp_s = lerpf(hp_s, _hp() / player.hp_max, minf(1, dt * 4))
	om.set_shader_parameter("corruption", player.corruption / 100); om.set_shader_parameter("hurt", player.hurt_fx); om.set_shader_parameter("low", 1.0 if player.hp < player.hp_max * .3 else 0.0); om.set_shader_parameter("demon", clampf(player.demon, 0, 1)); queue_redraw()

func _hp() -> float: return player.hp * (.06 if lie > .3 else 1.0)

func _fourth() -> void:
	var a := clampf((3.4 - fourth_t) * 5, 0, 1); var c := size / 2
	if fourth == "hour":
		var h := Time.get_time_dict_from_system(); draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .82 * a)); _txt(c, "%02d:%02d" % [h.hour, h.minute], 90, Color(.9, .92, 1, a), HORIZONTAL_ALIGNMENT_CENTER, ft); if fourth_t < 2.2: _txt(c + Vector2(0, 60), "por que você ainda está acordado?", 27, Color(Game.COL.evil, a), HORIZONTAL_ALIGNMENT_CENTER)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .68 * a)); draw_rect(Rect2(c - Vector2(300, 95), Vector2(600, 190)), Color(.03, .04, .08, .97 * a)); draw_rect(Rect2(c - Vector2(300, 95), Vector2(600, 190)), Color(.5, .55, .8, .6 * a), false, 2)
	var late := fourth_t < 1.7
	if fourth == "save": _txt(c - Vector2(0, 25), "Apagando seu progresso..." if not late else "brincadeira.", 31, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER); _bar(c + Vector2(-220, 15), 440, 14, clampf((3.4 - fourth_t) / 1.7, 0, .99), Game.COL.evil); if late: _txt(c + Vector2(0, 68), "eu não faria isso com você. ainda.", 22, Game.COL.evil, HORIZONTAL_ALIGNMENT_CENTER)
	else: _txt(c - Vector2(0, 20), "PAUSA", 40, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, ft); _txt(c + Vector2(0, 40), "CONTINUAR" if not late else "você não apertou pausa. fui eu.", 27, Color(.8, .85, 1, a) if not late else Game.COL.evil, HORIZONTAL_ALIGNMENT_CENTER)

func _txt(p: Vector2, s: String, fs: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, f: Font = null, out := 5) -> void:
	var fo := f if f else fb; var w := fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x; var x := p.x - (w / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
	draw_string_outline(fo, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out, Color(0, 0, 0, .65 * c.a)); draw_string(fo, Vector2(x, p.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
func _bar(p: Vector2, w: float, h: float, v: float, c: Color, ghost := -1.0) -> void:
	var sk := h * .6; var q := func(a: float, b: float): return PackedVector2Array([p + Vector2(a * w + sk, 0), p + Vector2(b * w + sk, 0), p + Vector2(b * w, h), p + Vector2(a * w, h)])
	draw_colored_polygon(q.call(0, 1), Color(.02, .03, .07, .72)); if ghost > v + .004: draw_colored_polygon(q.call(v, ghost), Color(1, 1, 1, .55))
	if v > .005: draw_colored_polygon(q.call(0, v), c); draw_line(p + Vector2(sk, 1), p + Vector2(v * w + sk, 1), c.lightened(.5), 2)

func _draw() -> void:
	if fade_v < .99: _hud()
	if fourth_t > 0: _fourth()
	if fade_v > .001: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, .01, fade_v))
	if ttl[2] > 0 and ttl[0] != "": # título por cima do escurecimento
		var a := clampf(ttl[2], 0, 1) * clampf((3.6 - ttl[2]) * 2, 0, 1); var c := Vector2(size.x / 2, size.y * .3); _txt(c, ttl[0], 54, Color(.95, .96, 1, a), HORIZONTAL_ALIGNMENT_CENTER, ft, 10); var w := 230 * clampf((3.6 - ttl[2]) * 1.4, 0, 1)
		draw_line(c + Vector2(-w, 20), c + Vector2(w, 20), Color(Game.COL.rift, a), 2); _txt(c + Vector2(0, 50), ttl[1], 24, Color(.72, .78, .95, a), HORIZONTAL_ALIGNMENT_CENTER)

func _hud() -> void:
	var W := size.x; var H := size.y; var p := player; var j := Vector2(randf_range(-6, 6), randf_range(-3, 3)) if glitch > 0 else Vector2.ZERO; var x := 34.0 + j.x
	# vida, energia e corrupção
	_bar(Vector2(x, 26 + j.y), 290, 20, _hp() / p.hp_max, Color("e8eefc") if _hp() > p.hp_max * .3 else Game.COL.evil, hp_s); _txt(Vector2(x + 308, 43 + j.y), str(int(ceil(_hp()))), 22, Color.WHITE)
	_bar(Vector2(x - 6, 51 + j.y), 226, 11, p.energy / p.energy_max, Game.COL.tech)
	var ct := Game.corruption_tier(p.corruption); var cc: Color = [Color("7d7fb8"), Color("8b6bff"), Game.COL.rift, Color("e04bff"), Game.COL.evil][ct]; if p.demon > 0: cc = Game.COL.evil
	_bar(Vector2(x - 10, 67 + j.y), 226, 11, p.corruption / 100 if p.demon <= 0 else p.demon / Player.DEMON_TIME, cc)
	for m in [.26, .51, .76]: draw_line(Vector2(x - 10 + 226 * m + 6, 66 + j.y), Vector2(x - 10 + 226 * m, 79 + j.y), Color(0, 0, 0, .8), 2)
	_txt(Vector2(x + 226, 79 + j.y), "TRANSFORMADO" if p.demon > 0 else "VULNERÁVEL" if p.crash > 0 else ["HUMANO", "DESPERTO", "VOZES", "NO LIMITE", "ENTIDADE"][ct], 17, cc.lightened(.3))
	_txt(Vector2(x - 8, 112), mission.objective, 21, Color(.86, .89, .97)); _txt(Vector2(x - 8, 138), "%d cr" % mission.loot.credits, 19, Game.COL.gold); _txt(Vector2(x + 72, 138), "%d essência" % mission.loot.essence, 19, Game.COL.soul)
	_map(W)
	# mira
	var c := size / 2; var on := p.target != null; var col := Game.COL.soul if on and p.target.weak else Game.COL.evil if on else Color(1, 1, 1, .8); var g := 9.0 + p.fire_t * 40
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(c + d * g, c + d * (g + 8), Color(0, 0, 0, .5), 5); draw_line(c + d * g, c + d * (g + 8), col, 2.5)
	draw_circle(c, 2, col); if p.reload_t > 0: draw_arc(c, 26, -PI / 2, -PI / 2 + TAU * (1 - p.reload_t / p.wdata().reload), 32, Color.WHITE, 3, true)
	_foes(c); _buttons(); _messages(W, H)
	if mission.boss and mission.boss.spawn_t < 1: var b := mission.boss; var bw := 460.0; _txt(Vector2(W / 2, 40), "O COVEIRO", 24, Color(.93, .96, 1), HORIZONTAL_ALIGNMENT_CENTER, ft); _bar(Vector2(W / 2 - bw / 2, 50), bw, 13, maxf(0, b.hp / b.hp_max), Game.COL.soul if b.exposed > 0 else Color("c7323c")); for m in [.34, .67]: draw_line(Vector2(W / 2 - bw / 2 + bw * m, 48), Vector2(W / 2 - bw / 2 + bw * m, 65), Color.BLACK, 3)

func _map(W: float) -> void:
	# minimapa por salas e medidor de atividade paranormal
	draw_circle(Vector2(W - 44, 44), 22, Color(.03, .04, .09, .7)); for s in [-5, 5]: draw_rect(Rect2(W - 44 + s - 3, 34, 6, 20), Color(.9, .93, 1))
	var near := 99.0; for f: Foe in get_tree().get_nodes_in_group("foes"): near = minf(near, f.global_position.distance_to(player.global_position))
	var lv := clampi(int(5.5 - near / 3.2), 0, 5) if near < 90 else (3 if mission.scares.busy else 1 if mission.scares.calm < 4 else 0); if glitch > 0: lv = randi() % 6
	if mission.stage != "mansion":
		_emf(Vector2(W - 190, 34), lv); return
	var s := 27.0; var o := Vector2(W - 168, 22); var m := mission.mansion
	draw_rect(Rect2(o - Vector2(8, 8), Vector2(s * 3 + 16, s * 3 + 16)), Color(.02, .03, .07, .55))
	for k in m.rooms:
		if not mission.explored.has(k):
			var adj := false; for d in Mansion.DIRS: if m.rooms[k].doors.has(d) and mission.explored.has(k + d): adj = true
			if not adj: continue
		var r := Rect2(o + Vector2(k) * s + Vector2(2, 2), Vector2(s - 4, s - 4)); var kn := mission.explored.has(k); var ro: String = m.rooms[k].role
		draw_rect(r, Color(.3, .38, .58, .75) if kn else Color(.16, .2, .3, .5)); for d in m.rooms[k].doors: draw_line(r.get_center() + Vector2(d) * (s / 2 - 3), r.get_center() + Vector2(d) * (s / 2 + 1), Color(.5, .6, .85, .8), 6)
		if ro == "seal": draw_circle(r.get_center(), 5, Game.COL.evil)
		elif ro == "done": draw_circle(r.get_center(), 4, Game.COL.tech)
		if k == m.boss: draw_arc(r.get_center(), 6, 0, TAU, 12, Game.COL.soul if mission.broken >= 3 else Color(.6, .6, .7), 2.5)
		if k == m.start: draw_rect(Rect2(r.get_center() - Vector2(4, 4), Vector2(8, 8)), Game.COL.tech if mission.beacon_on else Color(.6, .6, .7), false, 2)
	var pp := player.global_position; var q := o + Vector2(pp.x / Mansion.S + 1.5, pp.z / Mansion.S + 2.5) * s; var f := Vector2(-sin(player.yaw), -cos(player.yaw)); var n := f.orthogonal()
	draw_colored_polygon(PackedVector2Array([q + f * 8, q - f * 5 + n * 5, q - f * 5 - n * 5]), Color.WHITE); _emf(Vector2(W - 244, 24), lv)

func _emf(o: Vector2, lv: int) -> void:
	for i in 5: var h := 10.0 + i * 5; draw_rect(Rect2(o.x + i * 11, o.y + 30 - h, 7, h), Color([Game.COL.tech, Game.COL.tech, Game.COL.gold, Game.COL.gold, Game.COL.evil][i], 1.0) if i < lv else Color(.4, .45, .6, .35))
	_txt(o + Vector2(0, 48), "ATIVIDADE", 13, Color(.7, .75, .9))

func _foes(c: Vector2) -> void:
	var cam := player.cam
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f is Gravedigger: continue
		var w := f.global_position + Vector3.UP * (f.height + .25); var beh := cam.is_position_behind(w)
		if not beh and (f.hp < f.hp_max or f.weak) and f.real:
			var s := cam.unproject_position(w)
			if f.weak: _ring(s, 15, f.cap, Game.COL.soul); _bar(s + Vector2(-32, 20), 64, 5, f.weak_t / Foe.WEAK_TIME, Color(.6, .7, .7))
			else: _bar(s + Vector2(-32, 0), 64, 6, f.hp / f.hp_max, Color(.95, .35, .4))
		var d := f.global_position - player.global_position; var a := atan2(d.x, -d.z) + player.yaw
		if absf(wrapf(a, -PI, PI)) > .85 and d.length() < 14: var v := Vector2(sin(a), -cos(a)); var hot := f.state in ["wind", "scream", "swing"]; _arrow(c + v * 168, v, Color(Game.COL.evil if hot else Color(.8, .85, 1), .95 if hot else .45), 13 if hot else 9)
	if warn_t > 0: var v := Vector2(sin(warn_a), -cos(warn_a)); _arrow(c + v * 190, v, Color(Game.COL.evil, warn_t), 24)
func _arrow(p: Vector2, v: Vector2, c: Color, s: float) -> void: var n := v.orthogonal(); draw_colored_polygon(PackedVector2Array([p + v * s, p - v * s * .5 + n * s * .9, p - v * s * .1, p - v * s * .5 - n * s * .9]), c)
func _ring(p: Vector2, r: float, v: float, c: Color) -> void: draw_arc(p, r, 0, TAU, 28, Color(0, 0, 0, .6), 7, true); draw_arc(p, r, 0, TAU, 28, Color(c, .35), 3, true); if v > .01: draw_arc(p, r, -PI / 2, -PI / 2 + TAU * v, 28, c, 5, true)

func _buttons() -> void:
	if touch:
		var o := stick_o if stick_id != NONE else Vector2(165, size.y - 160); var k := stick_p if stick_id != NONE else o; var al := 1.0 if stick_id != NONE else .45
		draw_circle(o, 78, Color(.05, .07, .14, .32 * al)); draw_arc(o, 78, 0, TAU, 40, Color(.75, .84, 1, .5 * al), 2, true); draw_circle(o + (k - o).limit_length(60), 32, Color(.75, .84, 1, .5 * al))
	var p := player
	for b in B:
		if not shown(b): continue
		if not touch and b in ["fire", "melee", "dodge", "reload"]: continue
		var c := pos_of(b); var r := rad(b); var col := Color("dfe7ff"); var cd := 0.0; var dim := false
		match b:
			"fire": col = p.wdata().color
			"melee": col = Game.COL.soul; cd = p.melee_t / .55
			"dodge": cd = p.dodge_cd / .75
			"blink", "burst": col = Game.COL.tech if b == "blink" else Color("ff8ad8"); cd = p.cds[b] / Game.POWERS[b].cd; dim = p.energy < Game.POWERS[b].cost
			"demon": col = Game.COL.evil; r *= 1 + .06 * sin(t * 7)
			"use": col = Game.COL.soul if p.weak_target else Game.COL.gold
		var pr := down.has(b); draw_circle(c, r, Color(col.darkened(.72), .78 if pr else .5)); draw_arc(c, r, 0, TAU, 44, Color(col, .3 if dim or cd > 0 else .9), 3 if not pr else 5, true)
		_icon(b, c, r * .5, Color(col.lightened(.45), .35 if dim or cd > 0 else 1.0)); if cd > 0: draw_arc(c, r - 5, -PI / 2, -PI / 2 + TAU * (1 - cd), 36, col, 4, true)
		if b == "use":
			var v: float = p.weak_target.cap if p.weak_target else (mission.hold / maxf(.01, mission.cur.hold) if mission.cur else 0.0); if v > 0: draw_arc(c, r + 8, -PI / 2, -PI / 2 + TAU * minf(1, v), 44, Color.WHITE, 6, true)
			_txt(c + Vector2(0, -r - 16), "CAPTURAR" if p.weak_target else mission.cur.text, 23, col.lightened(.3), HORIZONTAL_ALIGNMENT_CENTER)
		if not touch: _txt(c + Vector2(0, r + 18), KEYS.get(b, ""), 16, Color(.8, .85, 1), HORIZONTAL_ALIGNMENT_CENTER)
	var am := pos_of("fire") + Vector2(0, rad("fire") + 27) if touch else size - Vector2(170, 46); _txt(am, "%d / %d" % [p.ammo, p.wdata().clip], 24 if touch else 34, Game.COL.evil if p.ammo <= p.wdata().clip * .25 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

func _icon(b: String, c: Vector2, s: float, col: Color) -> void:
	match b:
		"fire": draw_arc(c, s * .72, 0, TAU, 30, col, 3.5, true); for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(c + d * s * .45, c + d * s * 1.05, col, 3.5)
		"melee": draw_colored_polygon(PackedVector2Array([c + Vector2(.9, -.9) * s, c + Vector2(.72, -.35) * s, c + Vector2(-.3, .55) * s, c + Vector2(-.52, .32) * s]), col); draw_line(c + Vector2(-.72, .12) * s, c + Vector2(-.1, .75) * s, col, 4); draw_line(c + Vector2(-.42, .44) * s, c + Vector2(-.9, .92) * s, col, 5)
		"dodge": for i in 2: var o := c + Vector2(-.45 + i * .62, 0) * s; draw_polyline(PackedVector2Array([o + Vector2(-.28, -.6) * s, o + Vector2(.28, 0) * s, o + Vector2(-.28, .6) * s]), col, 5, true)
		"reload": draw_arc(c, s * .7, -.5, PI * 1.45, 24, col, 4, true); var e := c + Vector2(cos(-.5), sin(-.5)) * s * .7; draw_colored_polygon(PackedVector2Array([e + Vector2(-9, 2), e + Vector2(9, 3), e + Vector2(2, -11)]), col)
		"blink": for i in 3: draw_arc(c + Vector2(-.55 + i * .5, 0) * s, s * .62, -1.1, 1.1, 14, Color(col, col.a * (.4 + .3 * i)), 4, true)
		"burst":
			draw_circle(c, s * .25, col)
			for i in 8: var v := Vector2.from_angle(i * TAU / 8 + t * .4); draw_line(c + v * s * .42, c + v * s * (1.0 if i % 2 == 0 else .75), col, 4)
		"demon":
			var k := Color(.15, 0, .02); draw_circle(c + Vector2(0, -.12) * s, s * .68, col); draw_rect(Rect2(c + Vector2(-.34, .4) * s, Vector2(.68, .42) * s), col); draw_line(c + Vector2(0, .5) * s, c + Vector2(0, .85) * s, k, 2)
			for e in [-1, 1]: draw_circle(c + Vector2(.27 * e, -.08) * s, s * .18, k)
		"use": draw_arc(c, s * .8, .3, TAU - .3, 30, col, 4, true); draw_circle(c, s * .32, col)

func _messages(W: float, H: float) -> void:
	var y := 118.0
	for i in toasts.size():
		var x: Dictionary = toasts[i]; var a := clampf(x.t * 4, 0, 1) * clampf((x.d - x.t) * 2, 0, 1); var mw := minf(W - 760, 640); mw = maxf(mw, 420); var ls := _wrap(x.s, 24, mw)
		for n in ls.size(): _txt(Vector2(W / 2, y + 28 * n), ls[n], 24, Color(x.c, a), HORIZONTAL_ALIGNMENT_CENTER, null, 7)
		y += ls.size() * 28 + 8
	if place_t > 0 and ttl[2] <= 0: _txt(Vector2(W / 2, H * .33), place_s.to_upper(), 32, Color(.93, .95, 1, clampf(place_t, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, ft, 8)
	if unlock_t > 0:
		var a := clampf(unlock_t, 0, 1) * clampf((5 - unlock_t) * 3, 0, 1); var P: Dictionary = Game.POWERS[unlock_p]; var c := Vector2(W / 2, H * .42); draw_circle(c, 46, Color(.05, .2, .14, .8 * a)); draw_arc(c, 46 + 6 * sin(t * 5), 0, TAU, 40, Color(Game.COL.soul, a), 3, true); _icon(unlock_p, c, 26, Color(.85, 1, .92, a))
		_txt(c + Vector2(0, 88), "PODER ABSORVIDO: " + P.name.to_upper(), 30, Color(Game.COL.soul, a), HORIZONTAL_ALIGNMENT_CENTER); _txt(c + Vector2(0, 116), P.desc, 21, Color(.9, .94, 1, a), HORIZONTAL_ALIGNMENT_CENTER)

func _wrap(s: String, fs: int, w: float) -> PackedStringArray:
	var o := PackedStringArray(); var l := ""
	for x in s.split(" "):
		var n := x if l == "" else l + " " + x
		if fb.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and l != "": o.append(l); l = x
		else: l = n
	o.append(l); return o
