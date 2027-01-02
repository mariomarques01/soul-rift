class_name Mission extends Node3D
## Uma partida: explorar, quebrar selos, fenda opcional, O Coveiro e extração.

signal finished(r: Dictionary)

const LORE := [
	"Diário de Ilsa: \"Ligamos o Projeto Eclipse às 3h03. Às 3h04 alguém bateu do lado de dentro.\"",
	"Rádio da equipe: \"Aqui é o Tomás. Se ouvirem minha voz pedindo ajuda... não sou eu.\"",
	"Carta da noiva: \"Ele prometeu voltar. Voltou. Mas não era mais ele quem usava o rosto.\"",
	"Bilhete do coveiro: \"Cavei doze covas para doze mortos. De manhã havia treze.\"",
	"Relatório Eclipse: \"O Soul Core funciona. O hospedeiro relata fome. A fome não é dele.\"",
	"Parede, escrito com a unha: \"O VAZIO NÃO ABRE PORTAS. ELE É A PORTA.\"",
]
const MODS := {
	hunger = ["FOME", "Seu dano sobe 40%, mas a corrupção cresce sozinha."],
	shatter = ["TEMPO PARTIDO", "Entidades mais lentas. Seus poderes voltam mais rápido."],
	echo = ["ECO", "Entidades mais rápidas. Você esquiva mais longe e ganha mais."],
}
var player: Player
var hud: Hud
var mansion: Mansion
var we: WorldEnvironment
var envs := {}
var stage := "mansion"
var rift_root: Node3D
var grave_root: Graveyard
var floaters := []
var loot := { credits = 0, essence = 0 }
var caps := {}
var roster: Array = []     # quem assombra esta mansão
var unlocked: Array = []
var new_souls: Array = []  # espécies capturadas pela primeira vez nesta missão
var broken := 0
var objective := ""
var inter: Array = []      # { pos, r, text, cb, hold, node }
var cur: Dictionary = {}
var hold := 0.0
var room := Vector2i(1, 2)
var explored := {}
var wave: Array = []       # grupos ainda por vir
var wave_alive := 0
var wave_done := Callable()
var wave_t := 0.0
var fighting := false
var boss: Foe
var beaten: Array = []     # chefes vencidos nesta missão
var crypt_root: Catacomb
var church_root: Church
var arena_at := GRAVE_AT
var arena_r := 16.0
var grave_won := false
var orbs: Array = []
var pickups: Array = []
var shocks: Array = []
var erupts: Array = []
var mod := ""
var over := false
var beacon_on := false
var portal_cell := Vector2i(-1, -1)
var dodge_msg := 0.0
var ambush := Vector2i(-1, -1)
var tips := {}
var time := 0.0
var switching := false
var scares: Scares
var first_run := false
var fixed_seed := 0
var haunt_t := 14.0       # até a próxima assombração livre
var haunts := 0
var ghost: Foe            # quem está assombrando agora
const RIFT_AT := Vector3(0, 0, 400)
const GRAVE_AT := Vector3(400, 0, 0)
const CRYPT_AT := Vector3(800, 0, 0)
const CHURCH_AT := Vector3(1200, 0, 0)
## Chefes que não morrem com tiro: falas, título e o que fazer no fim.
const CHIEFS := {
	mae = { t = ["A MÃE DA CRIPTA", "Todos os mortos desta casa são filhos dela"], say = ["", "", "\"Fiquem quietos. A mãe está aqui.\"", "\"NINGUÉM SAI DO MEU COLO!\""], goal = "Leve a alma da Mãe", fall = "Ela não morre com bala. Chegue perto e segure CAPTURAR.", mus = "loop_rift" },
	sineiro = { t = ["O SINEIRO", "Preso à própria corda. O sino nunca parou."], say = ["", "", "\"Ajoelhe-se. A missa começou.\"", "\"A ÚLTIMA BADALADA É SUA!\""], goal = "Leve a alma do Sineiro", fall = "A corda não o deixa morrer. Chegue perto e segure CAPTURAR.", mus = "loop_church" },
}

func _ready() -> void:
	first_run = Game.runs == 0
	we = WorldEnvironment.new(); add_child(we); for k in ["mansion", "rift", "grave", "crypt", "church"]: envs[k] = Mats.environment(k)
	we.environment = envs.mansion; Fx.attach(self)
	for k in Game.captured: caps[k] = 0
	var rng := RandomNumberGenerator.new(); rng.seed = fixed_seed if fixed_seed else randi(); _cast_roster(rng)
	mansion = Mansion.new(); add_child(mansion); if Game.phase == 0: mansion.generate(fixed_seed if fixed_seed else randi())
	player = Player.new(); player.mission = self; add_child(player); player.snap(mansion.center(mansion.start) + Vector3(0, 0, 3.6), 0); player.died.connect(_on_dead); player.event.connect(_on_event)
	hud = Hud.new(); hud.player = player; hud.mission = self; var cl := CanvasLayer.new(); add_child(cl); cl.add_child(hud)
	scares = Scares.new(); scares.m = self; add_child(scares); haunt_t = 20.0 if first_run else randf_range(9, 15); Soulfx.warm(player.cam); Game.runs += 1
	if Game.phase > 0: _resume(); return
	_populate(); scares.make_mirror(mansion.extras.pick_random()); mansion.cull(room); explored[room] = true; _goal(); Sfx.music("loop_mansion")
	hud.title("MANSÃO VESPER", "Ameaça %d" % Game.threat)
	if first_run: later(3.5, func(): hud.toast("Esquerda: andar. Botão de tiro: segure e arraste para mirar atirando." if hud.touch else "WASD anda, mouse olha, clique atira."))

