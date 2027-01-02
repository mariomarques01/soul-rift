extends Node
## Estado global: dados de balanceamento, progresso salvo e configurações.

signal changed

const SAVE := "user://save.json"
const COL := {
	tech = Color("45b8ff"), rift = Color("a45bff"), soul = Color("5dffa0"),
	evil = Color("ff3d3d"), gold = Color("ffc65c"), ink = Color("0a0b14"), text = Color("e8ecf8"), dim = Color("8d95b0"),
}
const WEAPONS := {
	pistol = { name = "Pistola Espectral", desc = "Precisa e rápida. Balas de prata; a última do pente explode.", dmg = 20.0, rate = 4.6, clip = 14, reload = 1.05, pellets = 1, spread = 0.5, range = 42.0, auto = true, knock = 0.85, price = 0, color = Color("45b8ff"), gain = 6.0 },
	shotgun = { name = "Shotgun Exorcista", desc = "Chumbo de prata: dano brutal de perto. Empurra e interrompe ataques.", dmg = 13.0, rate = 1.25, clip = 5, reload = 1.6, pellets = 8, spread = 5.5, range = 17.0, auto = true, knock = 3.2, price = 250, color = Color("ffc65c"), gain = 16.0 },
}
const POWERS := {
	blink = { name = "Teletransporte", from = "observer", desc = "Atravessa inimigos e ataques. Deixa uma explosão para trás.", cost = 25.0, corr = 9.0, cd = 4.0 },
	burst = { name = "Explosão de Almas", from = "bride", desc = "Onda que fere e empurra tudo à sua volta.", cost = 40.0, corr = 15.0, cd = 8.0 },
	purify = { name = "Exorcismo", from = "", color = Color("ffe08a"), desc = "Centralize a mira: o pentagrama suga o fantasma e o transforma em cinzas. Quem tem um pacto resiste. Níveis recarregam mais rápido.", cost = 35.0, corr = -12.0, cd = 12.0 },
	photo = { name = "Câmera Espiritual", from = "", color = Color("dcebff"), desc = "O clarão congela fantasmas e revela cópias. Quem resiste ao exorcismo fica preso na fotografia.", cost = 35.0, corr = 0.0, cd = 14.0 },
	dome = { name = "Círculo Sagrado", from = "", color = Color("fff3c4"), desc = "Redoma que cura, expulsa fantasmas e bloqueia os poderes deles.", cost = 40.0, corr = -5.0, cd = 16.0 },
}
## Uma alma por espécie. Capturar a mesma outra vez deixa a alma mais forte.
const SOULS := {
	observer = { name = "Olhar Paralisante", btn = "OLHAR", desc = "Todo fantasma à sua frente congela por 3 segundos e fica vulnerável.", cost = 35.0, corr = 8.0, cd = 15.0, dmg = 12.0 },
	bride = { name = "Cortejo de Véus", btn = "VÉUS", desc = "Três reflexos da Noiva saem de você e atravessam os inimigos.", cost = 35.0, corr = 9.0, cd = 12.0, dmg = 26.0 },
	crianca = { name = "Esconde-Esconde", btn = "SUMIR", desc = "Você some por 4 segundos: nada o acerta, e o primeiro tiro vale por três.", cost = 30.0, corr = 7.0, cd = 15.0, dmg = 0.0 },
	sem_rosto = { name = "Garganta de Longe", btn = "GARGANTA", desc = "Ergue o alvo pelo pescoço, sufoca e arremessa contra o chão.", cost = 35.0, corr = 10.0, cd = 12.0, dmg = 13.0 },
	bruxa = { name = "Fogo-Fátuo", btn = "FOGO-FÁTUO", desc = "Cinco chamas verdes perseguem os fantasmas da sala.", cost = 30.0, corr = 7.0, cd = 10.0, dmg = 17.0 },
	ceifador = { name = "Ceifada", btn = "CEIFAR", desc = "A foice varre tudo à sua frente e corta projéteis.", cost = 30.0, corr = 9.0, cd = 8.0, dmg = 62.0 },
	carcereiro = { name = "Corrente", btn = "CORRENTE", desc = "Fisga o alvo, arrasta até você e o deixa vulnerável.", cost = 25.0, corr = 6.0, cd = 9.0, dmg = 20.0 },
	necromante = { name = "Morto Fiel", btn = "ERGUER", desc = "Um morto se levanta e luta por você durante 14 segundos.", cost = 40.0, corr = 10.0, cd = 20.0, dmg = 15.0 },
	imitador = { name = "Meu Duplo", btn = "DUPLO", desc = "Um eco seu repete cada tiro por 9 segundos.", cost = 35.0, corr = 8.0, cd = 18.0, dmg = 0.6 },
	rastejante = { name = "Bote", btn = "BOTE", desc = "Salta sobre o alvo e esmaga quem estiver em volta.", cost = 25.0, corr = 6.0, cd = 7.0, dmg = 46.0 },
	devorador = { name = "Vórtice", btn = "VÓRTICE", desc = "Abre um buraco que engole projéteis, suga fantasmas e implode.", cost = 40.0, corr = 11.0, cd = 17.0, dmg = 9.0 },
	infernal = { name = "Investida em Chamas", btn = "INVESTIDA", desc = "Atravessa os inimigos e deixa o chão queimando.", cost = 35.0, corr = 9.0, cd = 11.0, dmg = 38.0 },
	mae = { name = "Colo da Mãe", btn = "COLO", desc = "Dezenas de braços saem do chão, seguram todos os fantasmas e curam você.", cost = 45.0, corr = 12.0, cd = 20.0, dmg = 15.0 },
	sineiro = { name = "Última Badalada", btn = "SINO", desc = "Um sino gigante despenca sobre os fantasmas e cada badalada atordoa todos em volta.", cost = 45.0, corr = 12.0, cd = 18.0, dmg = 30.0 },
	cirurgiao = { name = "Mesa de Operação", btn = "OPERAR", desc = "O foco se acende, prende os fantasmas na luz e doze bisturis os cortam de todos os lados. Cada corte cura você.", cost = 45.0, corr = 12.0, cd = 19.0, dmg = 15.0 },
}
## Fases em ordem. A missão seguinte começa na última alcançada: nunca se volta sozinho.
const PHASES := ["Mansão Vesper", "Cemitério Vesper", "Cripta Vesper", "Igreja Vesper", "Hospital Vesper"]
const BOSSES := ["gravedigger", "mae", "sineiro", "cirurgiao"]
const ENTITIES := {
	observer = { name = "O Observador", hint = "Fica lento enquanto você olha para ele. Quando some, está atrás de você.", hp = 95.0, color = Color("a96bff") },
	bride = { name = "A Noiva Amaldiçoada", hint = "Cria cópias falsas: só a verdadeira tem o coração aceso. Saia da frente do grito.", hp = 145.0, color = Color("c4d9ff") },
	crianca = { name = "A Criança do Vazio", hint = "Ri, some e volta por trás. O toque dela rouba sua energia.", hp = 70.0, color = Color("b06bff") },
	sem_rosto = { name = "O Sem-Rosto", hint = "Só se move quando você não está olhando. Não desvie os olhos.", hp = 120.0, color = Color("c08bff") },
	bruxa = { name = "A Bruxa Espectral", hint = "Saia dos círculos verdes: o fogo brota do chão.", hp = 115.0, color = Color("4fe0c0") },
	ceifador = { name = "O Ceifador", hint = "Quando a foice subir, esquive. Se ele sumir, vire-se.", hp = 150.0, color = Color("a04dff") },
	carcereiro = { name = "O Carcereiro", hint = "Esquive da corrente, ou será arrastado até ele.", hp = 190.0, color = Color("b45cff") },
	necromante = { name = "O Necromante", hint = "Os mortos que ele ergue o protegem. Derrube-os primeiro.", hp = 140.0, color = Color("58d8b0") },
	imitador = { name = "O Imitador", hint = "Tem o seu rosto e a sua pontaria. Ande quando a linha travar.", hp = 125.0, color = Color("d070ff") },
	rastejante = { name = "O Rastejante", hint = "Rente ao chão e com um salto certeiro. Saia de onde você estava.", hp = 110.0, color = Color("a8e04a") },
	devorador = { name = "O Devorador", hint = "O vórtice engole balas e puxa você. Ataque quando ele se fechar.", hp = 210.0, color = Color("4a8cff") },
	infernal = { name = "O Infernal", hint = "Investe em linha reta e deixa o chão em chamas.", hp = 175.0, color = Color("ff6a22") },
	gravedigger = { name = "O Coveiro", hint = "Quando a pá crava no chão, o peito dele abre. É a sua chance.", hp = 1500.0, color = Color("5dffa0") },
	mae = { name = "A Mãe da Cripta", hint = "Depois do pranto ela se curva e chora: ataque. No fim, leve a alma dela.", hp = 1900.0, color = Color("ffa072") },
	sineiro = { name = "O Sineiro", hint = "O último golpe do sino crava no chão: é a hora de atacar. No fim, leve a alma dele.", hp = 2200.0, color = Color("8fc4ff") },
	cirurgiao = { name = "O Cirurgião", hint = "Depois do último talho a faca crava no chão: ataque. Saia da luz do foco. No fim, leve a alma dele.", hp = 2500.0, color = Color("8ff0dc") },
}
const UPGRADES := {
	vital = { name = "Vitalidade", desc = "+12 de vida máxima por nível" },
	core = { name = "Soul Core", desc = "+10% na velocidade de captura e +6 de energia por nível" },
	will = { name = "Vontade", desc = "-5% de corrupção ganha por nível" },
}
const MAX_LV := 8

