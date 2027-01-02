class_name Hub extends Node3D
## Bunker: cena 3D viva com menus rápidos por cima.

signal deploy
const TABS := [["mission", "MISSÃO"], ["arsenal", "ARSENAL"], ["powers", "PODERES"], ["cells", "CONTENÇÃO"], ["options", "AJUSTES"]]
var cam: Camera3D
var hero: HunterModel
var tab := "mission"
var ui: Control
var body: VBoxContainer
var nav := {}
var money: Label
var ess: Label
var t := 0.0
var cells: Array = []
var guns: Node3D
var result := {}
const VIEW := { mission = [Vector3(-1.1, 1.75, 4.5), Vector3(-1.75, 1.25, 0)], arsenal = [Vector3(-.8, 1.7, 2.9), Vector3(-1.05, 1.25, 0)], powers = [Vector3(-1.0, 1.9, 3.1), Vector3(-1.3, 1.3, 0)], cells = [Vector3(.2, 1.9, 1.7), Vector3(.3, 1.55, -5)], options = [Vector3(-1.5, 2.3, 6), Vector3(-1.8, 1.2, 0)] }
var scroll: ScrollContainer
var shown := ""
var cp: Vector3 = VIEW.mission[0]
var ct: Vector3 = VIEW.mission[1]

func _ready() -> void:
	var we := WorldEnvironment.new(); we.environment = Mats.environment("bunker"); add_child(we); Fx.attach(self); var metal := Mats.room(5, Color(.10, .125, .16), Color(.14, .165, .2)); var dark := Mats.room(5, Color(.06, .07, .09), Color(.08, .095, .12))
	Mats.box(Vector3(18, .2, 16), dark, Vector3(0, -.1, -2), self); Mats.box(Vector3(18, 6, .3), metal, Vector3(0, 3, -7.6), self); for s in [-1, 1]: Mats.box(Vector3(.3, 6, 16), metal, Vector3(7.5 * s, 3, -2), self); Mats.cyl(.16, .16, 15, Mats.solid(Color(.2, .12, .08), .5, .6), Vector3(6.9 * s, 4.4, -2), self).rotation.x = PI / 2
	Mats.box(Vector3(18, .3, 16), dark, Vector3(0, 5.6, -2), self); Mats.cyl(1.25, 1.1, .22, metal, Vector3(0, .05, 0), self); var tr := TorusMesh.new(); tr.inner_radius = 1.08; tr.outer_radius = 1.14; Mats.mesh(tr, Mats.glow(Game.COL.tech, 2.2), Vector3(0, .17, 0), self)
	var k := SpotLight3D.new(); k.light_color = Color(.85, .93, 1); k.light_energy = 6; k.spot_range = 11; k.spot_angle = 27; k.position = Vector3(1.6, 5, 3.4); add_child(k); k.look_at(Vector3(0, .9, 0)); k.shadow_enabled = Game.opt.quality > 0; Mats.omni(Game.COL.tech, 1.9, 6, Vector3(-2.2, 1.6, 1), self); Mats.omni(Color(1, .5, .25), 1.5, 7, Vector3(4.8, 3, -3), self)
	hero = HunterModel.new(); hero.position.y = .16; hero.rotation.y = -.22; add_child(hero)
	var i := 0
	var show: Array = Game.captured.keys().filter(func(k): return Game.captured[k] > 0 and not k in Game.BOSSES); show.reverse(); show = (show + ["observer", "bride"].filter(func(k): return not k in show)).slice(0, 2); show.append("gravedigger"); SpectreModel.keep(show)
	for id in show: _cell(id, Vector3(-2.3 + i * 2.5, 0, -5.4)); i += 1
	Mats.prop("crates_stacked", self, Vector3(5.6, 0, -1.4), -.5, 1, false, Color(.5, .55, .65)); Mats.prop("table_medium_long", self, Vector3(4.3, 0, -.2), -.9, 1.3, false, Color(.4, .42, .5)); Mats.prop("shelf_A_big", self, Vector3(-7, 1.7, -2), PI / 2, 1.8, false, Color(.4, .42, .5)); var g := Guns.make("shotgun"); g.position = Vector3(4.2, 1.42, 0); g.rotation = Vector3(0, .6, PI / 2); add_child(g)
	cam = Camera3D.new(); cam.fov = 48; add_child(cam); cam.current = true; cam.position = cp; cam.look_at(ct); _ui(); Sfx.music("loop_bunker"); show_tab("mission"); if result: _results()
	create_tween().tween_callback(func(): hero.shot("cast", 1.0)).set_delay(.8)