## Começa direto na última fase alcançada.
func _resume() -> void:
	broken = 3
	if Game.phase == 1: grave_root = Graveyard.build(self, GRAVE_AT); _land("grave", GRAVE_AT + Graveyard.START, 0); _grave_in()
	elif Game.phase == 3: church_root = Church.build(self, CHURCH_AT); _land("church", CHURCH_AT + Church.START, 0); _church_in()
	else: crypt_root = Catacomb.build(self, CRYPT_AT); _land("crypt", CRYPT_AT + Catacomb.START, 0); _crypt_in()
	_goal()

func later(t: float, f: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(func(): if is_instance_valid(self) and not over: f.call())

func add_inter(pos: Vector3, r: float, text: String, cb: Callable, hold_t := 0.0, node: Node3D = null) -> Dictionary:
	var d := { pos = pos, r = r, text = text, cb = cb, hold = hold_t, node = node }; inter.append(d); return d

func _populate() -> void:
	for k in mansion.seals: _make_seal(k)
	var ex := mansion.extras.duplicate(); ex.shuffle(); var c := Mansion.S
	for i in ex.size():
		var k: Vector2i = ex[i]; var n: Node3D = mansion.rooms[k].node
		if i == 0 or i == 2: # baú
			var ch := Mats.prop("chest_gold", n, Vector3(0, 0, -1), 0, .9, true, Color(.9, .85, .8)); Mats.omni(Game.COL.gold, .9, 3.5, Vector3(0, 1.1, -.4), n); var d := {}
			d.merge(add_inter(n.position + Vector3(0, 0, -1), 2.4, "ABRIR BAÚ", _open_chest.bind(ch), .7, ch))
		if i == 1 or i == 3: # santuário
			var sh := Mats.prop("shrine_candles", n, Vector3(0, 0, -1), 0, 1.2, true); var l := Mats.omni(Game.COL.soul, 1.6, 5, Vector3(0, 1.8, 0), n); add_inter(n.position + Vector3(0, 0, -1), 2.5, "PURIFICAR", _purify.bind(l), 1.2, sh)
	if ex.size() > 1: ambush = ex[1]
	var spots := mansion.rooms.keys(); spots.erase(mansion.start); spots.shuffle(); var have := []
	for i in LORE.size(): if not i in Game.notes: have.append(i)
	have.shuffle()
	for i in mini(2, have.size()):
		var n: Node3D = mansion.rooms[spots[i]].node; var p := Vector3(2.4, 0, 2.6); var h := Node3D.new(); h.position = p; n.add_child(h); Mats.box(Vector3(.34, .02, .46), Mats.glow(Color(.85, .8, .62), 1), Vector3(0, 1.1, 0), h).rotation = Vector3(.9, .3, 0); Mats.cyl(.03, .12, 1, Mats.solid(Color(.1, .07, .05)), Vector3(0, .5, 0), h); Mats.omni(Color(1, .85, .5), .6, 2.4, Vector3(0, 1.5, .3), h)
		add_inter(n.position + p, 2.0, "LER", _read.bind(have[i], h), 0, h)
	var s: Node3D = mansion.rooms[mansion.start].node; var b := Node3D.new(); b.position = Vector3(0, 0, 4.9); s.add_child(b) # farol de extração
	Mats.cyl(.5, .6, .18, Mats.solid(Color(.12, .13, .17), .3, .7), Vector3(0, .09, 0), b); Mats.cyl(.36, .36, .05, Mats.glow(Game.COL.tech, 1.6), Vector3(0, .2, 0), b)
	add_inter(s.position + b.position, 2.2, "EXTRAIR", _leave, 2.0, b)

func _make_seal(k: Vector2i) -> void:
	var n: Node3D = mansion.rooms[k].node; var s := Node3D.new(); n.add_child(s); var stone := Mats.room(3, Color(.13, .11, .17), Color(.2, .17, .26)); Mats.cyl(.95, .7, .35, stone, Vector3(0, .17, 0), s); Mats.collider(Vector3(1.3, .9, 1.3), Vector3(0, .45, 0), s)
	var cr := Node3D.new(); cr.position.y = 1.35; s.add_child(cr); var m := Mats.shader("crystal")
	for q in [[Vector3.ZERO, .30, 1.0, Vector3.ZERO], [Vector3(.36, -.25, .1), .11, .42, Vector3(0, 0, -.35)], [Vector3(-.30, -.1, .2), .09, .36, Vector3(.3, 0, .3)], [Vector3(.05, .2, -.36), .10, .38, Vector3(-.35, 0, 0)]]: # um grande e lascas em volta
		var sh := Node3D.new(); sh.position = q[0]; sh.rotation = q[3]; cr.add_child(sh)
		for up in [1, -1]: var c := CylinderMesh.new(); c.top_radius = 0; c.bottom_radius = q[1]; c.height = q[2] * (.8 if up > 0 else 1.0); c.radial_segments = 6; c.rings = 1; Mats.mesh(c, m, Vector3(0, up * c.height / 2, 0), sh).rotation.x = 0.0 if up > 0 else PI
	var l := Mats.omni(Game.COL.evil, 2.2, 6.5, Vector3(0, 1.8, 0), s); var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 1, color = Game.COL.evil, prog = .0, power = .5 }), Vector3(0, .07, 0), s); g.scale = Vector3(2.2, 1, 2.2); s.set_meta("crystal", cr); mansion.rooms[k].role = "seal"; mansion.rooms[k].seal = s
	add_inter(n.position, 2.6, "QUEBRAR SELO", _break_seal.bind(k, s, l), .9, s)

