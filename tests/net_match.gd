extends SceneTree
## Network regression: a real host and joiner, as two processes on this
## machine, start a match with bots in the two empty seats. The host must run
## the bots; the joiner must see them as remote agents that move.
##   godot --headless -s res://tests/net_match.gd -- --role=host &
##   godot --headless -s res://tests/net_match.gd -- --role=join
##
## --rough: the joiner dials through tests/udp_proxy.py (on --port), which
## loses and delays packets and then goes silent for a while, like a phone's
## Wi-Fi dropping out. The match must carry on: the host holds the joiner's
## agent (clock stopped) until the joiner gets back through, and the joiner
## comes back as the same agent, with the same kit, and is seen moving again.
## Other agents mustn't jump about on the way.
##   python3 tests/udp_proxy.py --blackout 20:14 &
##   godot --headless -s res://tests/net_match.gd -- --role=host --rough &
##   godot --headless -s res://tests/net_match.gd -- --role=join --rough --port=47820

const TIMEOUT := 90.0
const ROUGH_TIMEOUT := 120.0
## A remote agent moving further than this in one frame (without going
## through a door or a vent) has visibly jumped.
const JUMP := 60.0

var _role := ""
var _main: Node
var _t := 0.0
var _dialled := false
var _started := false
var _game_t := 0.0
var _first := {}      # bot agent -> its position when first seen
var _port := 47810
var _rough := false
# --rough, joiner:
var _before := {}     # our clock and kit when contact was lost
var _back_t := -1.0   # when we were welcomed back
var _new_peer := 0
var _drive_t := 0.0
# --rough, host:
var _held := {}       # the joiner's clock and position when they dropped out
var _back_pos := Vector2.INF
var _verdict := ""
var _verdict_t := 0.0
# Remote agents: where each was last frame, and the biggest jump seen.
var _last := {}
var _worst := 0.0
var _worst_what := ""


## Rough, joiner: nobody's at the controls, so push the stick round in a
## slow circle (just before the agents move, after the game reads the
## real, idle, stick).
func _physics_process(delta: float) -> bool:
	if _rough and _role == "join" and _main and _main._game and _main._game.local_agent:
		var me: Node = _main._game.local_agent
		if not me.frozen:
			_drive_t += delta
			me.move_input = Vector2.from_angle(_drive_t * 1.2)
	return false


func _process(delta: float) -> bool:
	if _main == null:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--role="):
				_role = a.get_slice("=", 1)
			elif a.begins_with("--port="):
				_port = int(a.get_slice("=", 1))
			elif a == "--rough":
				_rough = true
		var settings := root.get_node("Settings")
		settings.host_bots = true
		# (Easy bots in the rough test, so it's not all over before the drop.)
		settings.bot_level = "easy" if _rough else "hard"
		settings.player_name = _role.to_upper()
		_main = load("res://scenes/main.tscn").instantiate()
		root.add_child(_main)
		return false
	_t += delta
	if _t > (ROUGH_TIMEOUT if _rough else TIMEOUT):
		return _finish("FAIL: %s timed out (game started: %s)" % [_role, _main._game != null])
	if not _dialled and _t > (1.0 if _role == "host" else 3.0):
		_dialled = true
		if _role == "host":
			_main._menu._on_host()
		else:
			root.get_node("Net").join("127.0.0.1", _port)
	if _role == "host" and not _started and _main._names.size() >= 2:
		_started = true
		_main._start_match()
	var g: Node = _main._game
	if g == null or g.agents.is_empty():
		return false
	var verdict := _judge(g, delta) if not _rough else (_judge_host(g) if _role == "host" else _judge_join(g))
	return _finish(verdict) if verdict != "" else false


## "" while the match is still being watched, otherwise the result line.
func _judge(g: Node, delta: float) -> String:
	var bots: Array = g.agents.filter(func(a): return a.display_name.ends_with(" BOT)"))
	if bots.size() != 2:
		return "FAIL: %s sees %d bots, wanted 2" % [_role, bots.size()]
	if _role == "host" and g.bots.size() != 2:
		return "FAIL: the host isn't running the bots"
	if _role == "join" and (not g.bots.is_empty() or bots.any(func(a): return a.is_local)):
		return "FAIL: the joiner is running bots itself"
	_game_t += delta
	for a in bots:
		if not _first.has(a):
			_first[a] = a.position
	if _role == "host":
		return "net_match host: ok" if _game_t > 30.0 else ""
	for a in bots:
		var moved: float = a.position.distance_to(_first[a])
		if moved > 40.0:
			return "net_match join: ok (a bot moved %.0f units on this device)" % moved
	return ""

