extends CanvasLayer
## On-screen HUD: inventory, room name, minimap, leave button, joystick,
## search button, pop-up messages, room-change fade and the end screen.

signal leave_requested
signal search_pressed
signal rematch_requested
signal briefing_done
signal crawl_pressed
signal taunt_pressed
signal gadget_pressed
signal trap_chosen(kind: String)
signal attack_pressed
signal fire_pressed
signal throw_pressed
signal view_pressed
signal pause_pressed
signal resumed

const World = preload("res://scripts/core/world.gd")
const Joystick = preload("res://scripts/ui/joystick.gd")
const ActionButton = preload("res://scripts/ui/action_button.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const Style = preload("res://scripts/ui/style.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const DuctView = preload("res://scripts/ui/hud/duct_view.gd")
const Briefing = preload("res://scripts/ui/hud/briefing.gd")
const Debrief = preload("res://scripts/ui/hud/debrief.gd")
const Iris = preload("res://scripts/ui/hud/iris.gd")
const PauseCard = preload("res://scripts/ui/hud/pause_card.gd")

var world: World
var joystick: Joystick
var search_button: ActionButton
var trap_button: ActionButton
var attack_button: ActionButton
var crawl_button: ActionButton
var taunt_button: ActionButton
## Uses the smoke bomb or bug you're carrying (shown only while you have one).
var gadget_button: ActionButton
var fire_button: ActionButton
var throw_button: ActionButton
## False while the exit's hidden (a host's rule) and you've not found it yet.
var exit_known := true
## The room you've bugged (or (-1, -1)), and the colours of who's in it.
var bug_room := Vector2i(-1, -1)
var bug_marks: Array = []
var _known_vents: Array = []
var _status: Control
var _clock_mine := 0.0
## Rivals' clocks, top-right: [{ "clock": float, "accent": Color, "out": bool }].
var _rivals: Array = []
var _hp := 3
var _max_hp := 3
var _darts := 3
var _bombs := 3
var _trap_options := {}       # kind -> ActionButton
var _trap_menu_open := false
var _trap_menu_timer := 0.0
var _flash: ColorRect
var _gadgets: Array = []
var _room_label: Label
var _minimap: Control
var _inventory: Control
var _fade: ColorRect
var _iris: Iris
var _toast: Label
var _tape: PanelContainer
var _toast_full := ""
var _toast_chars := 0.0
var _toast_tween: Tween
var _end: Debrief
var _room := Vector2i.ZERO
var _accent := Color.WHITE
var _held: Array = []
var _bar: ColorRect
var _leave: Button
var _view_button: Button
var _watching: Label
var _pause_button: Button
var _pause_card: PauseCard
## In first person, the way you're looking (an arrow on the mini-map); NAN when overhead.
var _facing := NAN
var _has_case := false


func setup(p_world: World, who: String, accent: Color) -> void:
	world = p_world
	_accent = accent

	# Everything on this layer is scaled up on small screens (phones).
	scale = Vector2.ONE * Ui.scale()

	joystick = Joystick.new()
	add_child(joystick)

	search_button = ActionButton.new()
	search_button.label = "SEARCH"
	search_button.accent = accent
	search_button.radius = 70.0
	search_button.pressed.connect(func(): search_pressed.emit())
	add_child(search_button)

	attack_button = ActionButton.new()
	attack_button.label = "ATTACK"
	attack_button.icon = "COSH"
	attack_button.accent = Color("ff7a1a")
	attack_button.radius = 58.0
	attack_button.pressed.connect(func(): attack_pressed.emit())
	add_child(attack_button)

	crawl_button = ActionButton.new()
	crawl_button.label = "CRAWL"
	crawl_button.icon = "VENT"
	crawl_button.accent = Color("ffd23f")
	crawl_button.radius = 52.0
	crawl_button.visible = false
	crawl_button.pressed.connect(func(): crawl_pressed.emit())
	add_child(crawl_button)

	fire_button = ActionButton.new()
	fire_button.label = "FIRE"
	fire_button.icon = "DART"
	fire_button.accent = Color("ff7a1a")
	fire_button.radius = 48.0
	fire_button.pressed.connect(func(): fire_pressed.emit())
	add_child(fire_button)

	gadget_button = ActionButton.new()
	gadget_button.accent = Color("5dff8a")
	gadget_button.radius = 42.0
	gadget_button.visible = false
	gadget_button.pressed.connect(func(): gadget_pressed.emit())
	add_child(gadget_button)
	taunt_button = ActionButton.new()
	taunt_button.label = "TAUNT"
	taunt_button.icon = "TAUNT"
	taunt_button.accent = Color("c79bff")
	taunt_button.radius = 34.0
	taunt_button.pressed.connect(func(): taunt_pressed.emit())
	add_child(taunt_button)
	throw_button = ActionButton.new()
	throw_button.label = "THROW"
	throw_button.icon = "BOMB"
	throw_button.accent = Color("ff5a3c")
	throw_button.radius = 46.0
	throw_button.pressed.connect(func(): throw_pressed.emit())
	add_child(throw_button)

	_status = Control.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.draw.connect(_draw_status)
	add_child(_status)

	trap_button = ActionButton.new()
	trap_button.label = "TRAP"
	trap_button.icon = "BOMB"
	trap_button.accent = accent
	trap_button.radius = 50.0
	trap_button.pressed.connect(_toggle_trap_menu)
	add_child(trap_button)
	for kind in ["BOMB", "SPRING", "WIRE", "SHOCK", "GLUE"]:
		var b := ActionButton.new()
		b.label = kind
		b.icon = kind
		b.accent = Color("ffd23f")
		b.radius = 44.0
		b.visible = false
		b.pressed.connect(func():
			_close_trap_menu()
			trap_chosen.emit(kind))
		add_child(b)
		_trap_options[kind] = b

	_bar = ColorRect.new()
	_bar.color = Color(0, 0, 0, 0.55)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)

	var who_label := _label(who, 20, accent)
	who_label.position = Vector2(16, 16)
	add_child(who_label)

	_inventory = Control.new()
	_inventory.position = Vector2(196, 6)
	_inventory.size = Vector2(500, 48)
	_inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory.draw.connect(_draw_inventory)
	add_child(_inventory)

	_room_label = _label("", 26, Color.WHITE)
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_room_label.add_theme_font_override("font", Style.stencil())
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.05, 0.06, 0.9)
	plate.border_color = Color(1, 1, 1, 0.3)
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(4)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	_room_label.add_theme_stylebox_override("normal", plate)
	add_child(_room_label)

	_leave = Button.new()
	_leave.text = "LEAVE"
	_leave.size = Vector2(96, 40)
	_leave.add_theme_font_size_override("font_size", 18)
	_leave.pressed.connect(func(): leave_requested.emit())
	add_child(_leave)
	# Isometric / first-person switch.
	_view_button = Button.new()
	_view_button.text = "1ST PERSON"
	_view_button.size = Vector2(128, 40)
	_view_button.add_theme_font_size_override("font_size", 16)
	_view_button.focus_mode = Control.FOCUS_NONE
	_view_button.pressed.connect(func(): view_pressed.emit())
	add_child(_view_button)

	_watching = _label("", 20, Color.WHITE)
	_watching.add_theme_font_override("font", Style.stencil())
	_watching.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_watching.add_theme_color_override("font_outline_color", Color.BLACK)
	_watching.add_theme_constant_override("outline_size", 6)
	_watching.visible = false
	add_child(_watching)

	# One-player games can be paused (hidden in multiplayer).
	_pause_button = Button.new()
	_pause_button.text = "PAUSE"
	_pause_button.size = Vector2(90, 40)
	_pause_button.add_theme_font_size_override("font_size", 16)
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.visible = false
	_pause_button.pressed.connect(func(): pause_pressed.emit())
	add_child(_pause_button)

	_minimap = Control.new()
	_minimap.size = Vector2(56, 56)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	add_child(_minimap)

	# Messages are typed out onto a strip of ticker tape.
	_tape = PanelContainer.new()
	var tape_style := StyleBoxFlat.new()
	tape_style.bg_color = Style.PAPER
	tape_style.border_color = Style.PAPER_DARK
	tape_style.border_width_top = 2
	tape_style.border_width_bottom = 2
	tape_style.shadow_color = Color(0, 0, 0, 0.5)
	tape_style.shadow_size = 6
	tape_style.shadow_offset = Vector2(3, 4)
	tape_style.content_margin_left = 22
	tape_style.content_margin_right = 22
	tape_style.content_margin_top = 8
	tape_style.content_margin_bottom = 8
	_tape.add_theme_stylebox_override("panel", tape_style)
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.rotation = -0.012
	_tape.modulate.a = 0.0
	add_child(_tape)
	_toast = _label("", 22, Style.INK)
	_toast.add_theme_font_override("font", Style.mono_bold())
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tape.add_child(_toast)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0, 0, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_iris = Iris.new()
	add_child(_iris)
	_pause_card = PauseCard.new(_area())
	_pause_card.resumed.connect(func(): resumed.emit())
	_pause_card.abandoned.connect(func(): leave_requested.emit())
	add_child(_pause_card)

	get_viewport().size_changed.connect(_layout)
	_layout()