func _goal() -> void:
	if stage == "mansion": objective = "Quebre os selos  %d/3" % broken if broken < 3 else "Atravesse um portal: não há volta"
	elif stage == "rift": objective = "Sobreviva à fenda" if fighting else "Pegue o Coração da Fenda"
	elif boss: objective = CHIEFS[boss.id].goal if boss.weak else "Derrote " + Game.ENTITIES[boss.id].name
	elif stage == "crypt": objective = "Suba à igreja ou saia pelo portal azul" if "mae" in beaten else "Silencie os mortos" if fighting else "Acenda os altares  %d/3" % crypt_root.lit if crypt_root.lit < 3 else "Entre na câmara ao norte"
	elif stage == "church": objective = "Entre no portal de extração" if "sineiro" in beaten else "Silencie os mortos" if fighting else "Toque os sinos  %d/3" % church_root.lit if church_root.lit < 3 else "Vá até o altar"
	elif grave_won: objective = "Desça à cripta ou saia pelo portal azul"
	else: objective = "Silencie os mortos" if fighting else "Siga pelos corredores  %d/%d" % [grave_root.next, Graveyard.ZONES.size()] if grave_root.next < Graveyard.ZONES.size() else "Vá até a praça da cripta"

# ---- selos e combate
func _break_seal(k: Vector2i, s: Node3D, l: OmniLight3D) -> void:
	s.remove_meta("crystal"); mansion.lock(k, true); Sfx.play("lock"); Sfx.play("door_slam", .9); Fx.kick(.4); hud.toast("As portas se fecharam.", Game.COL.rift); var c := mansion.center(k); var gs := [[roster[0]], [roster[1], roster[2]], [roster[0], roster[2], roster[3]]] # por ordem de selo
	var g: Array = gs[broken].duplicate()
	if broken == 0 and not first_run: g.append(roster[1])
	if Game.threat >= 3: g.append(roster[3])
	for r in mansion.rooms[k].lights: r.light_color = Game.COL.evil
	start_wave(g, c, 5.0, func():
		broken += 1; mansion.lock(k, false); mansion.rooms[k].role = "done"; l.light_color = Game.COL.tech; Sfx.play("burst", .8); Sfx.play("reward", .7); Fx.ring(c, Game.COL.tech, 6, .8, 1.6); Fx.spark(c + Vector3.UP * 1.4, Game.COL.evil, 1.8); s.get_child(2).queue_free()
		for r in mansion.rooms[k].lights: r.light_color = Game.COL.tech
		gain(int(35 * Game.threat_loot()), 0, c + Vector3.UP * 2); beacon_on = true
		if broken == 1: later(1.5, func(): hud.toast("Você já pode voltar ao Saguão e extrair... ou arriscar mais."))
		if broken == 3: _open_portal(k); _open_grave()
		_goal())

func start_wave(types: Array, c: Vector3, r: float, done: Callable) -> void:
	fighting = true; wave = types.duplicate(); wave_done = done; wave_alive = 0; wave_t = .6; set_meta("wc", c); set_meta("wr", r); Sfx.music("loop_mansion" if stage == "mansion" else "loop_rift", .85); _goal()

func spawn(type: String, pos: Vector3, home: Vector3, r: float) -> Foe:
	var f := Foe.create(type); add_child(f); f.setup(self, player, pos); f.home = home; f.bounds = r; f.speed_k = (.68 if mod == "shatter" else 1.2 if mod == "echo" else 1.0) * (1.0 + .05 * (Game.threat - 1)); f.gone.connect(_foe_gone); Fx.ring(pos, f.tint, 2.2, .7); Sfx.at("portal", pos, .5, 1.6)
	if not tips.has(type): tips[type] = true; hud.toast("%s. %s" % [Game.ENTITIES[type].name, Game.ENTITIES[type].hint], f.tint, 5.0)
	return f

func _foe_gone(f: Foe, cap: bool) -> void:
	if f.has_meta("wave"): wave_alive -= 1
	if not f.real: return
	var k := Game.threat_loot() * (1.3 if stage == "rift" else 1.0)
	if cap:
		player.stats.caps += 1; caps[f.id] += 1; gain(int(8 * k), int(6 * k), f.center()); player.energy = player.energy_max; player.add_corruption(-8)
		_absorb(f)
	elif f.photo: player.stats.caps += 1; caps[f.id] += 1; _absorb(f); player.heal(14); gain(int(12 * k), int(5 * k), f.center()); Fx.number(f.center() + Vector3.UP * .8, "PRESA NA FOTO" if f.id in ["bride", "crianca", "bruxa"] else "PRESO NA FOTO", Color(.86, .93, 1), 1.2)
	elif f.pure: player.stats.kills += 1; player.heal(14); player.add_corruption(-12); gain(int(10 * k), int(4 * k), f.center()); Fx.number(f.center() + Vector3.UP * .8, "PURIFICADO", Rites.GOLD, 1.2)
	elif f.id != "gravedigger":
		player.stats.kills += 1; for i in (1 if f.id == "minion" else 3): drop(f.center(), "hp" if i == 0 else "cr", 9 if i == 0 else int(8 * k))

## Espécie nova: a alma já vale nesta missão. As duas primeiras ainda fortalecem o salto e o grito.
func _absorb(f: Foe) -> void:
	if caps[f.id] != 1 or Game.captured[f.id] > 0: return
	Game.captured[f.id] = maxi(1, Game.captured[f.id]); new_souls.append(f.id); player.cds[f.id] = 0.0; var on := Game.equip_soul(f.id, false); hud.unlock(f.id); hud.toast("%s agora é seu: use o botão novo." % Game.SOULS[f.id].name if on else "%s foi guardada. Equipe no bunker, em PODERES." % Game.SOULS[f.id].name, f.tint.lightened(.3), 5)
	var n := 0; for k in caps: if not k in Game.BOSSES and Game.captured[k] > 0: n += 1
	for q in [["blink", 1], ["burst", 2]]:
		if n == q[1] and Game.power_lv[q[0]] < Game.MAX_LV: Game.power_lv[q[0]] += 1; unlocked.append(q[0]); player.cds[q[0]] = 0; return