var credits := 0
var essence := 0
var weapon := "pistol"
var weapon_lv := { pistol = 1, shotgun = 0 }
var power_lv := { blink = 1, burst = 1, purify = 1, dome = 1, photo = 1 }
var up_lv := { vital = 0, core = 0, will = 0 }
var captured := { observer = 0, bride = 0, crianca = 0, sem_rosto = 0, bruxa = 0, ceifador = 0, carcereiro = 0, necromante = 0, imitador = 0, rastejante = 0, devorador = 0, infernal = 0, gravedigger = 0, mae = 0, sineiro = 0, cirurgiao = 0 }
var souls := ["", ""]       # almas equipadas
var met := { observer = 0, bride = 0, crianca = 0, sem_rosto = 0, bruxa = 0, ceifador = 0, carcereiro = 0, necromante = 0, imitador = 0, rastejante = 0, devorador = 0, infernal = 0 } # missões em que cada um apareceu
var known := { bride = false, gravedigger = false, mae = false, sineiro = false, cirurgiao = false, sem_rosto = false, carcereiro = false, imitador = false, devorador = false } # resistências já descobertas
var notes: Array = []
var threat := 1
var threat_max := 1
var runs := 0
var wins := 0
var phase := 0              # índice em PHASES
var seen_help := false
var opt := { sens = 1.0, assist = 1.0, autofire = true, invert = false, fps60 = true, quality = 1, music = 0.7, sfx = 0.9, scale = 1.0, shake = true, scares = 2 }
var persist := true
var safe := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not FileAccess.file_exists(SAVE) and DisplayServer.is_touchscreen_available():
		opt.quality = 0
	load_game()
	apply_options()