func _cell(id: String, p: Vector3) -> void:
	var c: Color = Game.ENTITIES[id].color; var m := Mats.room(5, Color(.12, .14, .18), Color(.16, .19, .24)); Mats.cyl(.95, .85, .4, m, p + Vector3(0, .2, 0), self); Mats.cyl(.85, .95, .5, m, p + Vector3(0, 3.35, 0), self)
	var has: bool = Game.captured[id] > 0; var gl := StandardMaterial3D.new(); gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gl.albedo_color = Color(c.r, c.g, c.b, .13 if has else .05); gl.roughness = .05; gl.metallic_specular = 1; gl.rim_enabled = true; gl.emission_enabled = true; gl.emission = c; gl.emission_energy_multiplier = .25 if has else .04; Mats.cyl(.8, .8, 2.8, gl, p + Vector3(0, 1.8, 0), self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t2 := TorusMesh.new(); t2.inner_radius = .8; t2.outer_radius = .87; for y in [.42, 3.1]: Mats.mesh(t2, Mats.glow(c if has else Color(.2, .22, .3), 2 if has else 1), p + Vector3(0, y, 0), self)
	if not has: return
	Mats.omni(c, 2.0, 4.5, p + Vector3(0, 1.6, .9), self); var f: Node3D
	if id == "gravedigger": f = Gravedigger.make_shovel(); f.rotation.x = .12; f.scale = Vector3.ONE * .95
	else: f = Foe.create(id); f.set_physics_process(false); f.scale = Vector3.ONE * .95
	f.position = p + Vector3(0, .75 if id == "gravedigger" else .5, 0); add_child(f); cells.append([f, p, randf() * 6])

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl); ui = Control.new(); ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(ui); var mg := MarginContainer.new(); mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mg.mouse_filter = Control.MOUSE_FILTER_IGNORE; for s in ["left", "right"]: mg.add_theme_constant_override("margin_" + s, 46)
	for s in ["top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 24)
	ui.add_child(mg); var v := Ui.col(16); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; mg.add_child(v); var top := Ui.row(26); v.add_child(top); top.add_child(Ui.label("SOUL RIFT", 42, Color.WHITE, true)); top.add_child(Ui.grow()); money = Ui.label("", 26, Game.COL.gold); ess = Ui.label("", 26, Game.COL.soul); top.add_child(money); top.add_child(ess)
	var h := Ui.row(18); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h); var n := Ui.col(8); n.custom_minimum_size.x = 176; h.add_child(n)
	for x in TABS: var b := Ui.button(x[1], show_tab.bind(x[0]), Game.COL.tech, 23); b.custom_minimum_size.y = 62; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; n.add_child(b); nav[x[0]] = b
	var wrap := Ui.col(0); wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(wrap); var p := Ui.panel(); wrap.add_child(p); body = Ui.col(10); body.custom_minimum_size.x = 470; scroll = ScrollContainer.new(); scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.scroll_deadzone = 14; p.add_child(scroll); scroll.add_child(body); body.minimum_size_changed.connect(_fit); get_viewport().size_changed.connect(_fit); h.add_child(Ui.grow())

## O painel acompanha o conteúdo até o fim da tela; daí em diante, rola com o dedo.
func _fit() -> void:
	scroll.custom_minimum_size = Vector2(0, minf(body.get_combined_minimum_size().y, get_viewport().get_visible_rect().size.y - 148))
func _pass(n: Node) -> void:
	for c in n.get_children():
		if c is Control and not c is Slider and c.mouse_filter == Control.MOUSE_FILTER_STOP: c.mouse_filter = Control.MOUSE_FILTER_PASS
		_pass(c)

func show_tab(k: String) -> void:
	tab = k; money.text = "%d créditos" % Game.credits; ess.text = "%d essência" % Game.essence
	for n in nav: nav[n].modulate = Color.WHITE if n == k else Color(.62, .66, .78)
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	match k:
		"mission": _mission()
		"arsenal": _arsenal()
		"powers": _powers()
		"cells": _cells()
		"options": body.custom_minimum_size.x = 470; body.add_child(Ui.label("AJUSTES", 30, Color.WHITE, true)); body.add_child(Ui.options())
	if k != shown: shown = k; scroll.scroll_vertical = 0
	_pass(body); _fit.call_deferred()

