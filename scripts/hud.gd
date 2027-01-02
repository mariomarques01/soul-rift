class_name Hud extends Control
## Tudo que aparece na missão e a leitura de toque, teclado e mouse.

const B := { # deslocamento a partir do canto inferior direito, raio
	fire = [Vector2(-204, -176), 76.0], dodge = [Vector2(-70, -84), 48.0], use = [Vector2(-388, -100), 54.0],
	purify = [Vector2(-236, -364), 50.0], power = [Vector2(-82, -312), 42.0], photo = [Vector2(-376, -256), 54.0],
	soul0 = [Vector2(-98, -424), 44.0], soul1 = [Vector2(-356, -392), 44.0] }
const GHOST := ["purify", "photo"] # só aparecem com um fantasma por perto
const KEYS := { dodge = "ESPAÇO", use = "C", purify = "1", power = "E", photo = "3", soul0 = "F", soul1 = "V" }
const HOLD := .36         # segurar PURIFICAR abre o círculo; tocar lança as correntes
const DOUBLE := .32       # dois toques na esquiva: salto fantasma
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
var soul_flash := 0.0     # clarão da alma entrando
var tint_c := Color(.3, 1, .7)
var fourth := ""          # susto: a entidade mexe na interface
var fourth_t := 0.0
var white := 0.0           # clarão da câmera espiritual
var cine := 0.0            # faixas de cinema durante o ritual
var lock: Foe              # fantasma centralizado, pronto para o exorcismo
var sub := ["", "", 0.0]   # fala do caçador: latim, tradução, tempo
var pola := {}             # fotografia recém-tirada
var haunted := 0.0         # fantasma perto: mostra os poderes de purificação

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; touch = DisplayServer.is_touchscreen_available()
	overlay = ColorRect.new(); overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT); overlay.mouse_filter = MOUSE_FILTER_IGNORE; overlay.show_behind_parent = true; om = ShaderMaterial.new(); om.shader = load("res://shaders/screen.gdshader"); overlay.material = om; add_child(overlay)
	srect = ColorRect.new(); srect.set_anchors_and_offsets_preset(PRESET_FULL_RECT); srect.mouse_filter = MOUSE_FILTER_IGNORE; srect.show_behind_parent = true; sm = ShaderMaterial.new(); sm.shader = load("res://shaders/soulveil.gdshader"); srect.material = sm; add_child(srect)
	wrect = ColorRect.new(); wrect.set_anchors_and_offsets_preset(PRESET_FULL_RECT); wrect.mouse_filter = MOUSE_FILTER_IGNORE; wrect.show_behind_parent = true; wm = ShaderMaterial.new(); wm.shader = load("res://shaders/warp.gdshader"); wrect.material = wm; wrect.visible = false; add_child(wrect)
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
	btn_ids.clear(); down.clear(); stick_id = NONE; look_id = NONE; aim_id = NONE; hold_t = -1; pause.open(); get_tree().paused = true; _mouse(false)
func close_pause() -> void: pause.visible = false; get_tree().paused = false; _mouse(true)

func pos_of(b: String) -> Vector2: return size + B[b][0] * Game.opt.scale
func rad(b: String) -> float: return B[b][1] * Game.opt.scale
func shown(b: String) -> bool:
	match b:
		"use": return player.weak_target != null or not mission.cur.is_empty()
		"purify": return haunted > 0
		"power": return _power() != ""
		"soul0", "soul1": return Game.souls[int(b.right(1))] != "" and not player.grip and (haunted > 0 or mission.fighting)
		"photo": return haunted > 0 and player.rites.needs_photo()
	return true
func release_use() -> void:
	down.erase("use")

const STICK := 96.0       # curso do analógico
var finger := {}           # última posição de cada dedo
var look_acc := Vector2.ZERO
var look_v := 0.0
var aim_id := NONE         # dedo que está mirando no botão de tiro
var aim_p := Vector2.ZERO
var dodge_at := -9.0
var blinks := false
var hold_t := -1.0        # há quanto tempo PURIFICAR está apertado
var srect: ColorRect
var sm: ShaderMaterial
var warp := 0.0           # travessia: distorção e túnel
var tunnel := 0.0
var wrect: ColorRect
var wm: ShaderMaterial
func warp_color(c: Color) -> void: wm.set_shader_parameter("color", c)

