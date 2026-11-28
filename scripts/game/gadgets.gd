extends RefCounted
## The gadgets you use when you choose (World.ACTIVE_GADGETS), on this device:
## - the SMOKE / PLANT BUG button, and asking the host to use one;
## - your bug: which room it's in, who it can hear there (shown on your
##   map), and a word in your ear when a rival walks in;
## - the secure room's doors: barred to you without the KEYCARD.
## The host's referee decides; the event presenter shows what happened.

const World = preload("res://scripts/core/world.gd")
const Agent = preload("res://scripts/game/agent.gd")

var game: Node
## The room your bug is in, or (-1, -1).
var bug_room := Vector2i(-1, -1)
var _heard := {}   # agents the bug heard last check
var _lock_said := -10.0


func _init(p_game: Node) -> void:
	game = p_game


## The gadget the button would use now ("" if you've none).
func ready_gadget() -> String:
	var held: Array = game.inventories[game.my_id]["gadgets"]
	for g in World.ACTIVE_GADGETS:
		if held.has(g):
			return g
	return ""


## The button was pressed: use it (the host decides).
func use() -> void:
	var g := ready_gadget()
	var me: Agent = game.local_agent
	if g == "" or game.over or me.out or me.ko_time > 0.0 or me.vent >= 0:
		return
	if game.multiplayer.is_server():
		game.referee.handle_gadget(game.my_id, g)
	else:
		me.request_gadget.rpc_id(1, g)


## Your bug's planted in `room`.
func planted(room: Vector2i) -> void:
	bug_room = room
	_heard.clear()
	game.hud.set_bug(room, [])


## You walked into the secure room's door without the KEYCARD.
func on_door_locked() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _lock_said > 3.0:
		_lock_said = now
		Sound.play("locked", -6.0)
		game.hud.toast("Locked. The %s needs the KEYCARD."
				% game.world.rooms[game.world.secure_room]["name"], Color("ffd23f"), 2.0)


func tick() -> void:
	var me: Agent = game.local_agent
	game.view.has_keycard = game.watched.has_keycard
	var g := ready_gadget()
	game.hud.set_gadget(g, g != "" and not game.over and not me.out and me.ko_time <= 0.0 and me.vent < 0)
	if bug_room.x < 0:
		return
	# Who the bug hears (smoke doesn't muffle a bug).
	var marks := []
	var now := {}
	for a: Agent in game.agents:
		if a == me or a.out or a.vent >= 0 or a.room != bug_room:
			continue
		marks.append(a.accent)
		now[a] = true
		if not _heard.has(a) and me.room != bug_room:
			game.hud.toast("Your bug hears %s in the %s." % [a.display_name, game.world.rooms[bug_room]["name"]],
					Color("5dff8a"), 2.5)
	_heard = now
	game.hud.set_bug(bug_room, marks)