func snapshot() -> Dictionary:
	return { v = 2, credits = credits, essence = essence, weapon = weapon, weapon_lv = weapon_lv, power_lv = power_lv, up_lv = up_lv, captured = captured, souls = souls, known = known, met = met,
		notes = notes, threat = threat, threat_max = threat_max, runs = runs, wins = wins, phase = phase, seen_help = seen_help, opt = opt }

func save_game() -> void:
	changed.emit()
	if not persist: return
	# grava ao lado e troca, para uma queda no meio não apagar o progresso
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(snapshot())); f.close()
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

func load_game() -> void:
	if not FileAccess.file_exists(SAVE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary: restore(d)

func restore(d: Dictionary) -> void:
	var base := snapshot()
	for k in base:
		if k == "v" or not d.has(k): continue
		var cur = base[k]; var val = d[k]
		if cur is Dictionary:
			if val is Dictionary:
				for s in cur:
					if val.has(s): cur[s] = _like(cur[s], val[s])
		elif k == "souls": souls = val.map(func(x): return str(x)).slice(0, 2) if val is Array and val.size() == 2 else cur
		elif k == "notes": notes = val.map(func(x): return int(x)) if val is Array else cur # JSON devolve decimais
		else: set(k, _like(cur, val))
	if not WEAPONS.has(weapon) or weapon_lv[weapon] < 1: weapon = "pistol"
	if d.has("v") and int(d.v) < 2: opt.sens = 1.0 # a câmera mudou: a sensibilidade antiga não vale mais
	weapon_lv.pistol = maxi(1, weapon_lv.pistol)
	for p in power_lv: power_lv[p] = maxi(1, power_lv[p]) # progresso antigo: todo poder já vem liberado
	threat = clampi(threat, 1, threat_max)
	phase = clampi(phase, 0, PHASES.size() - 1); if not d.has("phase") and captured.gravedigger > 0: phase = 2 # já venceu o Coveiro: segue da cripta
	if phase == 2 and captured.mae > 0: phase = 3 # venceu a Mãe quando a igreja ainda não existia
	if phase == 3 and captured.sineiro > 0: phase = 4 # venceu o Sineiro quando o hospital ainda não existia
	for i in 2: if not has_soul(souls[i]) or i == 1 and souls[1] == souls[0]: souls[i] = ""
	if not d.has("souls"): for k in SOULS: if has_soul(k): equip_soul(k, false) # progresso antigo: as almas já capturadas vêm equipadas

func reach(n: int) -> void: if n > phase: phase = n; save_game()

# ---- almas
func has_soul(id: String) -> bool: return SOULS.has(id) and captured.get(id, 0) > 0
## Ocupa um lugar livre; com os dois cheios, só troca se `swap`.
func equip_soul(id: String, swap := true) -> bool:
	if id in souls: return true
	var i := souls.find(""); if i < 0: if not swap: return false
	if i < 0: souls.pop_front(); souls.append(id)
	else: souls[i] = id
	return true
func drop_soul(id: String) -> void: var i := souls.find(id); if i >= 0: souls[i] = ""
func soul_mult(id: String) -> float: return 1.0 + .15 * clampi(captured.get(id, 0) - 1, 0, 6)

func _like(cur, val):
	if cur is bool: return bool(val) if (val is bool or val is float) else cur
	if cur is int: return maxi(0, int(val)) if (val is float or val is int) else cur
	if cur is float: return float(val) if (val is float or val is int) else cur
	return val if typeof(val) == typeof(cur) else cur

func apply_options() -> void:
	safe = OS.has_feature("web") and int(JavaScriptBridge.eval("window.SR_SAFE|0", true)) == 1 # o vídeo já caiu uma vez neste aparelho
	if safe: opt.quality = 0
	Engine.max_fps = 60 if opt.fps60 and not safe else 30
	var vp := get_viewport()
	vp.scaling_3d_scale = ([0.8, 0.9, 1.0] if DisplayServer.is_touchscreen_available() else [0.7, 0.85, 1.0])[clampi(opt.quality, 0, 2)]; vp.mesh_lod_threshold = 3.0 if opt.quality == 0 else 1.0
	vp.msaa_3d = Viewport.MSAA_DISABLED if opt.quality == 0 else Viewport.MSAA_2X

# ---- economia
func weapon_cost(id: String) -> int:
	return WEAPONS[id].price if weapon_lv[id] == 0 else int(80 * pow(1.55, weapon_lv[id] - 1))
func power_cost(id: String) -> int: return int(12 * pow(1.5, maxi(0, power_lv[id] - 1)))
func up_cost(id: String) -> int: return int(60 * pow(1.6, up_lv[id]))

func buy_weapon(id: String) -> bool:
	if weapon_lv[id] >= MAX_LV or credits < weapon_cost(id): return false
	credits -= weapon_cost(id); weapon_lv[id] += 1; save_game(); return true
func buy_power(id: String) -> bool:
	if power_lv[id] < 1 or power_lv[id] >= MAX_LV or essence < power_cost(id): return false
	essence -= power_cost(id); power_lv[id] += 1; save_game(); return true
func buy_up(id: String) -> bool:
	if up_lv[id] >= MAX_LV or credits < up_cost(id): return false
	credits -= up_cost(id); up_lv[id] += 1; save_game(); return true

func weapon_dmg(id: String) -> float: return WEAPONS[id].dmg * (1.0 + 0.14 * (maxi(1, weapon_lv[id]) - 1))
func power_mult(id: String) -> float: return 1.0 + 0.18 * (maxi(1, power_lv[id]) - 1)
func max_hp() -> float: return 100.0 + 12.0 * up_lv.vital
func max_energy() -> float: return 100.0 + 6.0 * up_lv.core
func threat_hp() -> float: return 1.0 + 0.32 * (threat - 1)
func threat_dmg() -> float: return 1.0 + 0.18 * (threat - 1)
func threat_loot() -> float: return 1.0 + 0.45 * (threat - 1)

## Faixas do design: 0 humano, 1 dano+, 2 vozes, 3 poder e risco, 4 transformação.
static func corruption_tier(c: float) -> int:
	return 4 if c >= 100.0 else 3 if c >= 76.0 else 2 if c >= 51.0 else 1 if c >= 26.0 else 0
static func corruption_dmg(c: float) -> float: return [1.0, 1.15, 1.3, 1.55, 1.55][corruption_tier(c)]