func _input(e: InputEvent) -> void:
	if get_tree().paused: return
	if e is InputEventScreenTouch:
		touch = true; var p: Vector2 = e.position; finger[e.index] = p
		if e.pressed:
			if p.distance_to(Vector2(size.x - 44, 44)) < 40: open_pause(); return
			if player.grip and p.distance_to(free_pos()) < 120: btn_ids[e.index] = "free"; down["free"] = true; return
			for b in B:
				if shown(b) and p.distance_to(pos_of(b)) < rad(b) * 1.18:
					btn_ids[e.index] = b; down[b] = true
					if b == "dodge": _dodge_tap()
					elif b == "fire": aim_id = e.index; aim_p = p
					return
			if p.x < size.x * .45: stick_id = e.index; stick_o = p; stick_p = p # o toque novo sempre assume: se um "soltar" se perder, o analógico não trava
			else: look_id = e.index
		else:
			if e.index == stick_id: stick_id = NONE
			if e.index == look_id: look_id = NONE
			if e.index == aim_id: aim_id = NONE
			if btn_ids.has(e.index): down.erase(btn_ids[e.index]); btn_ids.erase(e.index)
	elif e is InputEventScreenDrag:
		# e.relative não serve no navegador: com dois dedos, o primeiro valor vem medido a partir do outro dedo
		var d: Vector2 = e.position - finger.get(e.index, e.position); finger[e.index] = e.position; if d.length() > size.x * .3: d = Vector2.ZERO
		if e.index == stick_id:
			stick_p = e.position; var o := stick_p - stick_o; if o.length() > STICK * 1.25: stick_o = stick_p - o.normalized() * STICK * 1.25
		elif e.index == look_id or btn_ids.has(e.index): look_acc += d; if e.index == aim_id: aim_p = e.position # o botão de tiro mira: segura, arrasta e atira com o mesmo dedo
	elif e is InputEventMouseMotion and captured_mouse: _look(e.relative * .0024)
	elif e is InputEventMouseButton and e.pressed and not touch and not captured_mouse: _mouse(true)
	elif e.is_action_pressed("ui_cancel"): open_pause()

## Gesto lento mira com precisão; gesto rápido vira o corpo.
func _touch_look(dt: float) -> void:
	# acabou a tela? encostar na borda continua girando
	if aim_id != NONE: var ex := smoothstep(size.x - 78, size.x - 14, aim_p.x); if ex > 0: _look(Vector2(ex * 1.5 * dt, 0))
	if look_acc == Vector2.ZERO:
		look_v = lerpf(look_v, 0, 1 - exp(-dt * 12))
		if not bot and touch: player.look_idle = player.look_idle + dt if look_id == NONE else 0.0
		return
	# velocidade média do dedo: sem ela, toques que chegam em rajada davam trancos
	look_v = lerpf(look_v, look_acc.length() / maxf(dt, .008), 1 - exp(-dt * 12)); var g := lerpf(.0016, .0034, smoothstep(250, 2600, look_v)); _look(Vector2(look_acc.x, look_acc.y * .7) * g); look_acc = Vector2.ZERO
func _look(d: Vector2) -> void:
	player.look_idle = 0
	if player.locked or player.dead: return
	# a mira freia um pouco sobre o alvo
	player.look(d * Game.opt.sens * (1.0 - .32 * Game.opt.assist if player.target else 1.0))
## Poder do momento: a fera quando a corrupção passa do limite, o grito quando te cercam.
func _power() -> String:
	if player.demon > 0 or player.grip: return ""
	if player.corruption >= 76: return "demon"
	if player.cds.burst > 0 or player.energy < Game.POWERS.burst.cost: return ""
	var n := 0; for f: Foe in get_tree().get_nodes_in_group("foes"): var d := f.global_position.distance_to(player.global_position); if f.spawn_t <= 0 and d < 6: n += 2 if d < 3.2 else 1
	return "burst" if n >= 2 else ""
func _dodge_tap() -> void: blinks = t - dodge_at < DOUBLE and player.cds.blink <= 0 and player.energy >= Game.POWERS.blink.cost; dodge_at = -9.0 if blinks else t
## Zona morta pequena e resposta progressiva: dá para andar devagar.
func _stick() -> Vector2:
	if stick_id == NONE: return Vector2.ZERO
	var d := (stick_p - stick_o) / STICK; var l := d.length(); return Vector2.ZERO if l < .10 else d / l * pow(clampf((l - .10) / .80, 0, 1), 1.25)
func free_pos() -> Vector2: return Vector2(size.x * .47, size.y * .79)

func _read(dt: float) -> void:
	var c: Dictionary = player.cmd; var mv := Vector2.ZERO
	mv = _stick()
	var k := func(x): return Input.is_physical_key_pressed(x)
	mv += Vector2(int(k.call(KEY_D)) - int(k.call(KEY_A)), int(k.call(KEY_S)) - int(k.call(KEY_W))); c.move = mv.limit_length(1)
	c.fire = down.has("fire") or (captured_mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)); c.dodge = down.has("dodge") or k.call(KEY_SPACE); c.free = down.has("free"); c.reload = k.call(KEY_R); c.use = down.has("use") or k.call(KEY_C)
	c.blink = blinks or k.call(KEY_Q); blinks = false; var pw := _power() if down.has("power") else ""; c.burst = pw == "burst" or k.call(KEY_E); c.demon = pw == "demon" or k.call(KEY_G)
	# PURIFICAR: toque lança as correntes, segurar abre o círculo; preso no ar, solta na hora
	c.purify = k.call(KEY_1); c.dome = k.call(KEY_2); c.photo = k.call(KEY_3) or down.has("photo"); c.soul0 = k.call(KEY_F) or down.has("soul0"); c.soul1 = k.call(KEY_V) or down.has("soul1")
	if down.has("purify"):
		if hold_t < 0 and player.grip: hold_t = 99; c[("purify" if player.rites.ready_for("purify") else "dome")] = true
		elif hold_t < 99:
			hold_t = maxf(0, hold_t) + dt
			if hold_t >= HOLD: hold_t = 99; c.dome = true
	elif hold_t >= 0: c.purify = c.purify or hold_t < 99; hold_t = -1

func toast(s: String, c := Color(.91, .93, .98), dur := 4.0) -> void:
	if toasts.size() > 1: toasts.pop_front()
	toasts.append({ s = s, c = c, t = 0.0, d = dur })
