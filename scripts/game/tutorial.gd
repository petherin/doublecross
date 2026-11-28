extends CanvasLayer
## SOLO TRAINING: a guided first mission. A fixed base, the intel laid out
## close by, and a training dummy (a bot that never moves). A card at the top
## of the screen says what to do next, and moves on once you've done it:
## walk, search, set a trap, take out the dummy, gloat, find the rest of the
## intel, get into the secure room with the KEYCARD, and walk out of the exit.

const World = preload("res://scripts/core/world.gd")
const Style = preload("res://scripts/ui/style.gd")
const Ui = preload("res://scripts/ui/ui.gd")

## The training base (it has a secure room next to a neighbour of the start).
const SEED := 4242

const STEPS := [
	["MOVE", "Welcome to training, agent. Walk with the stick on the left (or WASD) to the piece of "
		+ "furniture that's glowing."],
	["SEARCH", "Press SEARCH (or E) to rummage through it."],
	["TRAPS", "That's the PASSPORT, one of four pieces of intel. Now leave a nasty surprise for your rivals: "
		+ "stand by any furniture, press TRAP and pick one (or press 2 for a spring trap)."],
	["FIGHT", "A training dummy! Up close, ATTACK (F) swings your cosh; from further off, FIRE (G) shoots a "
		+ "dart. Three hits take it out."],
	["GLOAT", "Down it goes. Rub it in: press TAUNT (T)."],
	["SEARCH THE BASE", "The CASH and the KEYCARD are hidden in the rooms next door. Walk through a doorway "
		+ "(arrows on the floor point to them) and search. Your map is at the top right."],
	["THE SECURE ROOM", "The MICROFILM is in the secure room: red bars across its doors, and a padlock on your "
		+ "map. With the KEYCARD the bars turn green and let you in. Go and get it."],
	["GET OUT", "That's all four! Get to the EXIT: the green room on your map. (A real mission also has "
		+ "rivals, traps, air vents and a dog called Nacho...)"],
	["DONE", "Training complete. You're ready for the field, agent."],
]

var game: Node
var step := 0
var dummy: Node
var _passport := -1
var _card: PanelContainer
var _title: Label
var _text: Label


func _init(p_game: Node) -> void:
	game = p_game
	layer = 3


func _ready() -> void:
	game.presenter.skip_record = true   # practice doesn't go on your record
	# The ticker-tape tips would only talk over the card.
	for c in game.get_children():
		if c.get_script() == load("res://scripts/game/tips.gd"):
			c.queue_free()
	_stage()
	_build_card()
	_show_step()
	game.event_happened.connect(_on_event)


## Lays the intel out for the lesson and parks the dummy.
func _stage() -> void:
	var me: Node = game.local_agent
	var start: Vector2i = me.room
	for k in game.contents.keys():
		if game.contents[k] in World.INTEL or game.contents[k] in [World.BRIEFCASE, World.DECOY]:
			game.contents.erase(k)
	game.inventories[game.my_id]["case"] = true   # (carry everything this time)
	_passport = _free_spot(start)
	game.contents[World.furniture_key(start, _passport)] = "PASSPORT"
	var next_door := []
	for d in World.DIR_VEC:
		var n: Vector2i = start + World.DIR_VEC[d]
		if game.world.rooms.has(n) and n != game.world.secure_room:
			next_door.append(n)
	game.contents[World.furniture_key(next_door[0], _free_spot(next_door[0]))] = "CASH"
	var other: Vector2i = next_door[1] if next_door.size() > 1 else next_door[0]
	game.contents[World.furniture_key(other, _free_spot(other))] = World.KEYCARD
	var sr: Vector2i = game.world.secure_room
	game.contents[World.furniture_key(sr, _free_spot(sr))] = "MICROFILM"
	for bid in game.bots:
		dummy = game.agent_of(bid)
		game.bots[bid].set_physics_process(false)
		dummy.display_name = "TRAINING DUMMY"
	game.sync_state(game.contents, game.inventories, game.traps, {})


