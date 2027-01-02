extends Node
class Stub extends Mission:
	func _ready() -> void: pass
	func _physics_process(_d: float) -> void: pass
	func _process(_d: float) -> void: pass
	func perfect_dodge() -> void: pass
	func power_used(_b: String) -> void: pass
## Regras, progresso salvo e mapas. Sai com código 1 se algo falhar.
var bad := 0
func ok(c: bool, s: String) -> void:
	if not c: bad += 1; printerr("FALHOU: ", s)
func _ready() -> void:
	Game.persist = false; _save(); _economy(); await _maps(); await _foes(); await _touch(); print("unit: ", "OK" if bad == 0 else "%d falhas" % bad); get_tree().quit(1 if bad else 0)
func _save() -> void:
	Game.credits = 321; Game.power_lv.blink = 3; Game.notes = [1.0, 4.0]; Game.opt.sens = 1.7; var d = JSON.parse_string(JSON.stringify(Game.snapshot())); Game.credits = 0; Game.power_lv.blink = 0; Game.opt.sens = 1.0; Game.restore(d)
	ok(Game.credits == 321 and Game.power_lv.blink == 3 and is_equal_approx(Game.opt.sens, 1.7), "salvar e carregar")
	Game.restore({ credits = "x", weapon = "bazuca", weapon_lv = [], threat = 99.0, opt = { sens = null } }); ok(Game.credits == 321 and Game.weapon == "pistol" and Game.threat == Game.threat_max, "save corrompido não quebra")
	Game.restore(JSON.parse_string("{\"v\":2,\"captured\":{\"observer\":3},\"known\":{\"bride\":true}}")); ok(Game.captured.observer == 3 and Game.captured.infernal == 0 and Game.known.bride and not Game.known.imitador and Game.captured.size() == Game.ENTITIES.size(), "save antigo ganha os fantasmas novos"); Game.captured.observer = 0; Game.known.bride = false
	Game.restore(JSON.parse_string("{\"notes\":[2]}")); ok(2 in Game.notes, "registro lido não se repete após carregar")
	# almas: só as capturadas, sem repetir, no máximo duas
	ok(Game.SOULS.size() == Game.ENTITIES.size() - 1 and Game.SOULS.keys().all(func(x): return Game.ENTITIES.has(x)), "toda espécie tem um poder"); var c0: Dictionary = Game.captured.duplicate()
	Game.restore({ captured = { bruxa = 2, ceifador = 1, infernal = 1 }, souls = ["bruxa", "bruxa"] }); ok(Game.souls == ["bruxa", ""], "alma repetida sai"); Game.restore({ souls = ["devorador", 7] }); ok(Game.souls == ["", ""], "alma não capturada sai"); Game.restore({ souls = "x" }); ok(Game.souls == ["", ""], "almas corrompidas não quebram")
	Game.restore({ captured = { bruxa = 2 } }); ok(Game.souls.size() == 2 and not "" in Game.souls, "save antigo já vem com almas equipadas"); Game.souls = ["bruxa", "ceifador"]; ok(not Game.equip_soul("infernal", false) and Game.equip_soul("infernal") and Game.souls == ["ceifador", "infernal"], "troca de alma"); ok(JSON.parse_string(JSON.stringify(Game.snapshot())).souls == ["ceifador", "infernal"], "almas salvas")
	# fases: só para a frente, e a partida seguinte começa na última alcançada
	Game.phase = 0; Game.reach(1); Game.reach(0); ok(Game.phase == 1, "fase não volta"); ok(int(JSON.parse_string(JSON.stringify(Game.snapshot())).phase) == 1, "fase salva"); Game.restore({ phase = 9.0 }); ok(Game.phase == Game.PHASES.size() - 1, "fase inválida é limitada"); Game.phase = 0; Game.restore({ captured = { gravedigger = 1 } }); ok(Game.phase == 2, "save antigo que venceu o Coveiro segue na cripta"); Game.restore({ phase = 2.0, captured = { mae = 1 } }); ok(Game.phase == 3, "save que venceu a Mãe segue na igreja"); Game.restore({ phase = 3.0, captured = { sineiro = 1 } }); ok(Game.phase == 4, "save que venceu o Sineiro segue no hospital"); Game.captured.sineiro = 0; Game.captured.mae = 0; Game.captured.gravedigger = 0; Game.phase = 0
	var ig := Church.new(); ig.plan()
	for a in Church.BELLS.map(func(b): return b + Vector3(.75, 0, 0)) + [Vector3(0, 0, 1)]: # dá para chegar a pé em cada sino e no altar
		var c := Church.START; var i := 0
		while c.distance_to(a) > 1.3 and i < 90: i += 1; c = ig.path(c, a)
		ok(c.distance_to(a) <= 1.3, "igreja: caminho até %s" % a)
	ig.free()
	var ho := Hospital.new(); ho.plan()
	for a in Hospital.PANELS.map(func(q): return q[0] + q[1] * 1.1) + [Hospital.MEDS - Vector3(.9, 0, 0), Vector3(0, 0, 1), Vector3(-16, 0, 30), Vector3(16, 0, 30)]: # cada quadro, os remédios, a cirurgia e os corredores
		var c := Hospital.START; var i := 0
		while c.distance_to(a) > 1.3 and i < 160: i += 1; c = ho.path(c, a)
		ok(c.distance_to(a) <= 1.3, "hospital: caminho até %s" % a)
	ho.free()
	Game.captured = c0; Game.souls = ["", ""]