func title(a: String, b: String) -> void: ttl = [a, b, 3.6]
func say(la: String, pt: String) -> void: sub = [la, pt, 3.9]
func polaroid(tex: Texture2D, n: String) -> void: pola = { tex = tex, n = n, t = 0.0 }
## Cantoneiras douradas: o fantasma está no centro e o exorcismo vai pegar.
func _ritual_marks(c: Vector2) -> void:
	var k := player.rites.kind
	if k == "photo": # visor da câmera
		var u := clampf(player.rites.t / .8, 0, 1); var w := Vector2(lerpf(430, 250, u), lerpf(260, 215, u)); _corners(c, w, Color(.88, .94, 1, .9), 46, 3); _corners(c, Vector2(52, 52) * (1.6 - .6 * u), Color(1, .8, .4, .9), 16, 2.5); _txt(c + Vector2(0, w.y + 30), "ENQUADRE", 20, Color(.88, .94, 1, .8), HORIZONTAL_ALIGNMENT_CENTER); return
	if lock == null or not player.rites.ready_for("purify"): return
	var bad: bool = player.rites.resists(lock) and Game.known.get(lock.id, false); _corners(c, Vector2(40, 40) + Vector2.ONE * 3 * sin(t * 6), Color(Rites.BLOOD if bad else Rites.GOLD, .9), 14, 3); if bad: _txt(c + Vector2(0, 68), "RESISTE: USE O FLASH", 16, Color(1, .6, .5, .9), HORIZONTAL_ALIGNMENT_CENTER)
func _corners(c: Vector2, w: Vector2, col: Color, l: float, th: float) -> void:
	for a in [-1, 1]: for b in [-1, 1]: var q := c + Vector2(w.x * a, w.y * b); draw_polyline(PackedVector2Array([q - Vector2(l * a, 0), q, q - Vector2(0, l * b)]), col, th, true)
func _cinema(W: float, H: float) -> void:
	if sub[2] > 0: var a := clampf(sub[2] * 2, 0, 1) * clampf((3.9 - sub[2]) * 5, 0, 1); _txt(Vector2(W / 2, H - 112), sub[0], 34, Color(1, .9, .62, a), HORIZONTAL_ALIGNMENT_CENTER, ft, 8); _txt(Vector2(W / 2, H - 78), sub[1], 22, Color(.9, .93, 1, a), HORIZONTAL_ALIGNMENT_CENTER)
	if pola: # a imagem se revela aos poucos
		var x: float = pola.t; var k := smoothstep(0, .45, x) * (1 - smoothstep(3.6, 4.2, x)); draw_set_transform(Vector2(W * .30, H * .44 + (1 - k) * H * .8), -.09 + .03 * sin(x * 1.5)); draw_rect(Rect2(-118, -146, 236, 312), Color(0, 0, 0, .45)); draw_rect(Rect2(-124, -152, 236, 312), Color(.90, .87, .79)); var pr := Rect2(-109, -138, 206, 240); draw_rect(pr, Color(.05, .05, .06)); var dv := smoothstep(.5, 1.7, x)
		if pola.tex: draw_texture_rect(pola.tex, pr, false, Color(1, .88, .70, dv))
		draw_string(ft, Vector2(-112, 136), pola.n, HORIZONTAL_ALIGNMENT_CENTER, 212, 17, Color(.16, .10, .08)); draw_set_transform(Vector2.ZERO)
	if white > 0: draw_rect(Rect2(0, 0, W, H), Color(.95, .98, 1, minf(.9, white * white * 1.3)))
func place(s: String) -> void: place_s = s; place_t = 2.6
func unlock(p: String) -> void: unlock_p = p; unlock_t = 5.0
func warn_from(f: Node3D) -> void: var d := f.global_position - player.global_position; warn_a = atan2(d.x, -d.z) + player.yaw; warn_t = .9
func fade(v: float, dur: float) -> void: fade_to = v; fade_sp = 1.0 / dur

func _physics_process(dt: float) -> void: if not bot: _read(dt)
func _process(dt: float) -> void:
	_touch_look(dt); haunted = move_toward(haunted, 1.0 if player.rites.near_ghost() or player.grip else 0.0, dt * (5.0 if player.rites.near_ghost() else .8)); srect.visible = soul_flash > .005; if srect.visible: sm.set_shader_parameter("k", minf(1, soul_flash)); sm.set_shader_parameter("color", tint_c)
	wrect.visible = warp > .001; if wrect.visible: wm.set_shader_parameter("pull", warp); wm.set_shader_parameter("tunnel", tunnel); wm.set_shader_parameter("aspect", size.x / maxf(1, size.y))
	white = maxf(0, white - dt * 1.9); soul_flash = move_toward(soul_flash, 0, dt * 1.6); sub[2] = maxf(0, sub[2] - dt); cine = move_toward(cine, 1.0 if player.rites.kind in ["purify", "photo", "snap", "trap"] else 0.0, dt * 4); lock = player.rites.focus() if haunted > 0 and not player.rites.busy() else null; if pola: pola.t += dt; if pola.t > 4.2: pola = {}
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
	if fade_v < .99 and warp < .25: _hud()
	if fourth_t > 0: _fourth()
	if fade_v > .001: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, .01, fade_v))
	if ttl[2] > 0 and ttl[0] != "": # título por cima do escurecimento
		var a := clampf(ttl[2], 0, 1) * clampf((3.6 - ttl[2]) * 2, 0, 1); var c := Vector2(size.x / 2, size.y * .3); _txt(c, ttl[0], 54, Color(.95, .96, 1, a), HORIZONTAL_ALIGNMENT_CENTER, ft, 10); var w := 230 * clampf((3.6 - ttl[2]) * 1.4, 0, 1)
		draw_line(c + Vector2(-w, 20), c + Vector2(w, 20), Color(Game.COL.rift, a), 2); _txt(c + Vector2(0, 50), ttl[1], 24, Color(.72, .78, .95, a), HORIZONTAL_ALIGNMENT_CENTER)