func on_seize(_f: Foe, k: String) -> void:
	hud.warn_from(_f)
	if not tips.has("tk"): tips.tk = true; hud.toast("Telecinese! Esquive na hora certa ou acerte-o com força para cortar o fio.", Game.COL.evil, 5)
	elif k == "choke" and not tips.has("choke"): tips.choke = true; hud.toast("Preso no ar? Toque rápido para se soltar, ou use a purificação.", Rites.GOLD, 5)
func on_weak(_f: Foe) -> void:
	if not tips.has("weak"): tips.weak = true; hud.toast("Enfraquecido! Segure CAPTURAR para absorver, ou use PURIFICAR para libertar a alma.", Game.COL.soul, 5)
func gain(c: int, e: int, pos: Vector3) -> void:
	loot.credits += c; loot.essence += e
	if c: Fx.number(pos, "+%d cr" % c, Game.COL.gold, .9)
	if e: Fx.number(pos + Vector3.UP * .4, "+%d essência" % e, Game.COL.soul, 1)
func power_used(_n: String) -> void: pass
func perfect_dodge() -> void:
	if dodge_msg > 0: return
	dodge_msg = .5; Fx.number(player.global_position + Vector3.UP * 2, "ESQUIVA PERFEITA", Game.COL.tech, .9); player.energy = minf(player.energy_max, player.energy + 15); Fx.stop(.09)
func threat_behind(f: Foe) -> void: hud.warn_from(f)
func hud_glitch(t: float) -> void: hud.glitch = t
func spawn_minion(p: Vector3) -> void:
	if get_tree().get_nodes_in_group("foes").size() > 7: return
	var m := Minion.new(); add_child(m); m.setup(self, player, _in_arena(p)); m.home = arena_at; m.bounds = arena_r + 1; m.gone.connect(_foe_gone); Fx.ring(m.position, Game.COL.soul, 1.6, .8)
## Morto erguido pelo Necromante, preso à mesma sala.
func raise_dead(p: Vector3, home: Vector3, r: float) -> Foe:
	if get_tree().get_nodes_in_group("foes").size() > 6: return null
	var m := Minion.new(); add_child(m); var o := p - home; o.y = 0; m.setup(self, player, home + (o.limit_length(r - .5) if r > 0 else o)); m.home = home; m.bounds = r; m.gone.connect(_foe_gone); Fx.ring(m.position, Game.COL.soul, 1.6, .8); return m
## Quatro entidades por missão, começando pelas que o jogador ainda não viu. Uma resiste à luz, no máximo duas.
func _cast_roster(rng: RandomNumberGenerator) -> void:
	var all: Array = Game.met.keys(); var w := {}; for k in all: w[k] = Game.met[k] + rng.randf() * .9 + (.5 if k in ["observer", "bride"] else 0.0)
	all.sort_custom(func(a, b): return w[a] < w[b]); var hard := 0
	for k in all:
		if roster.size() == 4: break
		if Rites.RESIST.has(k):
			if hard == 2: continue
			hard += 1
		roster.append(k)
	roster.sort_custom(func(a, b): return Game.ENTITIES[a].hp < Game.ENTITIES[b].hp); SpectreModel.keep(roster + Game.souls)
	for k in Game.souls:
		if k == "bride": Bride.model().free()
		elif Wraith.T.has(k) and not k in roster: Wraith.model(k).free()
	for k in roster: Game.met[k] += 1; if Wraith.T.has(k): Wraith.model(k).free() # carrega agora, atrás do escurecimento
func _in_arena(p: Vector3) -> Vector3: var o := p - arena_at; o.y = 0; return arena_at + o.limit_length(arena_r)

# ---- objetos da missão
func _open_chest(ch: Node3D) -> void:
	var lid := ch.find_child("*lid*", true, false); if lid: create_tween().tween_property(lid, "rotation:x", -1.7, .5).set_trans(Tween.TRANS_BACK)
	Sfx.play("creak", .5); Sfx.play("reward", .8); gain(int(randi_range(40, 65) * Game.threat_loot()), 2, ch.global_position + Vector3.UP * 1.5); Fx.spark(ch.global_position + Vector3.UP, Game.COL.gold, 1.5, .8)
func _purify(l: OmniLight3D) -> void: l.visible = false; player.heal(45); player.add_corruption(-40); Sfx.play("reward", .7, .7); Fx.ring(player.global_position, Game.COL.soul, 3, .8, 1.3); Fx.number(player.global_position + Vector3.UP * 2, "PURIFICADO", Game.COL.soul)
func _read(i: int, h: Node3D) -> void: Game.notes.append(i); Sfx.play("whisper", 1); hud.toast(LORE[i], Color(.95, .88, .7), 8); h.queue_free(); gain(0, 3, h.global_position + Vector3.UP * 1.6)

func _open_portal(k: Vector2i) -> void:
	portal_cell = k; var c := mansion.center(k); var at := gate_spot(k)
	Sfx.play("portal", 1); var p := Arenas.portal(self, at, Game.COL.rift, 1.5, atan2(c.x - at.x, c.z - at.z)); var ids := []; mod = MODS.keys().pick_random(); hud.toast("Uma fenda roxa se abriu: %s. %s Ela e o portal verde só levam adiante." % MODS[mod], Game.COL.rift, 6.5); var m := mod; mod = ""
	ids.append(add_gate(at, "ENTRAR NA FENDA", Callable()))
	var q := c + Vector3(3, 0, 3); var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 1, color = Game.COL.tech, prog = .5, power = .8 }), q + Vector3.UP * .07, self); g.scale = Vector3(1.3, 1, 1.3)
	ids.append(add_inter(q, 1.6, "FECHAR A FENDA", func(): inter.erase(ids[0]); g.queue_free(); p.queue_free(); gain(20, 6, q + Vector3.UP * 2); player.add_corruption(-25); Sfx.play("lock"); hud.toast("Fenda fechada. A casa suspira."), 2.5))
	ids[0].cb = func(): inter.erase(ids[1]); g.queue_free(); _enter_rift(m, at, p)

