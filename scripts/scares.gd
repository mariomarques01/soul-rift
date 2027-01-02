class_name Scares extends Node
## Diretor de sustos. Dez técnicas, escolhidas pelo momento, com silêncio entre elas.
## Nunca assusta em combate, não repete a técnica anterior e respeita o ajuste "Sustos".

const ALL := ["jump", "fake", "double", "background", "mirror", "silent", "delayed", "psycho", "environment", "fourth", "cross", "stare", "hang"]
const OUT := ["jump", "background", "silent", "cross", "stare", "whispers"] # fora da mansão, só aparições sem dano
const LOUD := ["jump", "double", "delayed", "hang"]
var m: Mission
var calm := 9.0          # segundos até poder assustar de novo
var loud := 14.0          # os sustos fortes têm espera própria
var last := ""
var used := {}
var busy := false
var mirror: Node3D
var mirror_used := false
var armed := false        # susto atrasado esperando o jogador relaxar
var log: Array = []
var face: TextureRect

func _process(dt: float) -> void:
	if m.over or m.switching or m.boss: return
	if m.fighting or m.player.combat_t > 0 or m.player.dead or _near(): calm = maxf(calm, 4.0); return
	calm -= dt; loud -= dt; if m.stage == "mansion": _mirror()
	if calm <= 0 and not busy: play(pick())

func _near() -> bool:
	for f: Foe in get_tree().get_nodes_in_group("foes"): if f.global_position.distance_to(m.player.global_position) < 14: return true
	return false

func pick() -> String:
	var o := []
	for k in (ALL if m.stage == "mansion" else OUT):
		if k == last or k == "mirror" or (k in LOUD and (loud > 0 or Game.opt.scares < 2)): continue
		if k == "silent" and Game.opt.scares < 2: continue
		if k == "delayed" and m.broken == 0: continue
		if k == "fourth" and (used.get(k, 0) > 0 or m.time < 60): continue
		for i in 3 - mini(2, used.get(k, 0)): o.append(k) # as menos usadas pesam mais
	return o.pick_random() if o else "environment" if m.stage == "mansion" else "whispers"

func play(k: String) -> void:
	if Game.opt.scares == 0 and k != "environment": k = "environment" if m.stage == "mansion" else "whispers"
	busy = true; var r = await call("_" + k); busy = false
	if not is_instance_valid(m) or m.over: return
	if r == false: calm = 2.5; return
	last = k; used[k] = used.get(k, 0) + 1; log.append(k); calm = randf_range(9, 17) * (1.0 if m.stage == "mansion" else 1.5) * (.7 if Game.corruption_tier(m.player.corruption) >= 2 else 1.0)
	if k in LOUD: loud = randf_range(28, 48)

# ---- apoio
func _wait(t: float) -> void: await get_tree().create_timer(t, false).timeout
func _ok() -> bool: return is_instance_valid(m) and not m.over and not m.boss and not m.fighting and not m.player.dead and not m.switching

## Aparição: o modelo da entidade, sem ataque nem colisão.
func ghost(kind: String, pos: Vector3, pose: String, look := true) -> SpectreModel:
	var s: SpectreModel; var P: Dictionary = Observer.P if kind == "observer" else Bride.P if kind == "bride" else Wraith.P
	if Wraith.T.has(kind): s = Wraith.model(kind)
	else: s = Observer.model() if kind == "observer" else Bride.model()
	m.add_child(s); s.global_position = pos; var tc: Color = Game.ENTITIES[kind].color; s.aura(tc, .85, 2.3, .8); s.set_pose(P.get(pose, P.idle), 400)
	if look: var d := m.player.cam.global_position - pos; s.rotation.y = atan2(d.x, d.z)
	return s
func vanish(s: SpectreModel, t := .35) -> void:
	if not is_instance_valid(s): return
	var w := s.create_tween(); w.tween_method(func(v): s.mat.set_shader_parameter("dissolve", v), 0.0, 1.0, t); w.tween_callback(s.queue_free)
func kind() -> String: return m.roster.pick_random()