## Rough, host: the joiner drops out (held: clock stopped) and comes back as
## a new peer, gets their agent back, and is seen moving again.
func _judge_host(g: Node) -> String:
	_watch_jumps(g)
	var pid := 0
	for id in _main._names:
		if id != 1:
			pid = id
	if pid == 0 or g.agent_of(pid) == null:
		return ""
	var a: Node = g.agent_of(pid)
	if _verdict != "":
		# Wait for the joiner to finish (and leave) before closing the match.
		var gone: bool = not g.player_of_peer.values().has(pid)
		return _verdict if gone or _t - _verdict_t > 15.0 else ""
	if g.eliminated.has(pid):
		return "FAIL: the joiner was put out of the match"
	if g.away.has(pid) and _held.is_empty():
		_held = {"clock": g.clocks[pid], "pos": a.position}
		print("host: the joiner dropped out (%.0fs into the test)" % _t)
	if not _held.is_empty() and g.away.has(pid) and absf(g.clocks[pid] - _held["clock"]) > 0.01:
		return "FAIL: the joiner's clock ran while they were away"
	if _held.is_empty() or g.away.has(pid):
		return ""
	if _back_pos == Vector2.INF:
		if a.get_multiplayer_authority() == pid:
			return "FAIL: the joiner's agent didn't pass to their new connection"
		_back_pos = a.position
		print("host: the joiner is back (%.0fs), now peer %d" % [_t, a.get_multiplayer_authority()])
	if a.position.distance_to(_back_pos) > 40.0:
		_verdict = "net_match host: ok (held the joiner's agent, clock stopped, and got them back; worst jump %.0f)" \
				% _worst
		_verdict_t = _t
		if _worst > JUMP:
			_verdict = "FAIL: a remote agent jumped %.0f units in a frame (%s)" % [_worst, _worst_what]
	return ""


## Rough, joiner: loses contact, dials back in, and is still the same agent
## with the same clock and kit, moving again.
func _judge_join(g: Node) -> String:
	_watch_jumps(g)
	var net := root.get_node("Net")
	var me: Node = g.local_agent
	if net.reconnecting and _before.is_empty():
		_before = {"clock": g.clocks[g.my_id], "kit": g.inventories[g.my_id].duplicate(true), "id": g.my_id}
		print("join: lost contact (%.0fs into the test)" % _t)
	if _before.is_empty() or net.reconnecting:
		return ""
	if _back_t < 0.0:
		if me.frozen or me.get_multiplayer_authority() != root.multiplayer.get_unique_id():
			return ""   # through, but not welcomed back yet
		_back_t = _t
		_new_peer = root.multiplayer.get_unique_id()
		print("join: back in as peer %d (%.0fs)" % [_new_peer, _t])
		if g.my_id != _before["id"] or g.agent_of(g.my_id) != me or me.out:
			return "FAIL: the joiner didn't get its own agent back"
		var kit: Dictionary = g.inventories[g.my_id]
		if kit["items"] != _before["kit"]["items"] or kit["bombs"] != _before["kit"]["bombs"]:
			return "FAIL: the joiner's kit changed while it was away: %s -> %s" % [_before["kit"], kit]
		if g.clocks[g.my_id] < _before["clock"] - 3.0:
			return "FAIL: the joiner's clock ran on while it was away (%.0f -> %.0f)" \
					% [_before["clock"], g.clocks[g.my_id]]
	if _t - _back_t < 4.0:
		return ""
	if _worst > JUMP:
		return "FAIL: a remote agent jumped %.0f units in a frame (%s)" % [_worst, _worst_what]
	return "net_match join: ok (dropped out, got back in as the same agent; worst jump %.0f)" % _worst


## The biggest jump any other device's agent makes in one frame, not
## counting doors, vents, being taken out (and waking up at the start) or
## dropping out and getting back in: for a second after any of those.
func _watch_jumps(g: Node) -> void:
	# Everyone else carried on while we were cut off: once back in, they
	# rightly jump to where they are now.
	if _role == "join" and not _before.is_empty() and (_back_t < 0.0 or _t - _back_t < 1.0):
		_last.clear()
		return
	for a in g.agents:
		if a.is_local:
			continue
		var key := [a.room, a.vent, a.away, a.out, a.ko_time > 0.0]
		if not _last.has(a) or _last[a][0] != key:
			_last[a] = [key, a.position, _t]
			continue
		var jump: float = a.position.distance_to(_last[a][1])
		if _t - _last[a][2] > 1.0 and jump > _worst:
			_worst = jump
			_worst_what = "%s at %.1fs, %s -> %s" % [a.display_name, _t, _last[a][1], a.position]
		_last[a][1] = a.position


func _finish(msg: String) -> bool:
	print(msg)
	root.get_node("Net").end_session("")
	quit(0 if msg.contains(": ok") else 1)
	return true