## Lugar da passagem: fora do caminho das portas, sem móveis em cima nem entre ela e o centro da sala.
func gate_spot(k: Vector2i) -> Vector3:
	var c := mansion.center(k); var sp := get_world_3d().direct_space_state; var sh := CapsuleShape3D.new(); sh.radius = .6; sh.height = 1.7; var o: Array[Vector3] = []
	for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]: if not mansion.rooms[k].doors.has(d): o.append(Vector3(d.x, 0, d.y) * 3.3); o.append(Vector3(d.x, 0, d.y) * 2.4)
	for d in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]: o.append(d * 2.7); o.append(d * 2.2)
	for v in o:
		var free := true; for f in [.5, .75, 1.0]: var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1; q.exclude = [player.get_rid()]; q.transform.origin = c + v * f + Vector3.UP * .95; free = free and sp.intersect_shape(q, 1).is_empty()
		if free: return c + v
	return c + o[-1]

## Passagem que se atravessa andando: sem botão.
func add_gate(at: Vector3, text: String, cb: Callable) -> Dictionary:
	var d := add_inter(at, 1.25, text, cb); d.gate = true; d.born = time; d.out = false; return d

## Travessia: a fenda suga o caçador, a tela vira um túnel e ele cai do outro lado.
func _switch(to: String, pos: Vector3, yaw: float, after: Callable, gate := Vector3.INF, col := Game.COL.rift, portal: Node3D = null) -> void:
	switching = true; player.release(); player.souls.clear(); player.locked = true; player.iframe = 4.5; Sfx.play("warp", 1, 1, 0); Sfx.duck(2.4); hud.warp_color(col); if is_instance_valid(ghost) and ghost.alive: ghost.leave()
	if gate != Vector3.INF: # puxado para dentro
		var a := player.global_position; var q := gate + Vector3(0, 0, 0); q.y = a.y; var dir := q - a; if dir.length() > .3: player.yaw = player.yaw + angle_difference(player.yaw, atan2(-dir.x, -dir.z)) * .8
		Fx.ring(gate, col, 4, .7, 1.8); Fx.flash(gate + Vector3.UP * 1.5, col, 12, 12, .9); player.model.shot("thrown", .8)
		for i in 4: later(.15 * i, func(): Fx.spark(a.lerp(q, .2 * i) + Vector3.UP * 1.2, col, 1.2, .5))
		var t := create_tween().set_parallel(); t.tween_property(player, "global_position", q, .75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC); t.tween_property(player, "portal_k", 1.0, .85).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var w := create_tween(); w.tween_property(hud, "warp", 1.0, .8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); w.parallel().tween_property(hud, "tunnel", 1.0, .35).set_delay(.55)
	await get_tree().create_timer(1.1, false).timeout
	if over: return
	if is_instance_valid(portal): portal.queue_free()
	_land(to, pos, yaw); after.call(); await get_tree().create_timer(.95, false).timeout
	# cai do outro lado
	player.portal_k = 0; player.air = 2.2; player.fov_k = 2.4; var o := create_tween(); o.tween_property(hud, "tunnel", 0.0, .3); o.parallel().tween_property(hud, "warp", 0.0, .6).set_ease(Tween.EASE_OUT)
	Fx.flash(pos + Vector3.UP, col, 14, 14, .7); await get_tree().create_timer(.26, false).timeout
	if over: return
	Fx.ring(pos, col, 6, .6, 1.8); Fx.spark(pos + Vector3.UP * .2, col, 1.6, .4); Fx.kick(.7); Sfx.play("slam", .7, 1.2); player.locked = false; player.iframe = 1.2; switching = false; _goal()

func _land(to: String, pos: Vector3, yaw: float) -> void:
	stage = to; mansion.visible = to == "mansion"; if rift_root: rift_root.visible = to == "rift"
	if is_instance_valid(grave_root): grave_root.visible = to == "grave"
	we.environment = envs[to]; for o in orbs: o.node.queue_free()
	orbs.clear(); player.snap(pos, yaw); player.bound = { mansion = 0.0, rift = 12.6, grave = 0.0, crypt = 0.0, church = 0.0 }[to]; player.bound_c = { mansion = Vector3.ZERO, rift = RIFT_AT, grave = GRAVE_AT, crypt = CRYPT_AT, church = CHURCH_AT }[to]; player.lamp.light_energy = { mansion = 5.5, rift = 2.5, grave = 4.0, crypt = 5.0, church = 4.5 }[to]; player.area = Graveyard.AREA if to == "grave" else Rect2()

func _enter_rift(m: String, at := Vector3.INF, p: Node3D = null) -> void:
	rift_root = Node3D.new(); rift_root.position = RIFT_AT; add_child(rift_root); floaters = Arenas.rift(rift_root).floaters
	_switch("rift", RIFT_AT + Vector3(0, 0, 8), 0, func():
		mod = m; player.dmg_k = 1.4 if m == "hunger" else 1.0; player.cd_k = 2.0 if m == "shatter" else 1.0; player.dodge_k = 1.45 if m == "echo" else 1.0; hud.title("DIMENSÃO DO CAOS", MODS[m][0]); Sfx.music("loop_rift")
		start_wave([roster[1], roster[0], roster[2]], RIFT_AT, 12, func(): start_wave([roster[3], roster[0], roster[2], roster[1]], RIFT_AT, 12, _rift_heart)), at, Game.COL.rift, p)