func _economy() -> void:
	Game.credits = 249; ok(not Game.buy_weapon("shotgun"), "sem crédito não compra"); Game.credits = 250; ok(Game.buy_weapon("shotgun") and Game.credits == 0 and Game.weapon_lv.shotgun == 1, "compra"); Game.power_lv.burst = 0; Game.essence = 999; ok(not Game.buy_power("burst"), "poder selado não melhora")
	ok(Game.corruption_tier(25) == 0 and Game.corruption_tier(26) == 1 and Game.corruption_tier(51) == 2 and Game.corruption_tier(76) == 3 and Game.corruption_tier(100) == 4, "faixas de corrupção")
func _maps() -> void:
	for a in Catacomb.ALTARS + [Vector2i(7, 7), Vector2i(7, 3)]: # dá para chegar a pé em cada altar, no salão e na câmara
		var k := Catacomb.new(); k.opened = true; var c := Catacomb.cell(Catacomb.START); var i := 0
		while c != a and i < 90: i += 1; c = Catacomb.cell(k.path(Catacomb.mid(c), Catacomb.mid(a)))
		ok(c == a, "caminho da cripta até %s" % a); k.free()
	for s in 60:
		var m := Mansion.new(); add_child(m); m.generate(s + 1); ok(m.distances(m.start).size() == 9, "mapa %d ligado" % s); ok(m.seals.size() == 3 and not m.start in m.seals and not m.boss in m.seals, "selos %d" % s)
		await get_tree().physics_frame; await get_tree().physics_frame; var sp := m.get_world_3d().direct_space_state; var sh := CapsuleShape3D.new(); sh.radius = .42; sh.height = 1.7
		for k in m.rooms: for d in m.rooms[k].doors: for f in [.35, .55, .8, 1.0]: # corredor livre do meio da sala até a porta
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform.origin = m.center(k) + Vector3(d.x, 0, d.y) * 6 * f + Vector3.UP * .9; ok(sp.intersect_shape(q, 1).is_empty(), "porta bloqueada seed %d %s %s %.2f %s" % [s + 1, k, d, f, m.rooms[k].theme])
		m.free()
func _foes() -> void:
	Fx.attach(Node3D.new()); add_child(Fx.root.get_parent()); var p := Player.new(); add_child(p); var r := []
	for c in [Observer, Bride]:
		var f: Foe = c.new(); add_child(f); f.setup(null, p, Vector3(3, 0, 0)); f.spawn_t = 0; f.gone.connect(func(_x, cap): r.append(cap)); f.hit(f.hp * .8, Vector3.ZERO); ok(f.weak and f.alive, "enfraquece"); var h := f.hp; f.hit(1, Vector3.ZERO); ok(f.hp < h, "fraco ainda leva dano")
		for i in 130: f.capture_tick(1 / 60.0, .62)
	ok(r == [true, true], "captura conclui")
	ok(Game.power_lv.purify >= 1 and Game.power_lv.dome >= 1, "poderes de luz liberados")
	# telecinese: prende, solta tocando rápido, redoma impede
	p.iframe = 0; var g: Foe = Observer.new(); add_child(g); g.setup(null, p, Vector3(4, 0, 0)); g.spawn_t = 0; g.state = "hold"; ok(p.seize(g, "choke") and p.grip.kind == "choke", "agarra"); var v0 := p.hp
	for i in 12: p._gripped(1 / 60.0)
	ok(p.hp < v0, "estrangulamento tira vida"); p.mission = Stub.new()
	for i in 40:
		if p.grip: p.was = { free = i % 2 == 1 }; p.cmd.free = i % 2 == 0; p._gripped(1 / 60.0)
	ok(p.grip.is_empty() and g.state == "recover", "tocar rápido solta"); p.cmd.free = false; p.was = {}
	p.iframe = .3; g.state = "hold"; ok(not p.seize(g, "lift"), "esquiva escapa"); p.iframe = 0; p.rites.dome_t = 3; p.rites.dome = MeshInstance3D.new(); add_child(p.rites.dome); p.rites.dome.global_position = p.global_position; ok(not p.seize(g, "lift") and not p.shove(Vector3.FORWARD, 9, 5), "redoma protege"); p.rites.dome_t = 0
	var hp := g.hp; g.hit(1, Vector3.FORWARD, false, .85); ok(g.push.length() > .5, "tiro empurra o fantasma"); hp = g.hp; g.purify(g.hp_max * .5); ok(g.alive and g.hp < hp, "purificar fere"); g.purify(g.hp_max); ok(not g.alive and g.pure, "purificar liberta"); p.mission = null; p.hp = p.hp_max
	p.corruption = 95; p.add_corruption(10); ok(p.demon > 0, "100% transforma"); p.demon = .001; p._timers(.1); ok(p.crash > 0 and p.corruption < 30, "depois fica vulnerável"); p.iframe = 0; var v := p.hp; p.hurt(10, Vector3.ZERO); ok(is_equal_approx(v - p.hp, 15), "vulnerável leva 1,5x"); p.iframe = .3; v = p.hp; p.hurt(10, Vector3.ZERO); ok(p.hp == v, "esquiva protege")

