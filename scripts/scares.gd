class_name Scares extends Node
## Diretor de sustos. Dez técnicas, escolhidas pelo momento, com silêncio entre elas.
## Nunca assusta em combate, não repete a técnica anterior e respeita o ajuste "Sustos".

const ALL := ["jump", "fake", "double", "background", "mirror", "silent", "delayed", "psycho", "environment", "fourth"]
const LOUD := ["jump", "double", "delayed"]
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
	if m.over or m.stage != "mansion" or m.switching: return
	if m.fighting or m.player.combat_t > 0 or m.player.dead or _near(): calm = maxf(calm, 4.0); return
	calm -= dt; loud -= dt; _mirror()
	if calm <= 0 and not busy: play(pick())

func _near() -> bool:
	for f: Foe in get_tree().get_nodes_in_group("foes"): if f.global_position.distance_to(m.player.global_position) < 14: return true
	return false

func pick() -> String:
	var o := []
	for k in ALL:
		if k == last or k == "mirror" or (k in LOUD and (loud > 0 or Game.opt.scares < 2)): continue
		if k == "silent" and Game.opt.scares < 2: continue
		if k == "delayed" and m.broken == 0: continue
		if k == "fourth" and (used.get(k, 0) > 0 or m.time < 60): continue
		for i in 3 - mini(2, used.get(k, 0)): o.append(k) # as menos usadas pesam mais
	return o.pick_random() if o else "environment"

func play(k: String) -> void:
	if Game.opt.scares == 0 and k != "environment": k = "environment"
	busy = true; var r = await call("_" + k); busy = false
	if not is_instance_valid(m) or m.over: return
	if r == false: calm = 2.5; return
	last = k; used[k] = used.get(k, 0) + 1; log.append(k); calm = randf_range(9, 17) * (.7 if Game.corruption_tier(m.player.corruption) >= 2 else 1.0)
	if k in LOUD: loud = randf_range(28, 48)

# ---- apoio
func _wait(t: float) -> void: await get_tree().create_timer(t, false).timeout
func _ok() -> bool: return is_instance_valid(m) and not m.over and m.stage == "mansion" and not m.fighting and not m.player.dead and not m.switching

## Aparição: o modelo da entidade, sem ataque nem colisão.
func ghost(kind: String, pos: Vector3, pose: String, look := true) -> SpectreModel:
	var s: SpectreModel; var P: Dictionary = Observer.P if kind == "observer" else Bride.P if kind == "bride" else Wraith.P
	if Wraith.T.has(kind): s = Wraith.model(kind)
	elif kind == "observer":
		s = SpectreModel.make("observer", { rim_col = Observer.PURPLE, rim = 1.15, gain = .62, fade_h = .85 }); s.attach("head", Mats.sphere(.186, Mats.shader("eye"), Vector3(0, .285, .045), null))
	else:
		s = SpectreModel.make("bride", { rim_col = Bride.PALE, rim = .5, fade_h = .06, lace = 1.0, rough = .88, wind = .6, stain = 1.0 }); s.scale = Vector3.ONE * 1.04
		for x in [-1, 1]: s.attach("head", Mats.sphere(.0168, Mats.glow(Color(.85, .90, .95), 1.15), Vector3(.0367 * x, .1299, .1132), null))
	m.add_child(s); s.global_position = pos; s.set_pose(P.get(pose, P.idle), 400)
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
	for l in m.mansion.rooms[m.room].lights: l.visible = on
	m.player.lamp.visible = on
func whisper_at(deg: float) -> void: var s = spot(deg, 3.0); Sfx.at("whisper", s if s != null else m.player.global_position, 1.4)

const FACE := {
	observer = { chest = Vector3(4, 0, 0), head = Vector3(0, 0, 5), "arm.l" = Vector3(-96, 0, 10), "fore.l" = Vector3(-24, 0, 0), "hand.l" = Vector3(-20, 0, 0) },
	bride = { chest = Vector3(0, 0, 0), head = Vector3(2, 0, -6), jaw = Vector3(20, 0, 0), "arm.l" = Vector3(-84, 0, -8), "fore.l" = Vector3(-14, 0, 0), "hand.l" = Vector3(-34, 0, 0) },
}
## Ataque à câmera: surge colado, grita, some. Sem dano.
func _slam_face(k: String, silent := false) -> void:
	var c := m.player.cam; var f := -c.global_basis.z; f.y = 0; f = f.normalized(); var s := ghost(k, c.global_position + f * 1.75, "idle"); s.set_pose(FACE.get(k, Wraith.FACE), 500); s.global_position.y = c.global_position.y - (2.40 if k == "observer" else 2.20 if k == "bride" else Wraith.T[k].eye); s.mat.set_shader_parameter("near_fade", 0.0); m.player.model.visible = false; m.player.hide_body = .55
	s.mat.set_shader_parameter("heat", .7 if k == "observer" else .0); Fx.flash(c.global_position + f * .9, Color(.8, .88, 1), 2.2, 3, .6)
	if not silent: Sfx.play("sting", 1.0, 1, 0); Sfx.play("scream", 1.0, .85); Fx.kick(1.0); m.hud.glitch = .35; _buzz(220)
	var w := s.create_tween(); w.tween_property(s, "global_position", s.global_position - f * .95, .14).set_ease(Tween.EASE_IN); await _wait(.5); vanish(s, .2); await _wait(.25)
func _buzz(ms: int) -> void: if m.hud.touch: Input.vibrate_handheld(ms)

# ---- assombrações: o susto termina em um fantasma de verdade
const ENTRIES := ["face", "behind", "floor", "wall", "dark", "knock"]
var entry := ""
func haunt(force := "") -> void:
	busy = true; var o := ENTRIES.filter(func(e): return e != entry and (Game.opt.scares == 2 or not e in ["face", "dark"])); entry = force if force else ("behind" if Game.opt.scares < 2 else ["face", "dark"].pick_random()) if m.haunts == 0 else o.pick_random()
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
	Sfx.at("creak", s, 1.8, .7); Fx.sigil(s, Game.COL.evil, 1.5, 2.0, 1.0); await _wait(1.0); if not _ok(): return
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
	for d in m.mansion.rooms[k].doors: o.append(m.mansion.center(k + d) + Vector3(d.x, 0, d.y) * 2.0)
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
	for c in r.node.get_children(): for p in c.get_children(): if p is Node3D and p.scene_file_path.contains("pictureframe") and absf(c.position.x - wall.x * 5.9) < .1 and absf(c.position.z - wall.y * 5.9) < .1: p.queue_free()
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
			for p in m.mansion.rooms[m.room].node.find_children("pictureframe*", "", true, false): p.rotation.z += PI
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
## 10. A entidade mexe no próprio jogo. Curto, e nunca toca no progresso salvo.
func _fourth() -> Variant:
	m.hud.fourth = ["save", "pause", "hour"].pick_random(); m.hud.fourth_t = 3.4; Sfx.duck(3.2); m.hud.glitch = .3; await _wait(2.6); Sfx.play("sting", .5, .6); m.hud.glitch = .5; await _wait(.9); return true