func _rift_heart() -> void:
	Sfx.music("loop_rift"); var n := Node3D.new(); n.position = RIFT_AT + Vector3(0, 1.3, 0); add_child(n); Mats.sphere(.35, Mats.glow(Game.COL.rift, 3), Vector3.ZERO, n); Mats.omni(Game.COL.rift, 4, 9, Vector3.ZERO, n); Fx.ring(RIFT_AT, Game.COL.rift, 9, 1, 2); Sfx.play("reward"); _goal()
	add_inter(RIFT_AT, 2.4, "ABSORVER CORAÇÃO", func():
		n.queue_free(); var k := Game.threat_loot() * (1.5 if mod == "echo" else 1.0); gain(int(130 * k), int(22 * k), RIFT_AT + Vector3.UP * 2.4); player.heal(40); Fx.kick(.7); mod = ""; player.dmg_k = 1; player.cd_k = 1; player.dodge_k = 1
		# não há volta: da fenda se segue direto para o cemitério
		var bk := RIFT_AT + Vector3(0, 0, -6); var bp := Arenas.portal(self, bk, Game.COL.soul, 1.7); Sfx.play("portal"); hud.toast("O coração pulsa no seu braço. A passagem leva ao cemitério.", Game.COL.soul, 5); add_gate(bk, "SEGUIR PARA O CEMITÉRIO", func(): _enter_grave(bk, bp)), 1.0)

func _open_grave() -> void:
	var c := mansion.center(mansion.boss); var at := gate_spot(mansion.boss); var p := Arenas.portal(self, at, Game.COL.soul, 1.7, atan2(c.x - at.x, c.z - at.z)); add_gate(at, "ABRIR O CEMITÉRIO", func(): _enter_grave(at, p))
func _enter_grave(at := Vector3.INF, p: Node3D = null) -> void:
	grave_root = Graveyard.build(self, GRAVE_AT)
	_switch("grave", GRAVE_AT + Graveyard.START, 0, func():
		if rift_root: rift_root.queue_free(); rift_root = null; floaters = []
		_grave_in()
		, at, Game.COL.soul, p)
func _plain() -> void: player.dmg_k = 1; player.cd_k = 1; player.dodge_k = 1; mod = ""; Sfx.music("loop_rift", .0)
func _grave_in() -> void: _plain(); arena_at = GRAVE_AT; arena_r = 16.0; Game.reach(1); hud.title("CEMITÉRIO VESPER", "Atravesse os corredores até a cripta")
func _enter_crypt(at := Vector3.INF, p: Node3D = null) -> void:
	crypt_root = Catacomb.build(self, CRYPT_AT); _switch("crypt", CRYPT_AT + Catacomb.START, 0, func():
		if is_instance_valid(grave_root): grave_root.queue_free(); grave_root = null
		_crypt_in()
		, at, Color(1, .55, .2), p)
func _crypt_in() -> void: _plain(); arena_at = CRYPT_AT; arena_r = 8.8; Game.reach(2); inter = inter.filter(func(i): return i.text == "ACENDER ALTAR"); hud.title("CRIPTA VESPER", "Acenda os três altares")
func _enter_church(at := Vector3.INF, p: Node3D = null) -> void:
	church_root = Church.build(self, CHURCH_AT); _switch("church", CHURCH_AT + Church.START, 0, func():
		if is_instance_valid(crypt_root): crypt_root.queue_free(); crypt_root = null
		_church_in()
		, at, Church.PALE, p)
func _church_in() -> void: _plain(); Sfx.music("loop_church", .0); arena_at = CHURCH_AT; arena_r = 9.4; Game.reach(3); inter = inter.filter(func(i): return i.text == "TOCAR SINO"); hud.title("IGREJA VESPER", "Toque os três sinos")
func boss_falls() -> void:
	_goal(); hud.toast(CHIEFS[boss.id].fall, boss.tint, 8); for m in get_tree().get_nodes_in_group("foes"): if m is Minion: m.die(false)
## O Coveiro levanta quando o caçador chega à praça.
func wake_boss(at: Vector3, b: Foe = null) -> void:
	boss = b if b else Gravedigger.new(); add_child(boss); boss.setup(self, player, at); boss.spawn_t = 3.0; boss.home = arena_at; boss.bounds = arena_r - .5; boss.gone.connect(_boss_dead); _goal()
	if boss is Chief:
		var k: Dictionary = CHIEFS[boss.id]; boss.phase_changed.connect(func(p): hud.toast(k.say[p], boss.tint)); if boss is Mother: boss.rise = 1.4
		else: boss.spawn_t = 1.2
		later(.7, func(): Sfx.play("scream", 1, .6); Fx.kick(.8); hud.title(k.t[0], k.t[1]); Sfx.music(k.mus, 1.0)); return
	boss.phase_changed.connect(func(p): hud.toast(["", "", "\"Ainda há terra para você.\"", "\"TREZE COVAS! TREZE!\""][p], Game.COL.soul))
	later(.7, func(): Sfx.play("roar"); Fx.kick(.8); hud.title("O COVEIRO", "Guardião da décima terceira cova"); Sfx.music("loop_mansion", 1.0))

func _boss_dead(f: Foe, _c: bool) -> void:
	boss = null; beaten.append(f.id); caps[f.id] += 1; Sfx.music("loop_bunker"); for m in get_tree().get_nodes_in_group("foes"): if m is Minion: m.die(false)
	var k := Game.threat_loot(); gain(int(240 * k), int(25 * k), f.center()); Fx.stop(.25); _goal()
	if CHIEFS.has(f.id): _absorb(f)
	if f.id == "mae":
		Game.reach(3); _goal(); later(2.0, func(): var q := CRYPT_AT + Vector3(-3.4, 0, -3); var g := Arenas.portal(self, q, Church.PALE, 1.9); Sfx.play("bell", .8, .7, 0); hud.toast("Um sino toca lá em cima. Suba à igreja, ou saia pelo portal azul com o que já ganhou.", Church.PALE, 7); add_gate(q, "SUBIR À IGREJA", func(): _enter_church(q, g)))
	if f.id == "gravedigger":
		Game.reach(2); grave_won = true; grave_root.open_back(); _goal(); later(1.6, func():
			grave_root.open_crypt(); var q := GRAVE_AT + Graveyard.DOOR; var g := Arenas.portal(self, q + Vector3.UP * .55, Color(1, .55, .2), 1.9); hud.toast("A porta da cripta se abriu. Desça, ou saia pelo portal azul com o que já ganhou.", Color(1, .7, .4), 7); add_gate(q, "DESCER À CRIPTA", func(): _enter_crypt(q, g)))
	var fid := f.id; later(3, func(): var p: Vector3 = arena_at + { gravedigger = Vector3(8, 0, 3), mae = Vector3(3.4, 0, -3) }.get(fid, Vector3(0, 0, -3)); Arenas.portal(self, p, Game.COL.tech, 1.8); Sfx.play("portal"); add_gate(p, "EXTRAIR", _ascend.bind(p)); if fid == "sineiro": hud.toast("Os sinos se calaram. Extraia-se."))