func _mission() -> void:
	var ph := Game.phase; body.add_child(Ui.label(Game.PHASES[ph].to_upper(), 32, Color.WHITE, true)); var tr := Ui.row(); body.add_child(tr)
	for i in Game.PHASES.size(): tr.add_child(Ui.label(("✓ " if i < ph else "") + Game.PHASES[i].get_slice(" ", 0) + ("  >" if i < Game.PHASES.size() - 1 else ""), 19, Game.COL.gold if i == ph else Game.COL.soul if i < ph else Game.COL.dim))
	body.add_child(Ui.para(["Sua equipe entrou nesta casa há três noites. Quebre os três selos e atravesse o portal. Você pode sair antes com o que já pegou.", "Você já passou pela mansão. Atravesse os corredores de covas e enfrente O Coveiro.", "Você já venceu o cemitério. Acenda os três altares sob a terra e enfrente a Mãe da Cripta.", "Você saiu da cripta. Toque os três sinos da igreja e enfrente O Sineiro.", "Você silenciou a igreja. Religue a luz do hospital e enfrente O Cirurgião." if Game.captured.cirurgiao == 0 else "Você fechou o hospital. Volte com mais ameaça ou comece outra jornada."][ph], 20)); var r := Ui.row(); body.add_child(r)
	var l := Ui.label("AMEAÇA %d" % Game.threat, 26, Game.COL.evil); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var mv := func(d): Game.threat = clampi(Game.threat + d, 1, Game.threat_max); Game.save_game(); show_tab("mission")
	r.add_child(l); var a := Ui.button("-", mv.bind(-1), Game.COL.evil); a.disabled = Game.threat <= 1; var b := Ui.button("+", mv.bind(1), Game.COL.evil); b.disabled = Game.threat >= Game.threat_max; for x in [a, b]: x.custom_minimum_size.x = 62; r.add_child(x)
	body.add_child(Ui.para("Recompensas x%.2f   Vida das entidades x%.2f%s" % [Game.threat_loot(), Game.threat_hp(), "" if Game.threat < Game.threat_max or Game.threat_max >= 10 else "\nVença um chefe para liberar a próxima ameaça."], 18)); var w := Ui.row(); body.add_child(w); w.add_child(Ui.label("Arma: " + Game.WEAPONS[Game.weapon].name, 21, Game.WEAPONS[Game.weapon].color)); w.add_child(Ui.grow()); w.add_child(Ui.label("Vitórias: %d" % Game.wins, 20, Game.COL.dim)); var eq := Game.souls.filter(func(x): return x != ""); body.add_child(Ui.para("Almas: " + (" + ".join(eq.map(func(x): return Game.SOULS[x].name)) if eq else "nenhuma (capture um fantasma)"), 19, Game.COL.soul))
	if ph > 0:
		var rs := Ui.button("NOVA JORNADA DESDE A MANSÃO", Callable(), Game.COL.dim, 18); rs.pressed.connect(func():
			if rs.has_meta("sure"): Game.phase = 0; Game.save_game(); show_tab("mission")
			else: rs.set_meta("sure", true); rs.text = "TOQUE DE NOVO PARA CONFIRMAR")
		body.add_child(rs)
	body.add_child(Ui.button("INICIAR MISSÃO" if ph == 0 else "CONTINUAR: " + Game.PHASES[ph].get_slice(" ", 0).to_upper(), func(): Sfx.play("ui_ok"); deploy.emit(), Game.COL.tech, 30, true))

func _card(c: Color) -> Array: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Ui.style(Color(.06, .075, .13, .92), Color(c, .5), 1, 10, 14)); body.add_child(p); var v := Ui.col(5); p.add_child(v); return [p, v]
func _buy(r: Control, label: String, cost: int, cur: int, c: Color, f: Callable) -> void:
	var b := Ui.button("%s  %d" % [label, cost], _try_buy.bind(f), c, 20); b.disabled = cur < cost; b.custom_minimum_size.y = 46; r.add_child(b)

func _try_buy(f: Callable) -> void:
	if f.call(): Sfx.play("reward", .6); hero.shot("cast", 1.4); show_tab(tab)
	else: Sfx.play("deny")

