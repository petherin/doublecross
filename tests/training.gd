extends SceneTree
## Headless regression for SOLO TRAINING, the guided first mission: each
## step moves on once it's done (walk to the glowing furniture, search, set
## a trap, take out the dummy, taunt, find the CASH and KEYCARD next door,
## get the MICROFILM from the secure room, walk out), the dummy never moves,
## and practice doesn't go on your record.
##   godot --headless --fixed-fps 60 -s res://tests/training.gd

const World = preload("res://scripts/core/world.gd")

var g: Node
var t: Node
var _f := 0
var _failures := 0
var _dummy_at := Vector2.ZERO
var _was_trained := false


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_was_trained = root.get_node("Settings").trained
		g = load("res://scripts/game/game.gd").new()
		root.add_child(g)
		var tutorial: Script = load("res://scripts/game/tutorial.gd")
		g.setup(tutorial.SEED, 1, [1], "easy", 10, {1: "ROOKIE"}, 1)
		t = tutorial.new(g)
		g.add_child(t)
		return false
	var me: Node = g.local_agent
	if _f == 3:
		_check(t.step == 0 and t.dummy != null, "training starts, with a dummy")
		me.frozen = false
		var room: Vector2i = me.room
		var r: Rect2 = g.world.furniture(room)[t._passport]["rect"]
		me.position = Vector2(r.get_center().x, r.end.y + 30.0)
		_dummy_at = t.dummy.position
	if _f == 6:
		_check(t.step == 1, "walk to the glowing furniture: done")
		g.referee.handle_search(1, me.room, t._passport)
	if _f == 9:
		_check(t.step == 2, "search it: done")
		g.referee.handle_trap(1, {"kind": "SPRING", "key": _empty(me.room)})
	if _f == 12:
		_check(t.step == 3 and t.dummy.room == me.room, "set a trap: done, and the dummy turns up")
		g.inventories[g.id_of(t.dummy)]["hp"] = 1
		g.referee.handle_hit(1, g.id_of(t.dummy), "melee")
	if _f == 15:
		_check(t.step == 4, "take out the dummy: done")
		g.taunt(1)
	if _f == 18:
		_check(t.step == 5, "taunt: done")
		for item in ["CASH", World.KEYCARD]:
			_search_for(item)
	if _f == 21:
		_check(t.step == 6, "the CASH and the KEYCARD: done")
		_search_for("MICROFILM")
	if _f == 24:
		_check(t.step == 7, "the MICROFILM, from the secure room: done")
		g.referee.handle_escape(1)
	if _f == 27:
		_check(t.step == 8 and root.get_node("Settings").trained, "out of the exit: training complete")
		_check(g.new_commendations.is_empty() and g.presenter.skip_record, "and it's not on your record")
		root.get_node("Settings").trained = _was_trained
		root.get_node("Settings").save()
		print("training: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		g.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


func _search_for(item: String) -> void:
	for k in g.contents:
		if g.contents[k] == item:
			var p: PackedStringArray = k.split(",")
			g.referee.handle_search(1, Vector2i(int(p[0]), int(p[1])), int(p[2]))
			return
	_check(false, "%s is somewhere to find" % item)


func _empty(room: Vector2i) -> String:
	for i in g.world.furniture(room).size():
		var k: String = World.furniture_key(room, i)
		if not g.contents.has(k) and not g.world.is_kennel(room, i):
			return k
	return ""


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