func _ascend(at: Vector3) -> void:
	switching = true; player.locked = true; player.iframe = 9; Sfx.play("warp", 1, 1, 0); hud.warp_color(Game.COL.tech); var t := create_tween().set_parallel(); t.tween_property(player, "global_position", Vector3(at.x, player.global_position.y, at.z), .8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC); t.tween_property(player, "portal_k", 1.0, .9); t.tween_property(hud, "warp", 1.0, .9); t.tween_property(hud, "tunnel", 1.0, .5).set_delay(.6)
	await get_tree().create_timer(1.5, false).timeout; finish("win")
func _leave() -> void: finish("extract")
func _on_dead() -> void: Sfx.music(""); later(2.2, func(): finish("dead"))

func finish(how: String) -> void:
	if over: return
	over = true; player.locked = true; Engine.time_scale = 1; var k := .35 if how == "dead" else 1.0; var r := { how = how, credits = int(loot.credits * k), essence = int(loot.essence * k), lost = int(loot.credits * (1 - k)), boss = beaten[-1] if beaten else "", phase = Game.phase, caps = caps, souls = new_souls, unlocked = unlocked, seals = broken, time = time, stats = player.stats, next = false }
	Game.credits += r.credits; Game.essence += r.essence
	for c in caps: Game.captured[c] += caps[c] - (1 if c in new_souls else 0) # a primeira já foi contada na hora
	if beaten: Game.wins += 1; if Game.threat == Game.threat_max and Game.threat_max < 10: Game.threat_max += 1; r.next = true
	Game.save_game(); hud.fade(1, .6); await get_tree().create_timer(.7).timeout; finished.emit(r)

func _on_event(e: String) -> void:
	match e:
		"tier2": hud.toast("Vozes: \"abra a porta... abra...\"", Game.COL.rift); Sfx.play("whisper", 1.2)
		"tier3": hud.toast("Corrupção crítica: toque na caveira para se transformar.", Game.COL.evil, 4)
		"demon": hud.toast("A entidade assume o controle.", Game.COL.evil)
		"crash": hud.toast("Seu corpo cede. Fique longe até se recuperar.", Color(.7, .7, .8))

# ---- projéteis, ondas e itens
func orb(pos: Vector3, dir: Vector3, d: float, c: Color, sp := 6.0, homing := true) -> void:
	if orbs.size() > 28: return
	var n := Mats.sphere(.095, Mats.glow(c, 1.7), pos, self); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; orbs.append({ node = n, v = dir.normalized() * sp, d = d, t = 4.0, h = homing, c = c })
func cut_orbs(c: Vector3, r: float) -> void:
	for o in orbs: if o.node.global_position.distance_to(c) < r: o.t = 0; player.energy = minf(player.energy_max, player.energy + 4)
func shockwave(c: Vector3, r: float, d: float, sp: float) -> void:
	shocks.append({ c = c, r = .5, max = r, d = d, sp = sp, hit = false }); Fx.ring(c, Game.COL.evil, r, r / sp * 1.25, 1.6)
func eruption(p: Vector3, r: float, t: float, d: float) -> void: p = _in_arena(p); Fx.warn(p, r, t, Game.COL.soul); erupts.append({ p = p, r = r, t = t, d = d })
func drop(p: Vector3, kind: String, v: int) -> void:
	var n := Mats.sphere(.1, Mats.glow(Game.COL.soul if kind == "hp" else Game.COL.gold, 2.4), p, self); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pickups.append({ node = n, v = Vector3(randf_range(-2, 2), 3, randf_range(-2, 2)), kind = kind, val = v, t = 0.0 })

func _physics_process(dt: float) -> void:
	if over: return
	time += dt; dodge_msg -= dt; var pp := player.global_position; var pc := pp + Vector3.UP
	for o in orbs.duplicate():
		var n: Node3D = o.node; o.t -= dt
		if o.h and o.t > 2.2: o.v = o.v.lerp((pc - n.global_position).normalized() * o.v.length(), dt * 1.6)
		var nx: Vector3 = n.global_position + o.v * dt; if stage in ["mansion", "crypt", "church"] and not player.clear_line(n.global_position, nx): o.t = 0
		n.global_position = nx
		if n.global_position.distance_to(pc) < .68 and player.hurt(o.d, o.v.normalized()): o.t = 0
		if o.t <= 0: Fx.spark(n.global_position, o.c, .5); n.queue_free(); orbs.erase(o)
	for s in shocks.duplicate():
		s.r += s.sp * dt; var d := Vector2(pp.x - s.c.x, pp.z - s.c.z).length()
		if not s.hit and absf(d - s.r) < .55: if player.hurt(s.d, (pp - s.c).normalized()) or player.dodge_t > 0: s.hit = true
		if s.r > s.max: shocks.erase(s)
	for e in erupts.duplicate():
		e.t -= dt
		if e.t <= 0: erupts.erase(e); Fx.spark(e.p + Vector3.UP * .4, Game.COL.soul, 1.6, 1.4); Fx.flash(e.p + Vector3.UP, Game.COL.soul, 5, 6, .25); Sfx.at("slam", e.p, .6, 1.4); Fx.beam(e.p, e.p + Vector3.UP * 3.5, Game.COL.soul, 1.1, .25); if pp.distance_to(e.p) < e.r: player.hurt(e.d, (pp - e.p).normalized())
	for i in pickups.duplicate():
		var n: Node3D = i.node; i.t += dt
		if i.t > .5: i.v = (pc - n.global_position).normalized() * minf(16, 3 + i.t * 9)
		else: i.v.y -= 9 * dt
		n.global_position += i.v * dt; n.global_position.y = maxf(.15, n.global_position.y)
		if i.t > .5 and n.global_position.distance_to(pc) < .6: 
			n.queue_free(); pickups.erase(i); Sfx.play("pickup", .5)
			if i.kind == "hp": player.heal(i.val)
			else: loot.credits += i.val
	_waves(dt); _interact(dt); _haunt(dt)
	if stage == "mansion": _rooms()
	elif stage == "grave": grave_root.tick(dt)
	elif stage == "crypt": crypt_root.tick(dt)
	elif stage == "church": church_root.tick(dt)
	if mod == "hunger" and fighting: player.add_corruption(dt * 1.6)
	_drift(dt)

