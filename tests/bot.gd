extends Node
## Robô que joga uma partida inteira pelos mesmos comandos do jogador.
## godot --headless --fixed-fps 60 res://tests/bot.tscn -- <seed> <rota: full|close|early|die> [ameaça]
var m: Mission
var p: Player
var mode := "full"
var t := 0.0
var stuck := 0.0
var lastp := Vector3.ZERO
var side := 1.0
var log_t := 0.0
var sd := 1
var rank := 0 # fase mais funda já pisada
var first := 0
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); sd = int(a[0]); mode = a[1]; Game.persist = false; Game.opt.autofire = mode != "die"; Game.threat_max = 10; Game.threat = int(a[2]) if a.size() > 2 else 1; Game.phase = int(a[3]) if a.size() > 3 and a[3].is_valid_int() else 0; rank = Game.phase; first = Game.phase; seed(sd); m = Mission.new(); m.fixed_seed = sd; m.finished.connect(_end); add_child(m); m.hud.bot = true; p = m.player
func _end(r: Dictionary) -> void:
	var want: String = { full = "win", close = "win", early = "extract", die = "dead" }[mode]; var s: Dictionary = r.stats
	print("bot seed %d %s: %s em %.0fs | dano %.0f capt %d kills %d cr %d ess %d poderes %s | sustos %s" % [sd, mode, r.how, r.time, s.dmg_taken, s.caps, s.kills, r.credits, r.essence, r.unlocked, m.scares.log]); get_tree().quit(0 if r.how == want or (mode != "die" and r.how == "dead" and "--mortal" in OS.get_cmdline_user_args()) else 1)
func _physics_process(dt: float) -> void:
	if m.over: return
	var rk: int = { mansion = 0, grave = 1, crypt = 2, church = 3, hospital = 4 }[m.stage]; if rk < rank: printerr("FALHOU: voltou para ", m.stage); get_tree().quit(1)
	rank = rk
	t += dt; var c: Dictionary = p.cmd; for k in c: c[k] = Vector2.ZERO if k == "move" else false
	if mode in ["full", "close"] and not "--mortal" in OS.get_cmdline_user_args(): p.hp = maxf(p.hp, 40)
	if t > (700 if first < 2 else 550 if first == 2 else 400): printerr("TRAVOU seed %d fase %s sala %s selos %d pos %s alvo %s luta %s vivos %d portas %s seres %s troca %s" % [sd, [m.stage, m.beaten, m.grave_won, m.time], m.room, m.broken, p.global_position, m.cur.get("text", ""), m.fighting, m.wave_alive, m.inter.map(func(i): return [i.text, i.pos]), get_tree().get_nodes_in_group("foes").map(func(f): return [f.id, f.state, f.hp, f.weak, f.real, f.spawn_t, f.rite, f.global_position]), [m.switching, p.dead, p.locked, p.rites.kind]]); get_tree().quit(1)
	if p.dead or m.switching: return
	if p.grip: c.free = fmod(t, .16) < .08; c.purify = fmod(t, 3) < .1; return
	var fs := get_tree().get_nodes_in_group("foes")
	if fs and mode != "die": _fight(fs, dt); return
	if mode == "die" and m.fighting: return
	if m.fighting: return
	var i := _next()
	if i.is_empty(): if m.stage == "grave" and not m.grave_won: _goto(Mission.GRAVE_AT + Vector3(0, 0, 6), .5, dt); return
	if i.is_empty() and m.stage == "crypt" and m.crypt_root.opened and not m.boss and not "mae" in m.beaten: _goto(Mission.CRYPT_AT, .5, dt); return
	if i.is_empty() and m.stage == "church" and m.church_root.opened and not m.boss and not "sineiro" in m.beaten: _goto(Mission.CHURCH_AT + Vector3(0, 0, 1), .5, dt); return
	if i.is_empty() and m.stage == "hospital" and m.hospital_root.opened and not m.boss and not "cirurgiao" in m.beaten: _goto(Mission.HOSPITAL_AT + Vector3(0, 0, 1), .5, dt); return
	if i.is_empty(): return
	_goto(i.pos, i.r * .7, dt)