func _hud() -> void:
	var W := size.x; var H := size.y; var p := player; var j := Vector2(randf_range(-6, 6), randf_range(-3, 3)) if glitch > 0 else Vector2.ZERO; var x := 34.0 + j.x
	if cine > 0: var b := 44 * smoothstep(0, 1, cine); draw_rect(Rect2(0, 0, W, b), Color(0, 0, 0, .8)); draw_rect(Rect2(0, H - b, W, b), Color.BLACK)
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
	if p.mark > 0: # acertou
		var mk := p.mark; var mc: Color = [Color.WHITE, Game.COL.gold, Game.COL.evil][p.mark_k]; var m0 := 8.0 + 7.0 * mk; var ml := 9.0 + 5.0 * p.mark_k
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: var e: Vector2 = d * .7071; draw_line(c + e * m0, c + e * (m0 + ml), Color(0, 0, 0, .5 * mk), 5.5); draw_line(c + e * m0, c + e * (m0 + ml), Color(mc, minf(1, mk * 1.6)), 3)
	draw_circle(c, 2, col); if p.reload_t > 0: draw_arc(c, 26, -PI / 2, -PI / 2 + TAU * (1 - p.reload_t / p.wdata().reload), 32, Color.WHITE, 3, true)
	_ritual_marks(c); _foes(c); _buttons(); _grip(); _messages(W, H); _cinema(W, H)
	if mission.boss and mission.boss.spawn_t < 1: var b := mission.boss; var bw := 460.0; _txt(Vector2(W / 2, 40), Game.ENTITIES[b.id].name.to_upper(), 24, Color(.93, .96, 1), HORIZONTAL_ALIGNMENT_CENTER, ft); _bar(Vector2(W / 2 - bw / 2, 50), bw, 13, maxf(0, b.hp / b.hp_max), Game.COL.soul if b.exposed > 0 else Color("c7323c")); for m in [.34, .67]: draw_line(Vector2(W / 2 - bw / 2 + bw * m, 48), Vector2(W / 2 - bw / 2 + bw * m, 65), Color.BLACK, 3)

func _map(W: float) -> void:
	# minimapa por salas e medidor de atividade paranormal
	draw_circle(Vector2(W - 44, 44), 22, Color(.03, .04, .09, .7)); for s in [-5, 5]: draw_rect(Rect2(W - 44 + s - 3, 34, 6, 20), Color(.9, .93, 1))
	var near := 99.0; for f: Foe in get_tree().get_nodes_in_group("foes"): near = minf(near, f.global_position.distance_to(player.global_position))
	var lv := clampi(int(5.5 - near / 3.2), 0, 5) if near < 90 else (3 if mission.scares.busy else 1 if mission.scares.calm < 4 else 0); if glitch > 0: lv = randi() % 6
	if mission.stage == "crypt": _crypt_map(W, lv); return
	if mission.stage == "church": _church_map(W, lv); return
	if mission.stage == "hospital": _ward_map(W, lv); return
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

## Túneis já pisados, altares e a câmara.
func _crypt_map(W: float, lv: int) -> void:
	var g := mission.crypt_root; var s := 8.0; var o := Vector2(W - 200, 12); draw_rect(Rect2(o - Vector2(5, 5), Vector2(15 * s + 10, 20 * s + 10)), Color(.02, .03, .05, .5))
	for y in 20: for x in 15:
		var c := Vector2i(x, y); var k := Catacomb.ch(c); if k == ".": continue
		var on := g.seen.has(c); var near := on; if not near: for d in Catacomb.DIRS: near = near or g.seen.has(c + d)
		if near or k != "#": draw_rect(Rect2(o + Vector2(c) * s, Vector2(s - .5, s - .5)), Color(.55, .50, .40, .8) if on else Color(.30, .34, .36, .55))
	for i in 3: var q := o + (Vector2(Catacomb.ALTARS[i]) + Vector2(.5, .5)) * s; draw_circle(q, 5, Color(1, .6, .2) if g.altars[i].won else Color(.35, .95, .85)); draw_arc(q, 7 + sin(t * 4), 0, TAU, 16, Color(1, .6, .2, .6) if g.altars[i].won else Color(.35, .95, .85, .8), 1.5)
	draw_rect(Rect2(o + Vector2(7, 6) * s, Vector2(s, s)), Color(1, .6, .2) if g.opened else Game.COL.evil); var p := g.here(); var q := o + Vector2(p.x / Catacomb.C + 7.5, p.z / Catacomb.C + 3.0) * s; var f := Vector2(-sin(player.yaw), -cos(player.yaw)); var n := f.orthogonal(); draw_colored_polygon(PackedVector2Array([q + f * 8, q - f * 5 + n * 5, q - f * 5 - n * 5]), Color.WHITE); _emf(Vector2(W - 276, 24), lv)