func _ev(h: Hud, id: int, p: Vector2, on: bool) -> void: var e := InputEventScreenTouch.new(); e.index = id; e.position = p; e.pressed = on; h._input(e)
func _drag(h: Hud, id: int, p: Vector2, r: Vector2) -> void: var e := InputEventScreenDrag.new(); e.index = id; e.position = p; e.relative = r; h._input(e)
## Dedos na tela: um só dedo mira e atira; tocar e segurar PURIFICAR fazem coisas diferentes.
func _touch() -> void:
	Game.opt.autofire = false; Game.opt.sens = 1.0; var m := Mission.new(); m.fixed_seed = 3; add_child(m); var h := m.hud; var p := m.player; h.touch = true; m.haunt_t = 999; m.scares.calm = 999; await get_tree().create_timer(.5).timeout
	var f := h.pos_of("fire"); var y := p.yaw; var am := p.ammo; _ev(h, -7, f, true)
	for i in 12: _drag(h, -7, f + Vector2(-9 * i, 0), Vector2(-9, 0)); await get_tree().physics_frame
	ok(p.yaw > y + .12 and p.ammo < am, "botão de tiro mira e atira com o mesmo dedo"); _ev(h, -7, f, false); await get_tree().physics_frame; await get_tree().physics_frame; ok(not p.cmd.fire, "soltar para de atirar")
	y = p.yaw; f.x = h.size.x - 8; _ev(h, 2, h.pos_of("fire"), true); _drag(h, 2, f, Vector2.ZERO); y = p.yaw; await get_tree().create_timer(.4).timeout; ok(p.yaw < y - .2, "borda da tela continua girando"); _ev(h, 2, f, false)
	# meia tela arrastada: devagar mira fino, rápido vira perto de 90 a 150 graus
	var y0 := p.yaw
	for c in [[90, 45.0, 90.0], [14, 85.0, 150.0]]:
		p.target = null; var tot := 0.0; h.look_v = 0; var q0 := Vector2(h.size.x * .96, h.size.y * .4); _ev(h, 5, q0, true)
		for i in c[0]: var b4 := p.yaw; _drag(h, 5, q0 - Vector2(700.0 / c[0] * (i + 1), 0), Vector2(794, -207)); await get_tree().process_frame; await get_tree().physics_frame; tot += angle_difference(b4, p.yaw)
		_ev(h, 5, q0, false); print("unit giro em %d quadros: %.0f graus" % [c[0], rad_to_deg(tot)]); ok(rad_to_deg(tot) > c[1] and rad_to_deg(tot) < c[2], "giro da câmera fora da faixa")
	p.yaw = y0; p.cam_yaw = y0
	for a in h.B: for b in h.B: if a != b: ok(h.pos_of(a).distance_to(h.pos_of(b)) > (h.rad(a) + h.rad(b)) * 1.05, "botões %s e %s separados" % [a, b])
	p.snap(m.mansion.center(m.mansion.start), 0); await get_tree().create_timer(.3).timeout; h.haunted = 1; var q := h.pos_of("purify"); var g := m.spawn("observer", p.global_position - p.cam.global_basis.z * Vector3(1, 0, 1) * 2.5, p.global_position, 0); g.spawn_t = 0; g.tk = 99; g.stun = 99; await get_tree().physics_frame
	_ev(h, 1, q, true); await get_tree().create_timer(.1).timeout; _ev(h, 1, q, false); await get_tree().create_timer(.1).timeout; ok(p.rites.kind == "purify" and p.rites.dome_t <= 0, "toque purifica"); ok(g.rite == "purify", "fantasma preso no ritual"); await get_tree().create_timer(3.8).timeout
	ok(not is_instance_valid(g) or g.pure and not g.alive, "exorcismo vira cinzas"); ok(p.rites.kind == "", "ritual termina")
	# sem mira falha; a Noiva resiste; o clarão a prende na foto
	var mk := func(k): var x: Foe = m.spawn(k, p.global_position - p.cam.global_basis.z * Vector3(1, 0, 1) * 2.5, p.global_position, 0); x.spawn_t = 0; x.tk = 99; x.stun = 99; return x
	p.pitch = 0; g = mk.call("bride"); await get_tree().physics_frame; var gp := g.position; g.position += p.cam.global_basis.x * 9; p.energy = 100; p.cds.purify = 0; p.rites.purify(); ok(p.rites.kind == "miss" and g.rite == "", "fora da mira falha"); await get_tree().create_timer(.7).timeout
	g.position = gp; p.energy = 100; p.cds.purify = 0; Game.known.bride = false; ok(not h.shown("photo"), "flash escondido antes da falha"); p.rites.purify(); ok(p.rites.broke, "pacto resiste"); await get_tree().create_timer(2.8).timeout
	ok(g.alive and g.rite == "" and Game.known.bride and p.rites.ready_for("photo"), "falha libera o flash"); h.haunted = 1; ok(h.shown("photo"), "botão flash aparece"); g.stun = 99; g.position = p.global_position - p.cam.global_basis.z * Vector3(1, 0, 1) * 3; p.pitch = 0
	p.rites.photo(); await get_tree().create_timer(2.1).timeout; ok(not is_instance_valid(g) or g.photo, "presa na fotografia"); ok(not h.pola.is_empty(), "foto aparece"); p.cds.purify = 9; p.cds.dome = 0; p.rites.kind = ""
	p.energy = 100; h.haunted = 1; _ev(h, 1, q, true); await get_tree().create_timer(.9).timeout; _ev(h, 1, q, false); ok(p.rites.dome_t > 0, "segurar abre o círculo"); await get_tree().create_timer(1.0).timeout
	p.energy = 100; var z := p.global_position; var d := h.pos_of("dodge"); for i in 2: _ev(h, 4, d, true); await get_tree().create_timer(.06).timeout; _ev(h, 4, d, false); await get_tree().create_timer(.06).timeout
	ok(p.cds.blink > 0, "dois toques na esquiva saltam"); ok(z != p.global_position, "salto desloca"); await _powers(m, p); m.queue_free()