func _arsenal() -> void:
	body.add_child(Ui.label("ARSENAL", 30, Color.WHITE, true))
	for id in Game.WEAPONS:
		var w: Dictionary = Game.WEAPONS[id]; var lv: int = Game.weapon_lv[id]; var v: Control = _card(w.color)[1]; var r := Ui.row(); v.add_child(r); r.add_child(Ui.label(w.name, 24, w.color)); r.add_child(Ui.grow()); r.add_child(Ui.pips(lv, Game.MAX_LV, w.color)); v.add_child(Ui.para(w.desc, 18)); var r2 := Ui.row(10); v.add_child(r2)
		r2.add_child(Ui.label("Dano %d%s  Pente %d" % [roundi(Game.weapon_dmg(id)), " x%d" % w.pellets if w.pellets > 1 else "", w.clip], 18, Game.COL.text)); r2.add_child(Ui.grow())
		if lv > 0: var e := Ui.button("EQUIPADA" if Game.weapon == id else "EQUIPAR", func(): Game.weapon = id; hero.set_gun(id); hero.shot("shoot"); Game.save_game(); show_tab("arsenal"), w.color, 20); e.disabled = Game.weapon == id; e.custom_minimum_size.y = 46; r2.add_child(e)
		if lv < Game.MAX_LV: _buy(r2, "COMPRAR" if lv == 0 else "MELHORAR", Game.weapon_cost(id), Game.credits, Game.COL.gold, Game.buy_weapon.bind(id))
	for id in Game.UPGRADES:
		var u: Dictionary = Game.UPGRADES[id]; var r := Ui.row(); body.add_child(r); var x := Ui.col(0); x.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(x); var hh := Ui.row(); x.add_child(hh); hh.add_child(Ui.label(u.name, 20)); hh.add_child(Ui.pips(Game.up_lv[id], Game.MAX_LV, Game.COL.tech)); x.add_child(Ui.para(u.desc, 16)); if Game.up_lv[id] < Game.MAX_LV: _buy(r, "+1", Game.up_cost(id), Game.credits, Game.COL.gold, Game.buy_up.bind(id))

func _powers() -> void:
	body.add_child(Ui.label("PODERES", 30, Color.WHITE, true)); body.add_child(Ui.para("Cada espécie capturada entrega a alma dela: leve até duas na missão. Capturar a mesma de novo a fortalece.", 19))
	var miss := 0
	for id in Game.SOULS:
		if not Game.has_soul(id): miss += 1; continue
		var s: Dictionary = Game.SOULS[id]; var c: Color = Game.ENTITIES[id].color.lightened(.15); var on: bool = id in Game.souls; var v: Control = _card(c if on else Color(c, .35))[1]; var r := Ui.row(); v.add_child(r); r.add_child(Ui.label(s.name, 24, c)); r.add_child(Ui.grow()); r.add_child(Ui.label("Força x%.2f" % Game.soul_mult(id), 17, Game.COL.dim)); v.add_child(Ui.para(s.desc, 18))
		var r2 := Ui.row(); v.add_child(r2); r2.add_child(Ui.label("Energia %d   Corrupção %+d" % [s.cost, s.corr], 17)); r2.add_child(Ui.grow()); var b := Ui.button("TIRAR" if on else "EQUIPAR" if "" in Game.souls else "TROCAR", func(): (Game.drop_soul(id) if on else Game.equip_soul(id)); Game.save_game(); Sfx.play("ui_ok", .7); hero.shot("cast", 1.4); show_tab("powers"), c, 20); b.custom_minimum_size.y = 46; r2.add_child(b)
	if miss: body.add_child(Ui.para("%d almas ainda vagam pela mansão. Enfraqueça um fantasma e segure CAPTURAR." % miss, 18, Game.COL.dim))
	body.add_child(Ui.label("DO CAÇADOR", 24, Color.WHITE, true)); body.add_child(Ui.para("Salto e grito aumentam a corrupção. Os de luz limpam.", 18))
	for id in Game.POWERS:
		var p: Dictionary = Game.POWERS[id]; var lv: int = Game.power_lv[id]; var c: Color = Game.ENTITIES[p.from].color if p.from else p.color; var v: Control = _card(c if lv else Color(.4, .44, .55))[1]; var r := Ui.row(); v.add_child(r); r.add_child(Ui.label(p.name if lv else "PODER SELADO", 24, c if lv else Game.COL.dim)); r.add_child(Ui.grow()); r.add_child(Ui.pips(lv, Game.MAX_LV, c))
		if lv == 0: v.add_child(Ui.para("Capture um fantasma para absorver." if id == "blink" else "Capture uma segunda espécie para absorver.", 19)); continue
		v.add_child(Ui.para(p.desc, 18)); var r2 := Ui.row(); v.add_child(r2); r2.add_child(Ui.label("Energia %d   Corrupção %+d   Força x%.2f" % [p.cost, p.corr, Game.power_mult(id)], 17)); r2.add_child(Ui.grow()); if lv < Game.MAX_LV: _buy(r2, "MELHORAR", Game.power_cost(id), Game.essence, Game.COL.soul, Game.buy_power.bind(id))
	var d: Control = _card(Game.COL.evil)[1]; d.add_child(Ui.label("Forma do Vazio (suprema)", 24, Game.COL.evil)); d.add_child(Ui.para("A partir de 76% de corrupção você pode se transformar. Em 100% acontece sozinho. Depois, seu corpo fica vulnerável.", 18))