## Planta da igreja: bancos, sinos e altar.
func _church_map(W: float, lv: int) -> void:
	var g := mission.church_root; var s := 2.6; var o := Vector2(W - 142, 14 + 14 * s); var at := func(v: Vector3) -> Vector2: return o + Vector2(v.x, v.z) * s
	draw_rect(Rect2(o + Vector2(-Church.W, Church.N) * s, Vector2(Church.W * 2, Church.S - Church.N) * s), Color(.03, .04, .07, .6)); draw_rect(Rect2(o + Vector2(-Church.W, Church.N) * s, Vector2(Church.W * 2, Church.S - Church.N) * s), Color(.5, .6, .8, .6), false, 2)
	for q in g.pews: if not q.used: draw_rect(Rect2(at.call(q.pos) - Vector2(2, .35) * s, Vector2(4, .7) * s), Color(.42, .36, .30, .7))
	draw_line(o + Vector2(-Church.W, Church.GATE) * s, o + Vector2(Church.W, Church.GATE) * s, Color(1, .7, .3) if g.opened else Game.COL.evil, 2); draw_arc(o, 5, 0, TAU, 16, Color(1, .7, .3) if g.opened else Color(.5, .55, .7), 2)
	for b in g.bells: var q: Vector2 = at.call(b.node.position); var c := Color(1, .7, .3) if b.won else Church.PALE; draw_circle(q, 4.5, c); draw_arc(q, 7 + sin(t * 4), 0, TAU, 16, Color(c, .7), 1.5)
	var q: Vector2 = at.call(g.here()); var f := Vector2(-sin(player.yaw), -cos(player.yaw)); var n := f.orthogonal(); draw_colored_polygon(PackedVector2Array([q + f * 8, q - f * 5 + n * 5, q - f * 5 - n * 5]), Color.WHITE); _emf(Vector2(W - 244, 24), lv)

## Planta do hospital: cômodos, quadros de luz e a cirurgia.
func _ward_map(W: float, lv: int) -> void:
	var g := mission.hospital_root; var s := 2.3; var o := Vector2(W - 62, 32); var at := func(v: Vector3) -> Vector2: return o + Vector2(v.x, v.z) * s; draw_rect(Rect2(o + Vector2(-21.5, -10.5) * s, Vector2(43, 61) * s), Color(.02, .03, .05, .5))
	for q in [["O", 2, 0, 7, 5], ["M", 1, 5, 4, 3], ["L", 6, 5, 4, 3], ["A", 1, 9, 4, 3], ["B", 6, 9, 4, 3], ["R", 3, 13, 5, 3], ["#", 5, 5, 1, 8], ["#", 0, 8, 11, 1], ["#", 0, 12, 11, 1], ["#", 0, 9, 1, 3], ["#", 10, 9, 1, 3]]:
		var r := Rect2(o + Vector2(q[1] - 5.5, q[2] - 2.5) * 3.6 * s, Vector2(q[3], q[4]) * 3.6 * s); draw_rect(r, Color(.52, .62, .58, .55) if q[0] == "#" else Color(.5, .3, .26, .6) if q[0] == "O" and not g.opened else Color(.26, .36, .35, .7)); if q[0] != "#": draw_rect(r, Color(.6, .75, .7, .55), false, 1)
	for b in g.panels: var q: Vector2 = at.call(b.pos); var c := Color(.35, 1, .55) if b.won else Color(1, .35, .25); draw_circle(q, 4, c); draw_arc(q, 6.5 + sin(t * 4), 0, TAU, 16, Color(c, .7), 1.5)
	var q: Vector2 = at.call(g.here()); var f := Vector2(-sin(player.yaw), -cos(player.yaw)); var n := f.orthogonal(); draw_colored_polygon(PackedVector2Array([q + f * 8, q - f * 5 + n * 5, q - f * 5 - n * 5]), Color.WHITE); _emf(Vector2(W - 184, 24), lv)

func _emf(o: Vector2, lv: int) -> void:
	for i in 5: var h := 10.0 + i * 5; draw_rect(Rect2(o.x + i * 11, o.y + 30 - h, 7, h), Color([Game.COL.tech, Game.COL.tech, Game.COL.gold, Game.COL.gold, Game.COL.evil][i], 1.0) if i < lv else Color(.4, .45, .6, .35))
	_txt(o + Vector2(0, 48), "ATIVIDADE", 13, Color(.7, .75, .9))

