extends SceneTree
## Headless regression for unreliable connections, in one process:
## - another device's agent glides at a steady speed even when one update in
##   nine goes missing and the rest arrive a frame or two late, and jumps
##   (rather than glides) through a door;
## - a player whose device drops out is held: drawn faded, can't be hurt or
##   targeted, and their clock stops;
## - when they're back (as a new peer) they get their agent back, and their
##   requests count as theirs;
## - if they're not back in time they're out, and so is anyone who leaves on
##   purpose, straight away.
##   godot --headless --fixed-fps 60 -s res://tests/rejoin.gd

const World = preload("res://scripts/core/world.gd")
const Agent = preload("res://scripts/game/agent.gd")
const SPEED := 120.0   # floor units a second

var g: Node
var _f := 0
var _failures := 0
var _queue: Array = []   # [frame to arrive, sender time, position]
var _sent := 0
var _last_x := INF
var _steps: Array = []
var _held_clock := 0.0
var _mine_clock := 0.0


func _process(_d: float) -> bool:
	if g == null:
		g = load("res://scripts/game/game.gd").new()
		root.add_child(g)
		g.setup(7, 1, [1, 5, 6], "", 6, {1: "ME", 5: "RIVAL", 6: "THIRD"})
		return false
	_f += 1
	var me: Node = g.local_agent
	var rival: Node = g.agent_of(5)
	var c := World.ROOM.get_center()
	if _f == 2:
		for a in g.agents:
			a.frozen = false
			a.protect_time = 0.0
		var start: Vector2i = g.world.start_rooms()[0]
		me.room = start
		rival.room = start
		g.agent_of(6).room = g.world.start_rooms()[1]
		me.position = c + Vector2(0, 200)
	# 1. Updates from the rival's "device", 20 a second, on a bad line.
	if _f >= 2 and _f < 182:
		if _f % 3 == 2:
			var ts: float = Agent.net_clock() + 100.0   # (its clock reads differently)
			var pos := c + Vector2(-300.0 + SPEED * _sent / 20.0, 0)
			if _sent % 9 != 4:
				_queue.append([_f + (_sent * 7) % 3, ts, pos])
			_sent += 1
		while not _queue.is_empty() and _queue[0][0] <= _f:
			var u: Array = _queue.pop_front()
			rival.net_state(rival.room, u[2], 0.0, 1, false, -1, u[1])
		if _f > 40:
			_steps.append(rival.position.x - _last_x)
		_last_x = rival.position.x
	if _f == 182:
		var lo: float = _steps.min()
		var hi: float = _steps.max()
		var want := SPEED / 60.0
		_check(lo > want * 0.6 and hi < want * 1.4,
				"a steady glide despite lost and late updates (%.2f-%.2f a frame, want %.2f)" % [lo, hi, want])
		var through := World.entry_point(World.Dir.UP, 26.0)
		rival.net_state(rival.room + Vector2i(0, -1), through, 0.0, 1, false, -1, Agent.net_clock() + 100.0)
		_check(rival.position == through, "through a door, it jumps to the far side")
		rival.net_state(rival.room - Vector2i(0, -1), c + Vector2(60, 200), 0.0, 0, false, -1,
				Agent.net_clock() + 100.1)
		rival.forget_updates()
		rival.position = c + Vector2(60, 200)
		rival._target = rival.position
	# 2. The rival's device drops out.
	if _f == 190:
		g._on_peer_left(5)
		_check(g.away.has(5) and rival.away, "a dropped player is held for a while")
		_check(not g.eliminated.has(5), "and not put out")
		_check(g.rival_near(me, 1.0e9) != rival, "nobody goes for an agent whose device dropped out")
		_held_clock = g.clocks[5]
		_mine_clock = g.clocks[1]
		g.inventories[5]["hp"] = g.MAX_HP
		g.referee.handle_hit(1, 5, "melee")
		g.referee._blast(1, rival.room, rival.position)
		_check(g.inventories[5]["hp"] == g.MAX_HP, "and they can't be hurt")
	if _f == 250:
		_check(absf(g.clocks[5] - _held_clock) < 0.001, "their clock stops")
		_check(g.clocks[1] < _mine_clock - 0.5, "(while everyone else's runs)")
		# 3. Back, as a new peer.
		g.take_back(5, 77)
		_check(not g.away.has(5) and not rival.away, "back in: no longer held")
		_check(rival.get_multiplayer_authority() == 77, "their agent's moved by their new connection")
		_check(g.player_of_peer.get(77) == 5 and not g.player_of_peer.has(5), "and what it asks counts as theirs")
		# 4. Gone again, and this time not back in time.
		g._on_peer_left(77)
		_check(g.away.has(5), "dropped out again")
		g.away[5] = 0.25
	if _f == 280:
		_check(g.eliminated.has(5) and rival.out, "not back in time: out of the match")
		# 5. Leaving on purpose is leaving.
		root.get_node("Net")._leaving[6] = true
		g._on_peer_left(6)
		_check(g.eliminated.has(6) and not g.away.has(6), "leaving on purpose: out straight away")
		_check(g.over and g.result["winner"] == 1, "(and the last agent standing wins)")
		root.get_node("Net")._leaving.clear()
		print("rejoin: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		g.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