func _place(b: Control, centre: Vector2) -> void:
	b.position = centre - b.size / 2.0


## Clock, health and darts (top-left) and the rivals' clocks (top-right).
func set_status(mine: float, rivals: Array, hp: int, max_hp: int, darts: int, bombs := 0) -> void:
	if absf(mine - _clock_mine) < 0.05 and rivals == _rivals and hp == _hp and darts == _darts and bombs == _bombs:
		return
	_bombs = bombs
	throw_button.label = "THROW ×%d" % bombs
	throw_button.queue_redraw()
	_clock_mine = mine
	_rivals = rivals
	_hp = hp
	_max_hp = max_hp
	_darts = darts
	fire_button.label = "FIRE ×%d" % darts
	fire_button.queue_redraw()
	_status.queue_redraw()


static func _fmt(t: float) -> String:
	var s := int(ceil(maxf(t, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


func _draw_status() -> void:
	var font := ThemeDB.fallback_font
	var low := _clock_mine < 30.0
	var blink := low and int(Time.get_ticks_msec() / 300) % 2 == 0
	var col := Color("ff5a5f") if low else Color.WHITE
	# Lay the row out from the clock's width (4 digits from 10:00 up).
	var clock_text := _fmt(_clock_mine)
	var pips_x := 46.0 + font.get_string_size(clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 22.0
	var darts_x := pips_x + _max_hp * 22.0 + 4.0
	var bombs_x := darts_x + 44.0
	var bg := Rect2(8, 4, bombs_x + 40.0, 38)
	_status.draw_rect(bg, Color(0, 0, 0, 0.45))
	# Stopwatch icon
	var c := Vector2(28, 23)
	_status.draw_arc(c, 11, 0, TAU, 24, col, 2.5, true)
	_status.draw_line(c, c + Vector2(0, -7), col, 2.0)
	_status.draw_line(c, c + Vector2(5, 2), col, 2.0)
	_status.draw_rect(Rect2(c.x - 3, c.y - 16, 6, 3), col)
	var clock_col := Color(col, 0.35) if blink else col
	_status.draw_string(font, Vector2(46, 32), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, clock_col)
	# Health pips
	for i in _max_hp:
		var p := Vector2(pips_x + i * 22, 23)
		_status.draw_circle(p, 8, Color(0, 0, 0, 0.5))
		_status.draw_circle(p, 6.5, _accent if i < _hp else Color(1, 1, 1, 0.15))
	# Darts left
	Icons.draw(_status, "DART", Vector2(darts_x, 23), 22.0, _darts > 0)
	_status.draw_string(font, Vector2(darts_x + 14, 31), "%d" % _darts, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	# Bombs left (to throw, or to hide as traps)
	Icons.draw(_status, "BOMB", Vector2(bombs_x, 23), 22.0, _bombs > 0)
	_status.draw_string(font, Vector2(bombs_x + 14, 31), "%d" % _bombs, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	_draw_rival_clocks(font)


## One "● 5:53" per rival, in their colour, right-aligned; "OUT" once eliminated.
func _draw_rival_clocks(font: Font) -> void:
	if _rivals.is_empty():
		return
	var texts := []
	var width := 12.0
	for r in _rivals:
		var txt: String = "OUT" if r["out"] else _fmt(r["clock"])
		texts.append(txt)
		width += 22.0 + font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 14.0
	var x := _status.size.x - width - 8.0
	_status.draw_rect(Rect2(x, 4, width, 38), Color(0, 0, 0, 0.45))
	x += 12.0
	for i in _rivals.size():
		var r: Dictionary = _rivals[i]
		var a := 0.35 if r["out"] else 0.85
		Icons.mark(_status, r.get("mark", "circle"), Vector2(x + 7, 23), 7.0, Color(r["accent"], a))
		x += 22.0
		_status.draw_string(font, Vector2(x, 31), texts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, a))
		x += font.get_string_size(texts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 14.0


## Size of this layer in its own (scaled) units.
func _area() -> Vector2:
	return Ui.view_size(self) / scale.x


## Positions everything relative to the screen edges, so it fits any shape.
func _layout() -> void:
	var L := _area()
	_bar.size = Vector2(L.x, 60)
	joystick.position = Vector2(0, 60)
	joystick.size = Vector2(L.x * 0.5, L.y - 60)
	joystick.queue_redraw()
	# Right-hand action cluster (positions are button centres).
	_place(search_button, Vector2(L.x - 105, L.y - 105))
	_place(attack_button, Vector2(L.x - 95, L.y - 268))
	_place(fire_button, Vector2(L.x - 228, L.y - 222))
	_place(trap_button, Vector2(L.x - 250, L.y - 78))
	_place(crawl_button, Vector2(L.x - 238, L.y - 352))
	_place(throw_button, Vector2(L.x - 92, L.y - 400))
	_place(taunt_button, Vector2(L.x - 214, L.y - 470))
	_place(gadget_button, Vector2(L.x - 350, L.y - 410))
	# Trap options fan out to the left of the TRAP button.
	var spots := [
		Vector2(L.x - 380, L.y - 72), Vector2(L.x - 392, L.y - 178), Vector2(L.x - 345, L.y - 280),
		Vector2(L.x - 500, L.y - 120), Vector2(L.x - 470, L.y - 240),
	]
	var kinds := ["BOMB", "SPRING", "WIRE", "SHOCK", "GLUE"]
	for i in kinds.size():
		_place(_trap_options[kinds[i]], spots[i])
	_status.position = Vector2(0, 60)
	_status.size = Vector2(L.x, 44)
	_flash.size = L
	_leave.position = Vector2(L.x - 110, 10)
	_view_button.position = Vector2(L.x - 252, 10)
	_minimap.position = Vector2(L.x - 330, 12)
	_pause_button.position = Vector2(L.x - 432, 10)
	_watching.position = Vector2(0, 108)
	_watching.size = Vector2(L.x, 30)
	_fit_room_label()
	_fade.size = L
	_iris.size = L
	if _end:
		_end.size = L


## `focus` is where the iris opens from, in viewport pixels (the agent).
func show_room(room: Vector2i, animate: bool, focus := Vector2(-1, -1)) -> void:
	_room = room
	_room_label.text = world.rooms[room]["name"].to_upper()
	_fit_room_label()
	_room_label.add_theme_color_override("font_color", (world.rooms[room]["tint"] as Color).lightened(0.45))
	_minimap.queue_redraw()
	if animate:
		var at := focus / scale.x if focus.x >= 0.0 else _area() / 2.0
		_iris.play(at)


func set_inventory(items: Array, has_case: bool, gadgets: Array = []) -> void:
	_held = items.duplicate()
	_has_case = has_case
	_gadgets = gadgets.duplicate()
	_inventory.queue_redraw()


## Your bug's room on the map, with a dot in each colour it hears.
func set_bug(room: Vector2i, marks: Array) -> void:
	if room != bug_room or marks != bug_marks:
		bug_room = room
		bug_marks = marks
		_minimap.queue_redraw()


## Shows the gadget button for `gadget` (a smoke bomb or bug), or hides it ("").
func set_gadget(gadget: String, usable: bool) -> void:
	gadget_button.visible = gadget != ""
	if gadget != "" and gadget_button.icon != gadget:
		gadget_button.icon = gadget
		gadget_button.label = "SMOKE" if gadget == World.SMOKE else "PLANT BUG"
		gadget_button.queue_redraw()
	gadget_button.enabled = usable


## Which traps can be set right here (furniture traps / a doorway tripwire).
func set_trap_options(furniture: bool, door: bool) -> void:
	trap_button.enabled = furniture or door
	_trap_options["BOMB"].enabled = furniture
	_trap_options["SPRING"].enabled = furniture
	_trap_options["WIRE"].enabled = door
	_trap_options["SHOCK"].enabled = furniture
	_trap_options["GLUE"].enabled = furniture
	if _trap_menu_open:
		_trap_menu_timer -= get_process_delta_time()
		if _trap_menu_timer <= 0.0 or not trap_button.enabled:
			_close_trap_menu()


func _toggle_trap_menu() -> void:
	if _trap_menu_open:
		_close_trap_menu()
		return
	_trap_menu_open = true
	_trap_menu_timer = 4.0
	for k in _trap_options:
		_trap_options[k].visible = true


func _close_trap_menu() -> void:
	_trap_menu_open = false
	for k in _trap_options:
		_trap_options[k].visible = false


## Shows which way you're looking on the mini-map (NAN to hide it).
func set_facing(angle: float) -> void:
	if is_nan(angle) and is_nan(_facing):
		return
	_facing = angle
	_minimap.queue_redraw()


## Updates the view switch to offer the other view.
## Once you're out: hides your controls and says whose mission you're
## watching; the view button moves you on to the next agent.
func set_watching(agent_name: String, col: Color) -> void:
	for b in [search_button, trap_button, attack_button, fire_button, throw_button, crawl_button, taunt_button,
			gadget_button, joystick]:
		b.visible = false
	_close_trap_menu()
	_view_button.text = "NEXT AGENT"
	_watching.text = "OUT  ·  WATCHING %s" % agent_name
	_watching.add_theme_color_override("font_color", col)
	_watching.visible = true


## Shows the PAUSE button (one-player games only).
func set_pausable(on: bool) -> void:
	_pause_button.visible = on
	_fit_room_label()


## Shows or hides the "mission on hold" card.
func show_pause(on: bool) -> void:
	_pause_card.show_card(on, _area())


## The "signal lost" card while reconnecting to the host (seconds left to do
## it in), or hidden (negative).
func show_signal_lost(seconds: float) -> void:
	_pause_card.show_lost(seconds, _area())


func set_first_person(on: bool) -> void:
	_view_button.text = "OVERHEAD" if on else "1ST PERSON"


## Shows the CRAWL button while standing at a vent.
func set_crawl(on: bool) -> void:
	if crawl_button.visible != on:
		crawl_button.visible = on
		if on:
			crawl_button.scale = Vector2(0.6, 0.6)
			create_tween().tween_property(crawl_button, "scale", Vector2.ONE, 0.15)


func set_known_vents(pairs: Array) -> void:
	_known_vents = pairs.duplicate()
	_minimap.queue_redraw()


## The cut-away of the agent crawling through a duct, shown for `seconds`.
func show_duct(crawl_sheet: Texture2D, seconds: float, dog_sheet: Texture2D = null) -> void:
	add_child(DuctView.new(_area(), crawl_sheet, seconds, dog_sheet))


## Sizes the room-name plate to the name, centred in the space in the top bar.
func _fit_room_label() -> void:
	var L := _area()
	var space := maxf(0.0, L.x - 650 - (442 if _pause_button.visible else 340))
	# A long name is set smaller, rather than spilling over the tool belt.
	var fs := 26
	var w := Style.stencil().get_string_size(_room_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 40
	while w > space and fs > 16:
		fs -= 1
		w = Style.stencil().get_string_size(_room_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 40
	_room_label.add_theme_font_size_override("font_size", fs)
	_room_label.size = Vector2(minf(space, w), 42)
	_room_label.position = Vector2(650 + (space - _room_label.size.x) / 2.0, 9)
	_room_label.visible = space > 160


## A quick coloured flash over the whole screen (when you get caught).
func flash(col: Color) -> void:
	var calm: bool = Settings.reduced_motion
	_flash.color = Color(col, 0.15 if calm else 0.45)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.9 if calm else 0.5)


func toast(msg: String, col := Color.WHITE, seconds := 2.5) -> void:
	# Warnings (yellow) are typed in red ink, everything else in black.
	var warn := col.r > 0.9 and col.g > 0.7 and col.b < 0.5
	_toast.add_theme_color_override("font_color", Style.RED_INK if warn else Style.INK)
	_toast_full = msg
	_toast_chars = 0.0
	_toast.text = ""
	if _toast_tween:
		_toast_tween.kill()
	_tape.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds + msg.length() / 70.0)
	_toast_tween.tween_property(_tape, "modulate:a", 0.0, 0.4)


func _process(delta: float) -> void:
	var L := _area()
	# Type the ticker tape out, and keep it centred above the controls.
	if _toast_chars < _toast_full.length():
		var before := int(_toast_chars)
		_toast_chars = minf(_toast_full.length(), _toast_chars + delta * 70.0)
		_toast.text = _toast_full.left(int(_toast_chars))
		if int(_toast_chars) / 4 != before / 4:
			Sound.play("type%d" % randi_range(1, 3), -16.0, false, 0.1)
	# Size the tape to the full text so it doesn't grow while typing.
	var f := Style.mono_bold()
	var widest := 0.0
	for line in _toast_full.split("\n"):
		widest = maxf(widest, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	_toast.custom_minimum_size = Vector2(minf(widest + 4.0, L.x - 90.0), 0)
	_tape.size = Vector2.ZERO
	_tape.position = Vector2((L.x - _tape.size.x) / 2.0, L.y - 150.0 - _tape.size.y / 2.0)


## The case-file debrief at the end of the match.
func show_end(winner: int, my_id: int, winner_name: String, reason: String, can_rematch: bool,
		timeline: Array = [], commendations: Array = []) -> void:
	for b in [search_button, trap_button, attack_button, fire_button, throw_button, crawl_button, taunt_button,
			gadget_button, joystick]:
		b.visible = false
	_watching.visible = false
	_close_trap_menu()
	if _toast_tween:
		_toast_tween.kill()
	_tape.modulate.a = 0.0
	_end = Debrief.new(_area(), winner == my_id, winner, winner_name, reason, can_rematch, timeline, commendations)
	_end.rematch_requested.connect(rematch_requested.emit)
	_end.leave_requested.connect(leave_requested.emit)
	add_child(_end)


## The mission briefing typed out at the start of a match, then it
## self-destructs. Any tap or key skips it.
func show_briefing(agent_name: String, rivals: String, minutes: int) -> void:
	var b := Briefing.new(_area(), agent_name, rivals, minutes)
	b.finished.connect(briefing_done.emit)
	add_child(b)


func _draw_inventory() -> void:
	var slots: Array = World.INTEL + [World.BRIEFCASE]
	for i in slots.size():
		var c := Vector2(24 + i * 47, 24)
		var item: String = slots[i]
		var have := _held.has(item) or (item == World.BRIEFCASE and _has_case)
		_inventory.draw_circle(c, 22, Color(1, 1, 1, 0.12 if have else 0.04))
		if have:
			_inventory.draw_arc(c, 22, 0, TAU, 32, Color(_accent, 0.9), 2.0, true)
		Icons.draw(_inventory, item, c, 30.0, have)
		if i == World.INTEL.size() - 1:
			_inventory.draw_line(Vector2(c.x + 25, 6), Vector2(c.x + 25, 42), Color(1, 1, 1, 0.2), 1.0)
	# Tool belt: smaller gadget icons.
	var x0 := 24 + slots.size() * 47 + 4
	_inventory.draw_line(Vector2(x0 - 25, 6), Vector2(x0 - 25, 42), Color(1, 1, 1, 0.2), 1.0)
	var belt: Array = World.GADGETS + World.ACTIVE_GADGETS
	for i in belt.size():
		var g: String = belt[i]
		var c := Vector2(x0 + i * 34, 24)
		var have := _gadgets.has(g)
		_inventory.draw_circle(c, 16, Color(1, 1, 1, 0.12 if have else 0.04))
		if have:
			_inventory.draw_arc(c, 16, 0, TAU, 28, Color("ffd23f", 0.9), 2.0, true)
		Icons.draw(_inventory, g, c, 24.0, have)


func _draw_minimap() -> void:
	# Isometric mini-map matching the room view's orientation; the exit room is green.
	# Room size shrinks so bigger bases still fit the 56px map.
	var a := 9.0 * 6.0 / float(world.cols + world.rows)
	var origin := Vector2(28 - (world.cols - world.rows) * a * 0.5, 8 + (6 - world.cols - world.rows) * a * 0.25)
	for y in world.rows:
		for x in world.cols:
			var c := origin + Vector2((x - y) * a, (x + y) * a * 0.5 + a * 0.5)
			var pts := PackedVector2Array([
				c + Vector2(0, -a * 0.5 + 1), c + Vector2(a - 1.5, 0), c + Vector2(0, a * 0.5 - 1), c + Vector2(-a + 1.5, 0)])
			var here := Vector2i(x, y) == _room
			var col := Color(_accent, 0.9) if here else Color(1, 1, 1, 0.15)
			if not here and Vector2i(x, y) == world.exit_room and exit_known:
				col = Color("5dff8a", 0.55)
			_minimap.draw_colored_polygon(pts, col)
			if Vector2i(x, y) == world.secure_room:
				# The secure room: a red padlock until you've got in.
				_minimap.draw_rect(Rect2(c - Vector2(2.5, 1.5), Vector2(5, 4)), Color("ff3b3b"))
				_minimap.draw_arc(c - Vector2(0, 1.5), 1.8, PI, TAU, 8, Color("ff3b3b"), 1.0)
			if Vector2i(x, y) == bug_room:
				# Your bug: a green outline, and a dot for each agent it hears.
				var ring := pts.duplicate()
				ring.append(pts[0])
				_minimap.draw_polyline(ring, Color("5dff8a"), 1.5, true)
				for k in bug_marks.size():
					_minimap.draw_circle(c + Vector2((k - (bug_marks.size() - 1) / 2.0) * 3.5, 0), 1.8, bug_marks[k])
	# First person: an arrow in your room pointing the way you're looking.
	if not is_nan(_facing):
		var c := origin + Vector2((_room.x - _room.y) * a, (_room.x + _room.y) * a * 0.5 + a * 0.5)
		var d := World.floor_to_screen_dir(Vector2.from_angle(_facing)).normalized()
		var side := Vector2(-d.y, d.x)
		var tip := c + d * a * 0.9
		_minimap.draw_colored_polygon(PackedVector2Array([tip, c - d * a * 0.3 + side * a * 0.45,
				c - d * a * 0.3 - side * a * 0.45]), Color.WHITE)
	# Vent shortcuts you've found: dashed yellow links.
	for pair in _known_vents:
		var ra: Vector2i = world.vents[pair[0]]["room"]
		var rb: Vector2i = world.vents[pair[1]]["room"]
		var ca := origin + Vector2((ra.x - ra.y) * a, (ra.x + ra.y) * a * 0.5 + a * 0.5)
		var cb := origin + Vector2((rb.x - rb.y) * a, (rb.x + rb.y) * a * 0.5 + a * 0.5)
		_minimap.draw_dashed_line(ca, cb, Color(1.0, 0.86, 0.15, 0.9), 1.5, 3.0)
		_minimap.draw_circle(ca, 2.0, Color(1.0, 0.86, 0.15))
		_minimap.draw_circle(cb, 2.0, Color(1.0, 0.86, 0.15))


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