func _waves(dt: float) -> void:
	if not fighting: return
	wave_t -= dt
	if wave and wave_t <= 0 and wave_alive < (2 if stage == "mansion" else 3):
		wave_t = 2.2; var c: Vector3 = get_meta("wc"); var r: float = get_meta("wr"); var best := c; var bd := 0.0
		for i in 6: var a := randf() * TAU; var p := c + Vector3(cos(a), 0, sin(a)) * r * .75; var d := p.distance_to(player.global_position); if d > bd: bd = d; best = p
		var f := spawn(wave.pop_front(), best, c, r); f.set_meta("wave", true); wave_alive += 1
	elif wave.is_empty() and wave_alive <= 0 and wave_t <= 0: 
		fighting = false; var cb := wave_done
		if stage == "mansion": Sfx.music("loop_mansion")
		cb.call(); _goal()

## Assombrações livres: a qualquer momento, em qualquer sala, sem selo e sem trancar portas.
func _haunt(dt: float) -> void:
	if stage != "mansion" or fighting or switching or player.dead or player.locked: return
	if is_instance_valid(ghost) and ghost.alive: haunt_t = maxf(haunt_t, randf_range(16, 34) / (1 + .06 * (Game.threat - 1))); return
	haunt_t -= dt
	if haunt_t <= 0 and not scares.busy and player.grip.is_empty(): haunt_t = 12; scares.haunt()
func haunt_with(type: String, pos: Vector3, from_floor := false) -> Foe:
	if over or fighting or switching or stage != "mansion" or player.dead: return null
	haunts += 1; var f := spawn(type, Vector3(pos.x, mansion.center(room).y, pos.z), pos, 0); f.home = f.position; f.roam_t = randf_range(24, 34); f.tk = randf_range(2.2, 4.5); ghost = f
	if from_floor: f.rise = 1; f.position.y = f.home.y - 2.4; f.reset_physics_interpolation()
	return f

func _interact(dt: float) -> void:
	cur = {}; if fighting or switching or boss or player.dead: hold = 0; return
	var bd := 99.0
	for i in inter:
		if i.text == "EXTRAIR" and i.node and not beacon_on: continue
		var d: float = Vector2(i.pos.x - player.global_position.x, i.pos.z - player.global_position.z).length()
		if i.has("gate"):
			if d > i.r + .3 or time - i.born > 3: i.out = true
			if d < i.r and i.out: inter.erase(i); cur = {}; i.cb.call(); return
			continue
		if d < i.r and d < bd: bd = d; cur = i
	if cur.is_empty() or player.weak_target: hold = 0; return
	if player.cmd.use:
		hold += dt
		if hold >= cur.hold: hold = 0; player.cmd.use = false; hud.release_use(); var c := cur; inter.erase(c); cur = {}; Sfx.play("ui_ok", .7); c.cb.call()
	else: hold = maxf(0, hold - dt * 3)

func _rooms() -> void:
	var k := mansion.at(player.global_position)
	if k == room: return
	room = k; mansion.cull(k); var new := not explored.has(k); explored[k] = true
	if new:
		hud.place(mansion.rooms[k].name); if k == mansion.boss and broken < 3: later(1, func(): hud.toast("O portão está preso por %d selos." % (3 - broken)))
		if k == ambush and broken > 0: # emboscada: uma só entidade, sem trancar
			ambush = Vector2i(-1, -1); Sfx.play("creak", .8); later(1.1, func(): if not fighting and stage == "mansion": spawn(roster[0], mansion.center(k) + Vector3(0, 0, -3), mansion.center(k), 9))

func _drift(dt: float) -> void:
	for f in floaters: if is_instance_valid(f): f.rotation += Vector3(.05, .08, .03) * dt; f.position.y += sin(time * .5 + f.position.x) * dt * .3
func flicker() -> void:
	Sfx.play("creak", .4, 1.6); var t := create_tween()
	for i in 7: var on := i % 2 == 1; t.tween_callback(func(): for l in mansion.rooms[room].lights: l.visible = on; player.lamp.visible = on or i == 6); t.tween_interval(randf_range(.05, .22))
	t.tween_callback(func(): for l in mansion.rooms[room].lights: l.visible = true; player.lamp.visible = true)

func _process(dt: float) -> void:
	for k in mansion.seals: var s: Node3D = mansion.rooms[k].get("seal"); if s and s.has_meta("crystal"): s.get_meta("crystal").rotate_y(dt * 1.2)
	if switching or over: return
	# som do coração com pouca vida
	if player.hp < player.hp_max * .3 and not player.dead and fmod(time, .95) < dt: Sfx.play("heart", .9)