## Cada alma, usada pelo botão diante de dois alvos, gasta energia, entra em recarga e deixa o corpo livre.
func _powers(m: Mission, p: Player) -> void:
	var h := m.hud; p.god = true; for x in get_tree().get_nodes_in_group("foes"): x.die(false)
	for id in Game.SOULS:
		Game.captured[id] = 1; Game.souls = [id, ""]; p.snap(m.mansion.center(m.mansion.start) + Vector3(0, 0, 3), 0); var a := []
		for s in [-1, 1]: var f := m.spawn("ceifador", p.global_position + Vector3(s, 0, -4), p.global_position, 0); f.spawn_t = 0; f.tk = 99; f.stun = 99; f.hp_max = 900; f.hp = 900; a.append(f)
		p.energy = 100; p.corruption = 0; p.pitch = 0; p.cam_pitch = 0; h.haunted = 1; await get_tree().create_timer(.1).timeout; ok(h.shown("soul0") and not h.shown("soul1"), "botão da alma " + id); var hp0: float = a[0].hp + a[1].hp; var q := h.pos_of("soul0"); _ev(h, 2, q, true); await get_tree().create_timer(.06).timeout; _ev(h, 2, q, false); ok(p.cds[id] > 0 and p.energy < 90, "alma gasta energia: " + id)
		await get_tree().create_timer(3.4).timeout; ok(not p.souls.drive and p.souls.lift == 0, "corpo livre: " + id)
		if not id in ["crianca", "necromante", "imitador"]: ok(not is_instance_valid(a[0]) or not is_instance_valid(a[1]) or a[0].hp + a[1].hp < hp0, "alma fere: " + id)
		for x in get_tree().get_nodes_in_group("foes"): x.die(false)
		p.souls.clear()