## Ponto livre à frente (graus 0) ou atrás (180) do jogador, na mesma sala e à vista.
func spot(deg: float, d: float) -> Variant:
	var v := (-m.player.aim_back()).rotated(Vector3.UP, deg_to_rad(deg)); var p := m.player.global_position
	for k in [1.0, .8, .6]:
		var q: Vector3 = p + v * d * k
		if d * k > 1.5 and m.player.clear_line(p + Vector3.UP, q + v * .5 + Vector3.UP): return q
	return null
func lights(on: bool) -> void:
	if m.stage == "mansion": for l in m.mansion.rooms[m.room].lights: l.visible = on
	m.player.lamp.visible = on
func whisper_at(deg: float) -> void: var s = spot(deg, 3.0); Sfx.at("whisper", s if s != null else m.player.global_position, 1.4)

const FACE := {
	observer = { chest = Vector3(4, 0, 0), head = Vector3(0, 0, 5), "arm.l" = Vector3(-96, 0, 10), "fore.l" = Vector3(-24, 0, 0), "hand.l" = Vector3(-20, 0, 0) },
	bride = { chest = Vector3(0, 0, 0), head = Vector3(2, 0, -6), jaw = Vector3(20, 0, 0), "arm.l" = Vector3(-70, 0, 30), "fore.l" = Vector3(-30, 0, 0), "hand.l" = Vector3(-10, 0, 0) },
}
## Ataque à câmera: surge colado, grita, some. Sem dano.
func _slam_face(k: String, silent := false) -> void:
	var c := m.player.cam; var f := -c.global_basis.z; f.y = 0; f = f.normalized(); var s := ghost(k, c.global_position + f * (1.75 + Wraith.T.get(k, {}).get("fz", 0.0)), "idle"); s.set_pose(FACE.get(k, Wraith.FACE), 500); s.global_position.y = c.global_position.y - (2.46 if k == "observer" else 2.12 if k == "bride" else Wraith.T[k].eye); s.mat.set_shader_parameter("near_fade", 0.0); m.player.model.visible = false; m.player.hide_body = .55
	s.mat.set_shader_parameter("heat", .7 if k == "observer" else .0); Fx.flash(c.global_position + f * .9, Color(.8, .88, 1), 2.2, 3, .6); var lz: float = m.player.lamp.position.z; m.player.lamp.position.z = .2
	if not silent: Sfx.play("sting", 1.0, 1, 0); Sfx.play("scream", 1.0, .85); Fx.kick(1.0); m.hud.glitch = .35; _buzz(220)
	var p0 := s.global_position; c.fov = maxf(40, c.fov - 9); s.stiff = 300
	for i in 3:
		s.global_position = p0 - f * [.34, .66, .95][i] + c.global_basis.x * [.10, -.07, .0][i]; s.rotation.z = [.16, -.12, .03][i]; s.jolt = [.5, .4, .25][i]; s.twitch = .3; await _wait(.055); if not is_instance_valid(s): return
	var hold := 0.0
	while hold < .36 and is_instance_valid(s): s.heal(get_process_delta_time()); s.global_position = p0 - f * .95 + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * .012; s.rotation.z = .03 + sin(hold * 60) * .03; await get_tree().process_frame; hold += get_process_delta_time()
	if is_instance_valid(s): s.jolt = 1.0; Soulfx.smoke(m, c.global_position + f * 1.1 - Vector3.UP * .5, Color(.30, .33, .40), .5, 5, .7, .5)
	vanish(s, .2); m.player.lamp.position.z = lz; await _wait(.25)
func _buzz(ms: int) -> void: if m.hud.touch: Input.vibrate_handheld(ms)

# ---- assombrações: o susto termina em um fantasma de verdade
const ENTRIES := ["face", "behind", "floor", "wall", "dark", "knock", "steps", "hang"]
var entry := ""
func haunt(force := "") -> void:
	busy = true; var o := ENTRIES.filter(func(e): return e != entry and (Game.opt.scares == 2 or not e in ["face", "dark", "hang", "steps"])); entry = force if force else ("behind" if Game.opt.scares < 2 else ["face", "dark"].pick_random()) if m.haunts == 0 else o.pick_random()
	if Game.opt.scares == 0: entry = "wall"
	var k := kind(); log.append("h:" + entry); await call("_h_" + entry, k); busy = false; if is_instance_valid(m): calm = maxf(calm, 8)