## Furniture in `room` with nothing in it (and not Nacho's kennel).
func _free_spot(room: Vector2i) -> int:
	var best := -1
	var best_d := INF
	for i in game.world.furniture(room).size():
		var k := World.furniture_key(room, i)
		if game.contents.has(k) or game.world.is_kennel(room, i):
			continue
		var d: float = (game.world.furniture(room)[i]["rect"] as Rect2).get_center().distance_to(World.ROOM.get_center())
		if d < best_d:
			best_d = d
			best = i
	return best


func _process(_delta: float) -> void:
	var me: Node = game.local_agent
	var inv: Dictionary = game.inventories[game.my_id]
	match step:
		0:
			if game.nearest_furniture(me) == _passport and me.room == _start_room():
				_advance()
		1:
			if inv["items"].has("PASSPORT"):
				_advance()
		2:
			if game.traps_owned_by(game.my_id) > 0:
				_advance()
				_bring_dummy()
		4:
			if game.presenter.tally.get("taunts", 0) > 0:
				_advance()
		5:
			if inv["items"].has("CASH") and inv["items"].has(World.KEYCARD):
				_advance()
		6:
			if inv["items"].has("MICROFILM"):
				_advance()
		7:
			if game.over and game.result.get("winner", 0) == game.my_id:
				Settings.trained = true
				Settings.save()
				_advance()
	if dummy:
		dummy.frozen = true
	# (Not over the briefing.)
	_card.visible = not me.frozen and (not game.over or step == STEPS.size() - 1)


func _on_event(e: Dictionary) -> void:
	if step == 3 and e.get("type", "") == "down" and dummy and e.get("pid", 0) == game.id_of(dummy):
		_advance()


func _start_room() -> Vector2i:
	return game.world.start_rooms()[0]


## The dummy turns up a few steps away, facing you.
func _bring_dummy() -> void:
	if dummy == null:
		return
	var me: Node = game.local_agent
	dummy.room = me.room
	dummy.vent = -1
	dummy.protect_time = 0.0
	# Towards the middle of the room (or ahead, if you're in the middle already).
	var to: Vector2 = World.ROOM.get_center() - me.position
	to = to.normalized() if to.length() > 100.0 else Vector2.from_angle(me.facing)
	dummy.position = (me.position + to * 160.0).clamp(World.ROOM.position + Vector2(60, 60),
			World.ROOM.end - Vector2(60, 60))
	dummy._target = dummy.position
	dummy.facing = (me.position - dummy.position).angle()
	dummy.forget_updates()
	game.view.add_effect("PUFF", dummy.room, dummy.position)


func _advance() -> void:
	step = mini(step + 1, STEPS.size() - 1)
	Sound.play("stamp", -8.0)
	_show_step()


func _build_card() -> void:
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Style.PAPER, 0.96)
	sb.border_color = Style.PAPER_DARK
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 8
	sb.set_content_margin_all(14)
	_card.add_theme_stylebox_override("panel", sb)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var box := VBoxContainer.new()
	_card.add_child(box)
	_title = Label.new()
	_title.add_theme_font_override("font", Style.mono_bold())
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", Style.RED_INK)
	box.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.custom_minimum_size = Vector2(620, 0)
	_text.add_theme_font_override("font", Style.typewriter())
	_text.add_theme_font_size_override("font_size", 19)
	_text.add_theme_color_override("font_color", Style.INK)
	box.add_child(_text)


func _show_step() -> void:
	var s: Array = STEPS[step]
	_title.text = "TRAINING  ·  %d/%d  ·  %s" % [mini(step + 1, STEPS.size() - 1), STEPS.size() - 1, s[0]]
	_text.text = s[1]
	_card.visible = not game.over or step == STEPS.size() - 1
	_card.reset_size()
	var area := Ui.view_size(game)
	_card.position = Vector2((area.x - _card.size.x) / 2.0, 112)