func _foes(c: Vector2) -> void:
	var cam := player.cam
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.big: continue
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
		draw_circle(o, STICK, Color(.05, .07, .14, .32 * al)); draw_arc(o, STICK, 0, TAU, 44, Color(.75, .84, 1, .5 * al), 2, true); if player.run_k > .05: draw_arc(o, STICK + 5, 0, TAU, 44, Color(Game.COL.tech, player.run_k * .8), 3, true)
		draw_circle(o + (k - o).limit_length(STICK * .82), 38, Color(.75, .84, 1, .5 * al))
	var p := player
	for b in B:
		if cine > .5 or not shown(b): continue
		if not touch and b in ["fire", "dodge"]: continue
		var c := pos_of(b); var r := rad(b); var col := Color("dfe7ff"); var cd := 0.0; var dim := false
		var sid: String = Game.souls[int(b.right(1))] if b.begins_with("soul") else ""; if sid: col = Game.ENTITIES[sid].color.lightened(.15); cd = p.cds[sid] / Game.SOULS[sid].cd; dim = not p.souls.ready_for(int(b.right(1)))
		match b:
			"fire": col = p.wdata().color; if down.has(b): r *= .94
			"dodge": cd = p.dodge_cd / .75
			"purify": col = Rites.GOLD; cd = p.cds.purify / Game.POWERS.purify.cd; dim = not p.rites.ready_for("purify") and not p.rites.ready_for("dome") or lock != null and p.rites.resists(lock) and Game.known.get(lock.id, false); if p.grip: r *= 1 + .1 * sin(t * 12)
			"photo": col = Color("dcebff"); cd = p.cds.photo / Game.POWERS.photo.cd; dim = not p.rites.ready_for("photo"); r *= 1 + (.05 * sin(t * 8) if not dim else 0.0)
			"power": col = Game.COL.evil if p.corruption >= 76 else Color("ff8ad8"); r *= 1 + .06 * sin(t * 7)
			"use": col = Game.COL.soul if p.weak_target else Game.COL.gold
		var pr := down.has(b); draw_circle(c, r, Color(col.darkened(.72), .78 if pr else .5)); draw_arc(c, r, 0, TAU, 44, Color(col, .3 if dim or cd > 0 else .9), 3 if not pr else 5, true)
		_icon(("s_" + sid) if sid else b if b != "power" else _power(), c, r * .5, Color(col.lightened(.45), .35 if dim or cd > 0 else 1.0)); if cd > 0: draw_arc(c, r - 5, -PI / 2, -PI / 2 + TAU * (1 - cd), 36, col, 4, true)
		if b == "use":
			var v: float = p.weak_target.cap if p.weak_target else (mission.hold / maxf(.01, mission.cur.hold) if mission.cur else 0.0); if v > 0: draw_arc(c, r + 8, -PI / 2, -PI / 2 + TAU * minf(1, v), 44, Color.WHITE, 6, true)
			_txt(c + Vector2(0, -r - 16), "CAPTURAR" if p.weak_target else mission.cur.text, 23, col.lightened(.3), HORIZONTAL_ALIGNMENT_CENTER)
		if b == "purify" and hold_t > .1 and hold_t < 99: draw_arc(c, r + 9, -PI / 2, -PI / 2 + TAU * minf(1, hold_t / HOLD), 44, Color.WHITE, 6, true)
		if b == "purify" and Game.runs < 4: _txt(c + Vector2(0, r + 20), "segure: círculo", 15, Color(col.lightened(.4), .8), HORIZONTAL_ALIGNMENT_CENTER)
		if b == "dodge" and Game.runs < 4 and p.cds.blink <= 0 and haunted > 0: _txt(c + Vector2(0, r + 20), "2x: salto", 15, Color(Game.COL.tech.lightened(.4), .9), HORIZONTAL_ALIGNMENT_CENTER)
		if sid: _txt(c + Vector2(0, -r - 8), Game.SOULS[sid].btn, 15, Color(col.lightened(.4), .4 if dim or cd > 0 else 1.0), HORIZONTAL_ALIGNMENT_CENTER)
		if b in GHOST or b == "power": _txt(c + Vector2(0, -r - 8), { purify = "PURIFICAR", photo = "FLASH", power = "DEMÔNIO" if p.corruption >= 76 else "GRITO" }[b], 16, Color(col.lightened(.4), .4 if dim or cd > 0 else 1.0), HORIZONTAL_ALIGNMENT_CENTER)
		if not touch: _txt(c + Vector2(0, r + 38), KEYS.get(b, ""), 16, Color(.8, .85, 1), HORIZONTAL_ALIGNMENT_CENTER)
	var am := pos_of("fire") + Vector2(0, rad("fire") + 27) if touch else size - Vector2(170, 46); _txt(am, "%d / %d" % [p.ammo, p.wdata().clip], 24 if touch else 34, Game.COL.evil if p.ammo <= p.wdata().clip * .25 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

## Preso pela telecinese: tocar rápido rompe o fio.
func _grip() -> void:
	if player.grip.is_empty(): return
	var g := player.grip; var c := free_pos(); var k := .5 + .5 * sin(t * 16); var col := Game.COL.evil.lerp(Color.WHITE, k * .5); var r := 74.0 + 8 * k
	draw_circle(c, r, Color(.22, .02, .05, .75)); draw_arc(c, r, 0, TAU, 48, Color(col, .5), 4, true); draw_arc(c, r + 10, -PI / 2, -PI / 2 + TAU * clampf(g.esc, 0, 1), 48, Color.WHITE, 9, true)
	_txt(c + Vector2(0, 10), "SOLTE-SE", 27, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER); _txt(c + Vector2(0, -r - 18), "TOQUE RÁPIDO" if touch else "APERTE ESPAÇO RÁPIDO", 23, col, HORIZONTAL_ALIGNMENT_CENTER); _bar(c + Vector2(-90, r + 20), 180, 7, 1 - g.t / g.dur, Game.COL.evil)

func _icon(b: String, c: Vector2, s: float, col: Color) -> void:
	match b:
		"fire": draw_arc(c, s * .72, 0, TAU, 30, col, 3.5, true); for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(c + d * s * .45, c + d * s * 1.05, col, 3.5)
		"dodge": for i in 2: var o := c + Vector2(-.45 + i * .62, 0) * s; draw_polyline(PackedVector2Array([o + Vector2(-.28, -.6) * s, o + Vector2(.28, 0) * s, o + Vector2(-.28, .6) * s]), col, 5, true)
		"blink": for i in 3: draw_arc(c + Vector2(-.55 + i * .5, 0) * s, s * .62, -1.1, 1.1, 14, Color(col, col.a * (.4 + .3 * i)), 4, true)
		"burst":
			draw_circle(c, s * .25, col)
			for i in 8: var v := Vector2.from_angle(i * TAU / 8 + t * .4); draw_line(c + v * s * .42, c + v * s * (1.0 if i % 2 == 0 else .75), col, 4)
		"demon":
			var k := Color(.15, 0, .02); draw_circle(c + Vector2(0, -.12) * s, s * .68, col); draw_rect(Rect2(c + Vector2(-.34, .4) * s, Vector2(.68, .42) * s), col); draw_line(c + Vector2(0, .5) * s, c + Vector2(0, .85) * s, k, 2)
			for e in [-1, 1]: draw_circle(c + Vector2(.27 * e, -.08) * s, s * .18, k)
		"purify": # elos de corrente em cruz
			draw_line(c + Vector2(0, -1) * s, c + Vector2(0, 1) * s, col, 5); draw_line(c + Vector2(-.66, -.3) * s, c + Vector2(.66, -.3) * s, col, 5); draw_arc(c + Vector2(0, -.3) * s, s * .42, 0, TAU, 24, col, 3, true)
		"photo": draw_rect(Rect2(c + Vector2(-.95, -.5) * s, Vector2(1.9, 1.25) * s), col, false, 4); draw_arc(c + Vector2(0, .12) * s, s * .4, 0, TAU, 24, col, 4, true); draw_line(c + Vector2(-.4, -.72) * s, c + Vector2(.2, -.72) * s, col, 5); draw_circle(c + Vector2(.66, -.24) * s, s * .1, col)
		"dome": draw_arc(c + Vector2(0, .35) * s, s * .95, PI, TAU, 26, col, 4, true); draw_line(c + Vector2(-1.1, .35) * s, c + Vector2(1.1, .35) * s, col, 4); draw_circle(c + Vector2(0, .08) * s, s * .2, col)
		"s_observer": draw_polyline(_bow(c, s, -.62), col, 4, true); draw_polyline(_bow(c, s, .62), col, 4, true); draw_circle(c, s * .34, col)
		"s_bride": for i in 3: var o := c + Vector2((i - 1) * .62, .18 * absf(i - 1)) * s; draw_circle(o + Vector2(0, -.45) * s, s * .2, col); draw_colored_polygon(PackedVector2Array([o + Vector2(0, -.3) * s, o + Vector2(.3, .75) * s, o + Vector2(-.3, .75) * s]), Color(col, col.a * .8))
		"s_crianca":
			for i in 8: draw_arc(c, s * .8, i * TAU / 8 + t, i * TAU / 8 + t + .42, 6, col, 4, true)
			draw_circle(c + Vector2(-.25, -.1) * s, s * .1, col); draw_circle(c + Vector2(.25, -.1) * s, s * .1, col)
		"s_sem_rosto": draw_arc(c + Vector2(0, -.25) * s, s * .5, 0, TAU, 26, col, 4, true); for e in [-1, 1]: draw_arc(c + Vector2(.62 * e, .55) * s, s * .55, PI * (.5 if e < 0 else 1.0) - (1.2 if e < 0 else .0), PI * (.5 if e < 0 else 1.0) + (.0 if e < 0 else 1.2), 12, col, 5, true)
		"s_bruxa": _flame(c, s, col)
		"s_ceifador": draw_line(c + Vector2(.55, -.85) * s, c + Vector2(-.15, 1) * s, col, 5); draw_arc(c + Vector2(.1, -.1) * s, s * .85, -PI * .95, -PI * .36, 16, col, 7, true)
		"s_carcereiro": for i in 3: draw_arc(c + Vector2(-.6 + i * .6, .6 - i * .6) * s, s * .36, 0, TAU, 20, col, 4.5, true)
		"s_necromante": draw_circle(c + Vector2(0, -.15) * s, s * .66, col); draw_rect(Rect2(c + Vector2(-.34, .35) * s, Vector2(.68, .42) * s), col); for e in [-1, 1]: draw_circle(c + Vector2(.26 * e, -.1) * s, s * .18, Color(0, .08, .05)); draw_line(c + Vector2(.17 * e, .5) * s, c + Vector2(.17 * e, .8) * s, Color(0, .08, .05), 2)
		"s_imitador": for i in 2: var o := c + Vector2(-.3 + .6 * i, 0) * s; var q := Color(col, col.a * (1.0 if i else .5)); draw_circle(o + Vector2(0, -.5) * s, s * .28, q); draw_arc(o + Vector2(0, .75) * s, s * .5, PI, TAU, 16, q, 6, true)
		"s_rastejante": draw_arc(c + Vector2(0, .45) * s, s * .85, PI, TAU - .25, 22, col, 5, true); draw_colored_polygon(PackedVector2Array([c + Vector2(.5, .2) * s, c + Vector2(1.1, .2) * s, c + Vector2(.82, .7) * s]), col)
		"s_sineiro": draw_colored_polygon(PackedVector2Array([c + Vector2(-.95, .6) * s, c + Vector2(-.62, .25) * s, c + Vector2(-.5, -.55) * s, c + Vector2(-.2, -.9) * s, c + Vector2(.2, -.9) * s, c + Vector2(.5, -.55) * s, c + Vector2(.62, .25) * s, c + Vector2(.95, .6) * s]), col); draw_circle(c + Vector2(0, .85) * s, s * .2, col)
		"s_cirurgiao": draw_colored_polygon(PackedVector2Array([c + Vector2(.95, -1.0) * s, c + Vector2(.62, -.25) * s, c + Vector2(.10, .18) * s, c + Vector2(-.12, -.04) * s]), col); draw_line(c + Vector2(-.05, .10) * s, c + Vector2(-.9, .95) * s, col, 6, true); draw_arc(c + Vector2(-.45, -.45) * s, s * .36, 0, TAU, 22, col, 4, true)
		"s_mae": for i in 5: var a := -PI / 2 + (i - 2) * .55; var e := c + Vector2(0, .55) * s + Vector2(cos(a), sin(a)) * s * 1.35; draw_line(c + Vector2((i - 2) * .22, .9) * s, e, col, 4, true); draw_circle(e, s * .13, col)
		"s_devorador":
			var a := PackedVector2Array()
			for i in 40: var u := i / 39.0; a.append(c + Vector2.from_angle(u * 11 - t * 2) * s * (.08 + .92 * u))
			draw_polyline(a, col, 4, true)
		"s_infernal": _flame(c + Vector2(.25, 0) * s, s * .85, col); for i in 3: draw_line(c + Vector2(-1.05, -.3 + i * .4) * s, c + Vector2(-.45, -.3 + i * .4) * s, col, 3.5)
		"use": draw_arc(c, s * .8, .3, TAU - .3, 30, col, 4, true); draw_circle(c, s * .32, col)

func _bow(c: Vector2, s: float, h: float) -> PackedVector2Array: 
	var a := PackedVector2Array()
	for i in 15: var u := i / 14.0; a.append(c + Vector2(lerpf(-1, 1, u), sin(PI * u) * h) * s)
	return a
func _flame(c: Vector2, s: float, col: Color) -> void:
	var w := .08 * sin(t * 7); draw_colored_polygon(PackedVector2Array([c + Vector2(.05 + w, -1) * s, c + Vector2(.42, -.25) * s, c + Vector2(.62, .3) * s, c + Vector2(.38, .8) * s, c + Vector2(-.38, .8) * s, c + Vector2(-.62, .25) * s, c + Vector2(-.34, -.15) * s, c + Vector2(-.2, .05) * s]), col)
func soul_tint(c: Color) -> void: tint_c = c; soul_flash = 1.0

func _messages(W: float, H: float) -> void:
	var y := 118.0
	for i in toasts.size():
		var x: Dictionary = toasts[i]; var a := clampf(x.t * 4, 0, 1) * clampf((x.d - x.t) * 2, 0, 1); var mw := minf(W - 760, 640); mw = maxf(mw, 420); var ls := _wrap(x.s, 24, mw)
		for n in ls.size(): _txt(Vector2(W / 2, y + 28 * n), ls[n], 24, Color(x.c, a), HORIZONTAL_ALIGNMENT_CENTER, null, 7)
		y += ls.size() * 28 + 8
	if place_t > 0 and ttl[2] <= 0: _txt(Vector2(W / 2, H * .33), place_s.to_upper(), 32, Color(.93, .95, 1, clampf(place_t, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, ft, 8)
	if unlock_t > 0:
		var a := clampf(unlock_t, 0, 1) * clampf((5 - unlock_t) * 3, 0, 1); var sl: bool = Game.SOULS.has(unlock_p); var P: Dictionary = Game.SOULS[unlock_p] if sl else Game.POWERS[unlock_p]; var c := Vector2(W / 2, H * .42); draw_circle(c, 46, Color(.05, .2, .14, .8 * a)); draw_arc(c, 46 + 6 * sin(t * 5), 0, TAU, 40, Color(Game.COL.soul, a), 3, true); _icon(("s_" if sl else "") + unlock_p, c, 26, Color(.85, 1, .92, a))
		_txt(c + Vector2(0, 88), ("ALMA ABSORVIDA: " if sl else "PODER FORTALECIDO: ") + P.name.to_upper(), 30, Color(Game.COL.soul, a), HORIZONTAL_ALIGNMENT_CENTER); _txt(c + Vector2(0, 116), P.desc, 21, Color(.9, .94, 1, a), HORIZONTAL_ALIGNMENT_CENTER)

func _wrap(s: String, fs: int, w: float) -> PackedStringArray:
	var o := PackedStringArray(); var l := ""
	for x in s.split(" "):
		var n := x if l == "" else l + " " + x
		if fb.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and l != "": o.append(l); l = x
		else: l = n
	o.append(l); return o