func _roar(f: Foe, v := 1.0) -> void:
	if f == null: return
	Sfx.at("scream" if f is Bride else "roar", f.center(), 1.6 * v, 1.0 if f is Bride else 1.35)
## Salta na câmera e continua ali.
func _h_face(k: String) -> void:
	Sfx.duck(1.8); await _wait(1.1); if not _ok(): return
	await _slam_face(k); if not _ok(): return
	var s = spot([0, 35, -35].pick_random(), 4.5); if s == null: s = spot(180, 3.5)
	if s != null: m.haunt_with(k, s)
## Respiração na nuca. Ele já está atrás.
func _h_behind(k: String) -> void:
	Sfx.duck(2.0); var s = spot(180, 2.6); Sfx.at("breath", s if s != null else m.player.global_position, 2.2); await _wait(1.5); if not _ok(): return
	s = spot(180, 2.9); if s == null: s = spot(90, 3)
	if s == null: return
	var f := m.haunt_with(k, s); if f: Sfx.play("sting", .8); _roar(f); m.threat_behind(f); Fx.kick(.5); _buzz(120)
## Mãos, depois o corpo: sai do assoalho.
func _h_floor(k: String) -> void:
	var s = spot([0, 25, -25].pick_random(), 3.6); if s == null: await _h_wall(k); return
	Sfx.at("creak", s, 1.8, .7); Fx.sigil(s, Game.COL.evil, 1.5, 2.0, 1.0); Soulfx.crack(m, s, Game.COL.evil, 1.8, 2.6); Catacomb.arms(m, s, .75, 6, 1.0, 1.5); await _wait(1.2); if not _ok(): return
	var f := m.haunt_with(k, s, true); if f: Sfx.at("slam", s, 1.6); _roar(f); Fx.spark(s + Vector3.UP * .2, Color(.5, .4, .35), 1.6, .8); Fx.kick(.6); _buzz(120)
## Ri do outro lado e atravessa a parede correndo.
func _h_wall(k: String) -> void:
	var a: float = m.player.yaw + [PI / 2, -PI / 2, .7, -.7].pick_random(); var p := m.player.global_position + Vector3(-sin(a), 0, -cos(a)) * 9.5; Sfx.at("laugh", p, 2.2); await _wait(1.7); if not _ok(): return
	p = m.player.global_position + Vector3(-sin(a), 0, -cos(a)) * 8.5; var f := m.haunt_with(k, p); if f: f.spawn_t = .5; _roar(f); m.flicker()
## A luz morre. Quando volta, ele está na sua frente e já te ergue do chão.
func _h_dark(k: String) -> void:
	Sfx.play("door_slam", 1); lights(false); Sfx.duck(3); await _wait(.9); Sfx.play("breath", 1); await _wait(1.3); if not _ok(): lights(true); return
	var s = spot(0, 3.4); if s == null: s = spot(180, 3)
	var f: Foe = m.haunt_with(k, s) if s != null else null; lights(true)
	if f: f.spawn_t = .25; f.tk = .1; Sfx.play("sting", 1, 1, 0); _roar(f, .8); Fx.kick(.9); m.hud.glitch = .3; _buzz(200)