func _cells() -> void:
	body.custom_minimum_size.x = 400; body.add_child(Ui.label("CONTENÇÃO", 30, Color.WHITE, true))
	for id in Game.ENTITIES:
		var e: Dictionary = Game.ENTITIES[id]; var n: int = Game.captured[id]; var v: Control = _card(e.color if n else Color(.4, .44, .55))[1]; var r := Ui.row(); v.add_child(r); r.add_child(Ui.label(e.name if n else "???", 23, e.color if n else Game.COL.dim)); r.add_child(Ui.grow()); r.add_child(Ui.label(("Derrotado x%d" if id == "gravedigger" else "Capturado x%d") % n, 18, Game.COL.dim)); v.add_child(Ui.para(e.hint if n else "Ainda não contido.", 17)); if n and Game.SOULS.has(id): v.add_child(Ui.para("Alma: " + Game.SOULS[id].name, 17, e.color.lightened(.25)))
	body.add_child(Ui.para("Registros da equipe: %d de %d" % [Game.notes.size(), Mission.LORE.size()], 19, Color(.95, .88, .7)))

func _results() -> void:
	var r := result; var bg := ColorRect.new(); bg.color = Color(0, 0, .02, .78); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(bg); var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.add_child(c); var k: Color = { win = Game.COL.gold, extract = Game.COL.tech, dead = Game.COL.evil }[r.how]; var p := Ui.panel(k, .95); c.add_child(p); var v := Ui.col(12); v.custom_minimum_size.x = 560; p.add_child(v)
	v.add_child(Ui.label({ win = { mae = "A MÃE DA CRIPTA DESCANSA", sineiro = "O SINEIRO SE CALOU", cirurgiao = "O CIRURGIÃO LARGOU A FACA" }.get(r.boss, "O COVEIRO CAIU"), extract = "EXTRAÇÃO SEGURA", dead = "VOCÊ FOI LEVADO" }[r.how], 40, k, true)); var s: Dictionary = r.stats; var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 60); v.add_child(g)
	for x in [["Créditos", "+%d" % r.credits, Game.COL.gold], ["Essência", "+%d" % r.essence, Game.COL.soul], ["Capturas", str(s.caps), Color.WHITE], ["Destruídos", str(s.kills), Color.WHITE], ["Fase", Game.PHASES[r.phase].get_slice(" ", 0), Color.WHITE], ["Tempo", "%d:%02d" % [int(r.time) / 60, int(r.time) % 60], Color.WHITE]]: g.add_child(Ui.label(x[0], 23, Game.COL.dim)); g.add_child(Ui.label(x[1], 23, x[2]))
	if r.lost > 0: v.add_child(Ui.para("Ao cair, você perdeu %d créditos. Extrair antes garante tudo." % r.lost, 20, Game.COL.evil))
	for u in r.get("souls", []): v.add_child(Ui.label("Alma absorvida: " + Game.SOULS[u].name, 23, Game.ENTITIES[u].color.lightened(.2)))
	for u in r.unlocked: v.add_child(Ui.label("Poder fortalecido: " + Game.POWERS[u].name, 23, Game.COL.soul))
	if r.next: v.add_child(Ui.label("Ameaça %d liberada" % Game.threat_max, 23, Game.COL.evil))
	v.add_child(Ui.button("CONTINUAR", func(): bg.queue_free(); show_tab("arsenal" if Game.credits >= Game.weapon_cost(Game.weapon) else "mission"), k, 26, true)); Sfx.play("reward" if r.how != "dead" else "lock", .8)

func _process(dt: float) -> void:
	t += dt; var w: Array = VIEW[tab]; cp = cp.lerp(w[0], minf(1, dt * 3.5)); ct = ct.lerp(w[1], minf(1, dt * 3.5)); cam.position = cp + Vector3(sin(t * .4) * .06, sin(t * .3) * .04, 0); cam.look_at(ct); hero.drive(Vector2.ZERO, tab == "arsenal", dt)
	for c in cells: c[0].position.y = c[1].y + (.75 if c[0] is not Foe else .5) + sin(t * 1.3 + c[2]) * .07; c[0].rotation.y = sin(t * .5 + c[2]) * .5