func _next() -> Dictionary:
	var order := ["ABRIR BAÚ", "LER", "QUEBRAR SELO", "PURIFICAR", "ABRIR O CEMITÉRIO"]
	if mode == "early" and m.broken > 0 or m.stage == "grave": order = ["EXTRAIR"] if mode != "full" else ["DESCER À CRIPTA"]
	if m.stage == "crypt": order = ["ACENDER ALTAR", "SUBIR À IGREJA" if mode == "full" else "EXTRAIR"]
	if m.stage == "church": order = ["TOCAR SINO", "IR AO HOSPITAL" if mode == "full" else "EXTRAIR"]
	if m.stage == "hospital": order = ["PEGAR REMÉDIOS", "LIGAR ENERGIA", "EXTRAIR"]
	if mode == "die": order = ["QUEBRAR SELO"]
	for o in order:
		var b := {}; var bd := 1e9
		for i in m.inter:
			if i.text != o or (o == "ABRIR O CEMITÉRIO" and m.broken < 3) or (m.stage == "grave" and i.pos.x < 200) or (m.stage == "crypt" and i.pos.x < 600) or (m.stage == "church" and i.pos.x < 1100) or (m.stage == "hospital" and i.pos.x < 1500): continue
			var d: float = i.pos.distance_to(p.global_position); if d < bd: bd = d; b = i
		if b: return b
	return {}
func _goto(w: Vector3, r: float, dt: float) -> void:
	var tg := w
	if m.stage == "crypt": tg = m.crypt_root.path(p.global_position, w)
	if m.stage == "church": tg = m.church_root.path(p.global_position, w)
	if m.stage == "hospital": tg = m.hospital_root.path(p.global_position, w)
	if m.stage == "mansion":
		var a := m.mansion.at(p.global_position); var b := m.mansion.at(w)
		if a != b:
			var ds := m.mansion.distances(b); for d in m.mansion.rooms[a].doors: if ds[a + d] < ds[a]: var door := m.mansion.center(a) + Vector3(d.x, 0, d.y) * 6; var of := p.global_position - door; var lat: float = absf(of.x if d.x == 0 else of.z); tg = door + Vector3(d.x, 0, d.y) * (1.6 if lat < .8 else -2.0); break
	var v := tg - p.global_position; v.y = 0; if p.global_position.distance_to(lastp) < .02: stuck += dt
	else: stuck = maxf(0, stuck - dt * .5)
	lastp = p.global_position
	if Vector2(w.x - p.global_position.x, w.z - p.global_position.z).length() < r: p.cmd.use = true; stuck = 0; return
	if stuck > .4: v = v.rotated(Vector3.UP, 1.5 * side); if stuck > 1.1: stuck = 0; side = -side
	_face(v, dt); var l := v.normalized().rotated(Vector3.UP, -p.yaw); p.cmd.move = Vector2(l.x, l.z)
func _face(v: Vector3, dt: float) -> void: p.yaw = lerp_angle(p.yaw, atan2(-v.x, -v.z), minf(1, dt * 9)); p.pitch = lerpf(p.pitch, -.05, dt * 5)
func _fight(fs: Array, dt: float) -> void:
	var f: Foe = null; var bd := 1e9
	for x: Foe in fs: var d := x.global_position.distance_to(p.global_position) - (20 if x.weak else 0) + (0 if x.real else 4); if d < bd: bd = d; f = x
	var v := f.global_position - p.global_position; _face(v, dt); var l := v.normalized().rotated(Vector3.UP, -p.yaw); var d := v.length(); var c := p.cmd
	if m.stage in ["crypt", "church", "hospital"] and not m.boss and not p.clear_line(p.global_position + Vector3.UP * 1.3, f.global_position + Vector3.UP * 1.3): c.move = Vector2.ZERO; return
	if f.weak: c.move = Vector2(l.x, l.z) if d > 4 else Vector2.ZERO; c.use = d < 6.5; return
	c.fire = true; c.move = Vector2(side, .6 if d < 4 else -.5 if d > 8 else 0).limit_length(1); if fmod(t, 2.5) < dt: side = -side
	c.blink = fmod(t, 6) < .1; c.soul0 = fmod(t, 3) < .1; c.soul1 = fmod(t + 1.5, 3) < .1; c.burst = d < 5 and fmod(t, 5) < .1; c.demon = p.corruption >= 76; c.purify = fmod(t, 2) < .1 and p.rites.focus() != null and not (p.rites.resists(p.rites.focus()) and Game.known.get(p.rites.focus().id, false)); c.photo = fmod(t, 1.5) < .1 and p.rites.needs_photo() and p.rites.focus() != null; c.dome = d < 4 and fmod(t, 3) < .1
	var hot := f.state in ["lunge"] or (f.state in ["wind", "scream", "combo", "slam", "swing", "graves"] and f.st > .45); for o in m.orbs: if o.node.global_position.distance_to(p.global_position) < 2: hot = true
	for s in m.shocks: if absf(Vector2(p.global_position.x - s.c.x, p.global_position.z - s.c.z).length() - s.r) < 1.6: hot = true
	c.dodge = hot and randf() < .12