## A cada piscada da luz ele está mais perto, sem nunca ser visto andando.
func _h_steps(k: String) -> void:
	var s = spot(0, 9.0); if s == null: await _h_dark(k); return
	var o := m.player.global_position; var d: Vector3 = (s as Vector3) - o; var L := d.length(); d = d.normalized(); Sfx.duck(4.5); var g := ghost(k, s, "idle")
	for i in 3:
		var at: Vector3 = o + d * L * [1.0, .72, .48][i]; g.global_position = at; g.visible = true; g.jolt = .6; g.twitch = .4; g.set_pose((Wraith.P if Wraith.T.has(k) else Bride.P if k == "bride" else Observer.P)[["idle", "stalk", "cast" if k != "observer" else "wind"][i]], 400); lights(true); Sfx.at("breath", at, 1.0 + i * .4, .9); var h := 0.0
		while h < .62 and is_instance_valid(g): g.heal(get_process_delta_time()); await get_tree().process_frame; h += get_process_delta_time()
		if not is_instance_valid(g): lights(true); return
		lights(false); g.visible = false; Sfx.play("creak", .4, .7); await _wait(.42); if not _ok(): lights(true); g.queue_free(); return
	g.queue_free(); var f := m.haunt_with(k, o + d * maxf(2.4, L * .30)); lights(true)
	if f: f.spawn_t = .25; Sfx.play("sting", 1, 1, 0); _roar(f); Fx.kick(.8); _buzz(180)
## Pinga algo do teto. Ele desce de cabeça para baixo, na altura dos seus olhos.
func _h_hang(k: String) -> void:
	if await _drop_face(k) == false: await _h_behind(k); return
	if not _ok(): return
	var s = spot([140, -140, 180].pick_random(), 3.4); if s != null: var f := m.haunt_with(k, s); if f: _roar(f, .8); m.threat_behind(f)
