class_name Ui
## Peças de interface: botões, painéis, textos e opções.

static func font(title := false) -> Font: return load("res://assets/fonts/Cinzel.ttf") if title else load("res://assets/fonts/Rajdhani-Bold.ttf")
static func style(bg: Color, border := Color.TRANSPARENT, w := 0, r := 10, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(w); s.set_corner_radius_all(r); s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * .6; s.content_margin_bottom = pad * .6; return s
static func label(t: String, fs := 22, c := Color("e8ecf8"), title := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", font(title)); l.add_theme_font_size_override("font_size", fs); l.add_theme_color_override("font_color", c); l.add_theme_constant_override("outline_size", 5); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .6)); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
static func para(t: String, fs := 19, c := Color("a9b2cc"), w := 0) -> Label:
	var l := label(t, fs, c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; if w: l.custom_minimum_size.x = w
	return l
static func button(t: String, cb: Callable, c := Color("45b8ff"), fs := 24, big := false) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", font()); b.add_theme_font_size_override("font_size", fs); b.custom_minimum_size.y = 64 if big else 50
	b.add_theme_stylebox_override("normal", style(Color(c.darkened(.78), .9) if not big else c.darkened(.45), Color(c, .75), 2)); b.add_theme_stylebox_override("hover", style(Color(c.darkened(.6), .95), c, 2)); b.add_theme_stylebox_override("pressed", style(c.darkened(.25), Color.WHITE, 2)); b.add_theme_stylebox_override("disabled", style(Color(.07, .08, .12, .8), Color(.3, .33, .42, .5), 1))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(.5, .54, .65)); b.pressed.connect(func(): Sfx.play("ui", .7); cb.call()); return b
static func panel(c := Color("45b8ff"), a := .84) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", style(Color(.028, .035, .07, a), Color(c, .35), 1, 14, 20)); return p
static func row(sep := 12) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); return h
static func col(sep := 10) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func grow() -> Control: var s := Control.new(); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.mouse_filter = Control.MOUSE_FILTER_IGNORE; return s
static func pips(n: int, mx: int, c: Color) -> Control:
	var h := row(4)
	for i in mx: var r := ColorRect.new(); r.custom_minimum_size = Vector2(20, 6); r.color = c if i < n else Color(.22, .25, .35); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(r)
	return h

static func slider(name: String, key: String, lo: float, hi: float, live := Callable()) -> Control:
	var h := row(); var l := label(name, 21); l.custom_minimum_size.x = 200; h.add_child(l); var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = .05; s.value = Game.opt[key]; s.custom_minimum_size = Vector2(220, 42); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.focus_mode = Control.FOCUS_NONE
	s.add_theme_stylebox_override("slider", style(Color(.2, .23, .34), Color.TRANSPARENT, 0, 4, 4)); s.add_theme_stylebox_override("grabber_area", style(Color("45b8ff"), Color.TRANSPARENT, 0, 4, 4)); s.add_theme_stylebox_override("grabber_area_highlight", style(Color("45b8ff"), Color.TRANSPARENT, 0, 4, 4))
	s.value_changed.connect(func(v): Game.opt[key] = v; if live.is_valid(): live.call()); s.drag_ended.connect(func(_c): Game.save_game()); h.add_child(s); return h
static func toggle(name: String, key: String, names := ["NÃO", "SIM"], cb := Callable()) -> Control:
	var h := row(); var l := label(name, 21); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(l); var b := button(names[int(Game.opt[key])], func(): pass, Color("45b8ff"), 20); b.custom_minimum_size = Vector2(150, 44)
	b.pressed.connect(func(): var n := (int(Game.opt[key]) + 1) % names.size(); Game.opt[key] = bool(n) if Game.opt[key] is bool else n; b.text = names[n]; Game.apply_options(); Game.save_game(); if cb.is_valid(): cb.call()); h.add_child(b); return h
static func options() -> Control:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 36); g.add_theme_constant_override("v_separation", 8)
	for c in [slider("Sensibilidade", "sens", .3, 2.5), slider("Ajuda de mira", "assist", 0, 1.5), slider("Tamanho dos botões", "scale", .8, 1.25), slider("Música", "music", 0, 1), slider("Efeitos sonoros", "sfx", 0, 1), toggle("Disparo automático", "autofire"), toggle("Inverter eixo vertical", "invert"), toggle("Tremor da câmera", "shake"), toggle("Sustos", "scares", ["SÓ CLIMA", "LEVES", "TODOS"]), toggle("Qualidade gráfica", "quality", ["LEVE", "MÉDIA", "ALTA"]), toggle("Quadros por segundo", "fps60", ["30", "60"])]: c.custom_minimum_size.x = 430; g.add_child(c)
	return g