func _drop_face(k: String) -> Variant:
	if k == "rastejante": k = "bride"
	var s = spot(0, 2.0); if s == null: return false
	Sfx.at("creak", s + Vector3.UP * 3.5, 1.6, .6); Sfx.duck(2.2); await _wait(1.25); if not _ok(): return false
	s = spot(0, 1.6); if s == null: return false
	var c := m.player.cam; var g := ghost(k, s, "idle"); var e: float = 2.46 if k == "observer" else 2.12 if k == "bride" else Wraith.T[k].eye; g.rotation.z = PI; if g.aura_m: g.aura_k = .25
	g.set_pose({ chest = Vector3(-8, 0, 0), head = Vector3(-14, 0, 0), jaw = Vector3(20, 0, 0), "arm.l" = Vector3(-172, 0, 10), "fore.l" = Vector3(-16, 0, 0), "hand.l" = Vector3(-24, 0, 0) }, 300); g.mat.set_shader_parameter("fade_h", .0); if g.pre: g.pre.set_shader_parameter("fade_h", .0)
	var y := c.global_position.y + e; g.global_position.y = y + 2.6; Fx.flash(c.global_position - c.global_basis.z * .7, Color(.8, .88, 1), 2.0, 3.5, 1.0); var w := g.create_tween(); w.tween_property(g, "global_position:y", y - .12, .13).set_ease(Tween.EASE_IN); w.tween_property(g, "global_position:y", y, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(.10); Sfx.play("sting", 1.0, 1, 0); Sfx.play("scream", .9, 1.1); Fx.kick(.9); m.hud.glitch = .3; _buzz(200); await _wait(.75); if is_instance_valid(g): g.jolt = 1.0; vanish(g, .2)
	await _wait(.25); return true
## Três batidas. Você espera a quarta.
func _h_knock(k: String) -> void:
	var s = spot([120, -120].pick_random(), 5); Sfx.at("knock", s if s != null else m.player.global_position, 2.2); await _wait(3.2); if not _ok(): return
	if Game.opt.scares == 2: Sfx.play("glass", .8); await _slam_face(k)
	if not _ok(): return
	s = spot([160, -160].pick_random(), 3.6); if s != null: var f := m.haunt_with(k, s); if f: _roar(f, .7); m.threat_behind(f)

# ---- as dez técnicas
## 1. Entidade repentina com som intenso, depois de um instante de silêncio total.
func _jump() -> Variant:
	if m.player.velocity.length() < .5: return false
	Sfx.duck(1.6); await _wait(randf_range(.9, 1.3)); if not _ok(): return false
	await _slam_face(kind()); return true
## 2. Ameaça que não é nada: batida na parede, objeto que cai.
func _fake() -> Variant:
	var s = spot([150, -150, 90, -90].pick_random(), 5); if s == null: return false
	Sfx.at("creak", s, 1.3); await _wait(.9); if not _ok(): return false
	Sfx.at("slam", s, 1.5, 1.5); Fx.kick(.25); Fx.spark(s + Vector3.UP * .2, Color(.5, .45, .4), .8); var b := Mats.prop("book_set", m, s + Vector3.UP * .1, randf() * TAU, 1.1); b.rotation.z = .5; get_tree().create_timer(20).timeout.connect(func(): if is_instance_valid(b): b.queue_free())
	return true
## 3. Um susto, o alívio, e logo outro pelas costas.
func _double() -> Variant:
	var s = spot(0, 5.5); if s == null: return false
	Sfx.duck(1.0); await _wait(.7); if not _ok(): return false
	var g := ghost("bride", s, "scream"); Sfx.play("sting", .6, 1.3); Fx.kick(.4); await _wait(.45); vanish(g); await _wait(1.5); if not _ok(): return false
	whisper_at(180); await _wait(.5); if not _ok(): return false
	await _slam_face("observer"); return true
## 4. Silhueta parada no fundo; some quando é notada de perto.
func _background() -> Variant:
	var k := m.room; var o := []
	if m.stage != "mansion": for a in [0, 12, -12, 22, -22]: for L in [15.0, 11.0]: var q = spot(a, L); if q != null and (q as Vector3).distance_to(m.player.global_position) > 7.5: o.append(q)
	if m.stage == "mansion": for d in m.mansion.rooms[k].doors: o.append(m.mansion.center(k + d) + Vector3(d.x, 0, d.y) * 2.0)
	var best = null; for p in o: if (p - m.player.global_position).normalized().dot(-m.player.aim_back()) > .55 and m.player.clear_line(m.player.cam.global_position, p + Vector3.UP * 1.6): best = p
	if best == null: return false
	var g := ghost(kind(), best, "idle"); var t := 0.0
	while t < 7.0 and _ok() and is_instance_valid(g) and g.global_position.distance_to(m.player.global_position) > 6.5: await _wait(.1); t += .1
	vanish(g, .5); Sfx.at("whisper", best, .8); return true
## 5. No espelho há alguém atrás de você. Ao virar, não há ninguém.
func _mirror() -> void:
	if mirror == null: return
	var cam: Camera3D = mirror.get_meta("cam"); var vp: SubViewport = mirror.get_meta("vp"); var d := mirror.global_position - m.player.global_position; var near := d.length() < 6.5 and mirror.is_visible_in_tree() and d.normalized().dot(-m.player.aim_back()) > .25
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if near else SubViewport.UPDATE_DISABLED
	m.player.double.visible = near
	if not near: return
	var n := mirror.global_basis.z; var c := m.player.cam.global_position; var o := mirror.global_position; var rc := c - 2 * n * (c - o).dot(n); cam.global_position = rc; cam.look_at(rc + n, Vector3.UP)
	# janela do espelho como tronco deslocado
	var loc := mirror.global_basis.inverse() * (o - rc); cam.set_frustum(MIRROR.y, Vector2(loc.x, loc.y), maxf(.05, loc.z), 30)
	if mirror_used or Game.opt.scares == 0 or d.length() > 4.2 or busy: return
	mirror_used = true; busy = true; log.append("mirror"); var b := m.player.aim_back(); var g := ghost("bride", m.player.global_position + b * 1.25 + b.cross(Vector3.UP) * .55, "idle")
	for i: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false): i.layers = 1 << 10 # só a câmera do espelho vê
	Sfx.play("whisper", 1.1, .7); await _wait(1.3); if is_instance_valid(g): g.set_pose(Bride.P.scream, 300); Sfx.play("sting", .55, .8); m.flicker(); await _wait(.5); vanish(g, .15)
	busy = false; calm = 20; last = "mirror"
const MIRROR := Vector2(1.5, 2.3)
func make_mirror(k: Vector2i) -> void:
	var r: Dictionary = m.mansion.rooms[k]; var wall = null
	for d in Mansion.DIRS: if not r.doors.has(d): wall = d
	if wall == null: return
	mirror = Node3D.new(); r.node.add_child(mirror); mirror.position = Vector3(wall.x, 0, wall.y) * (Mansion.S / 2 - .30) + Vector3.UP * 1.45; mirror.rotation.y = atan2(-wall.x, -wall.y); var gold := Mats.solid(Color(.42, .30, .12), .35, .6); var S := MIRROR
	for x in [-1, 1]: Mats.box(Vector3(.13, S.y + .26, .12), gold, Vector3(x * (S.x / 2 + .06), 0, 0), mirror); Mats.box(Vector3(S.x + .26, .13, .12), gold, Vector3(0, x * (S.y / 2 + .06), 0), mirror)
	Mats.sphere(.16, gold, Vector3(0, S.y / 2 + .2, 0), mirror); var vp := SubViewport.new(); vp.size = Vector2i(260, 400) if Game.opt.quality == 0 else Vector2i(390, 600); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; mirror.add_child(vp); var cam := Camera3D.new(); cam.cull_mask = 0xFFFFF & ~(1 << 11); vp.add_child(cam); cam.current = true
	var q := QuadMesh.new(); q.size = S; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_texture = vp.get_texture(); mt.albedo_color = Color(.72, .80, .86); mt.uv1_scale = Vector3(-1, 1, 1); mt.uv1_offset = Vector3(1, 0, 0); mt.texture_repeat = true; Mats.mesh(q, mt, Vector3(0, 0, .03), mirror); mirror.set_meta("cam", cam); mirror.set_meta("vp", vp)
	for c in r.node.get_children(): for p in c.get_children(): if p is Node3D and String(p.name).contains("pictureframe") and absf(c.position.x - wall.x * 5.9) < .1 and absf(c.position.z - wall.y * 5.9) < .1: p.queue_free()
## 6. Está ali, parada, sem nenhum som. Só se vê ao olhar.
func _silent() -> Variant:
	var s = spot(180, 3.4); if s == null: return false
	Sfx.duck(4.0); var g := ghost(kind(), s, "stalk"); var t := 0.0
	while t < 9 and _ok() and is_instance_valid(g):
		var d := g.global_position + Vector3.UP * 1.5 - m.player.cam.global_position
		if d.normalized().dot(-m.player.cam.global_basis.z) > .82: await _wait(.55); vanish(g, .12); _buzz(40); return true
		if d.length() > 7.5: break
		await get_tree().process_frame; t += get_process_delta_time()
	vanish(g, .2); return true
## 7. Porta range, nada acontece, a música volta... e então vem.
func _delayed() -> Variant:
	whisper_at(180); await _wait(1.2); m.flicker(); await _wait(2.5); if not _ok(): return false
	Sfx.play("reward", .25, .6); await _wait(randf_range(4.5, 7.5)); if not _ok(): return false
	await _slam_face(kind()); return true
## 8. A casa mente: passos a mais, nome de sala errado, vida que parece cair, quadro que mudou.
func _psycho() -> Variant:
	match randi() % 4:
		0: for i in 7: Sfx.at("step", m.player.global_position + m.player.aim_back() * (4.5 - i * .5), 2.6, .8); await _wait(.42 - i * .02)
		1: m.hud.place(["Você já esteve aqui", "Seu quarto", "Sala 303", "Não vire"].pick_random())
		2: m.hud.lie = 2.2; Sfx.play("heart", .8)
		3: # a sala que você acabou de deixar não é a mesma
			for p in m.mansion.rooms[m.room].node.find_children("*pictureframe*", "", true, false): p.material_override.set_shader_parameter("mood", 1.0)
			whisper_at(120)
	return true
## 9. Portas batem, luzes morrem, móveis levitam.
func _environment() -> Variant:
	match randi() % 4:
		0: m.flicker()
		1: lights(false); Sfx.play("door_slam", .8, .9); await _wait(1.6); lights(true); Sfx.play("creak", .6)
		2:
			var n := 0
			for c in m.mansion.rooms[m.room].node.get_children():
				if n < 3 and c is Node3D and ("chair" in c.scene_file_path or "book" in c.scene_file_path or "candle" in c.scene_file_path or "lamp" in c.scene_file_path):
					n += 1; var y: float = c.position.y; var r: Vector3 = c.rotation; var w: Tween = c.create_tween(); w.tween_property(c, "position:y", y + randf_range(.7, 1.3), 2.2).set_trans(Tween.TRANS_SINE); w.parallel().tween_property(c, "rotation", r + Vector3(.5, .8, .4), 2.2); w.tween_interval(.4); w.tween_property(c, "position:y", y, .18).set_ease(Tween.EASE_IN); w.parallel().tween_property(c, "rotation", r, .18); w.tween_callback(func(): Sfx.play("slam", .7, 1.6); Fx.kick(.3))
			if n == 0: return false
			Sfx.play("whisper", .8, .7)
		3: for d in m.mansion.rooms[m.room].doors: Sfx.at("door_slam", m.mansion.center(m.room) + Vector3(d.x, 0, d.y) * 6, 1.3, 1.2); await _wait(.28)
	return true
## 11. Atravessa o caminho lá na frente, rápido demais para ter certeza.
func _cross() -> Variant:
	var s = spot(randf_range(-10, 10), 8.0); if s == null or s.distance_to(m.player.global_position) < 4: return false
	var side := m.player.aim_back().cross(Vector3.UP) * (1.0 if randf() < .5 else -1.0); var g := ghost(kind(), s + side * 3.2, "stalk", false); g.rotation.y = atan2(-side.x, -side.z); Sfx.at("breath", s + side * 2, 1.6, 1.2); var w := g.create_tween(); w.tween_property(g, "global_position", s - side * 3.4, .62)
	for i in 5: await _wait(.11); if is_instance_valid(g) and Game.opt.quality > 0: Fx.afterimage(g, Game.ENTITIES.observer.color, .35)
	vanish(g, .18); await _wait(.4); Sfx.at("laugh" if randf() < .5 else "whisper", s - side * 3, .9); return true
## 12. De costas, encarando o nada. Se você olhar, só a cabeça se vira.
func _stare() -> Variant:
	var s = spot([55, -55, 80, -80].pick_random(), 4.6); if s == null: return false
	var k := kind(); if k == "rastejante": k = "bride"
	var g := ghost(k, s, "idle"); g.rotation.y += PI; Sfx.at("cry" if randf() < .6 else "whisper", s, 1.1); var t := 0.0
	while t < 9 and _ok() and is_instance_valid(g):
		var d := g.global_position + Vector3.UP * 1.5 - m.player.cam.global_position
		if d.normalized().dot(-m.player.cam.global_basis.z) > .88 or d.length() < 2.6:
			await _wait(.9); if not is_instance_valid(g): return true
			var p := g.pose.duplicate(); p.head = Vector3(4, 155, 0); p.jaw = Vector3(18, 0, 0); g.set_pose(p, 260); Sfx.at("creak", s, 1.6, 2.1); Sfx.play("sting", .45, .8); _buzz(60); await _wait(.8); if is_instance_valid(g): g.jolt = 1; vanish(g, .22)
			return true
		if d.length() > 9: break
		await get_tree().process_frame; t += get_process_delta_time()
	vanish(g, .4); return true
## 13. Pendurado no teto.
func _hang() -> Variant: return await _drop_face(kind())
## Vozes em volta, a lanterna hesita.
func _whispers() -> Variant:
	for i in 3: whisper_at([150, -150, 180][i]); await _wait(.7)
	if randf() < .6: m.flicker()
	return true
## 10. A entidade mexe no próprio jogo. Curto, e nunca toca no progresso salvo.
func _fourth() -> Variant:
	m.hud.fourth = ["save", "pause", "hour"].pick_random(); m.hud.fourth_t = 3.4; Sfx.duck(3.2); m.hud.glitch = .3; await _wait(2.6); Sfx.play("sting", .5, .6); m.hud.glitch = .5; await _wait(.9); return true
