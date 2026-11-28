extends SceneTree
## Network regression for the host dropping out: a host and two joiners (three
## processes on this machine) start a match with a bot in the last seat; part
## way in, the host's process is killed (--mode=crash) or leaves on purpose
## (--mode=leave). One joiner must take over as host and run the bot; the
## other must reconnect to it, keep its own agent and see the bot moving; the
## old host's agent is held for it (crash) or out of the mission (leave).
##   godot --headless -s res://tests/handover_match.gd -- --role=host --mode=crash &
##   godot --headless -s res://tests/handover_match.gd -- --role=join1 &
##   godot --headless -s res://tests/handover_match.gd -- --role=join2

const TIMEOUT := 150.0
const HOST_GOES_AT := 15.0   # seconds into the match

var _role := ""
var _mode := "crash"
var _main: Node
var _t := 0.0
var _dialled := false
var _started := false
var _game_t := 0.0
var _lost := false
var _done_at := -1.0
var _verdict := ""
var _bot_at := Vector2.INF
var _left_at := -1.0


func _process(delta: float) -> bool:
	if _main == null:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--role="):
				_role = a.get_slice("=", 1)
			elif a.begins_with("--mode="):
				_mode = a.get_slice("=", 1)
		var settings := root.get_node("Settings")
		settings.host_bots = true
		settings.bot_level = "easy"
		settings.player_name = _role.to_upper()
		_main = load("res://scenes/main.tscn").instantiate()
		root.add_child(_main)
		return false
	_t += delta
	if _t > TIMEOUT:
		return _finish("FAIL: %s timed out (lost contact: %s)" % [_role, _lost])
	var net := root.get_node("Net")
	if not _dialled and _t > {"host": 1.0, "join1": 3.0, "join2": 4.5}[_role]:
		_dialled = true
		if _role == "host":
			_main._menu._on_host()
		else:
			net.join("127.0.0.1")
	if _role == "host" and not _started and _main._names.size() >= 3:
		_started = true
		_main._start_match()
	if _role == "host" and _started and _main._game == null:
		if _t > _left_at + 2.0 and _left_at > 0.0:
			quit(0)
			return true
		_left_at = _t if _left_at < 0.0 else _left_at
		return false
	var g: Node = _main._game
	if g == null or g.agents.is_empty():
		return false
	_game_t += delta
	if _role == "host":
		if _game_t > HOST_GOES_AT:
			print("handover host: going (%s)" % _mode)
			if _mode == "leave":
				_main._leave()   # (back to the menu; the app carries on for a moment)
			else:
				OS.kill(OS.get_process_id())
		return false
	var verdict := _judge(g, net)
	return _finish(verdict) if verdict != "" else false


func _judge(g: Node, net: Node) -> String:
	if net.reconnecting or net.is_hosting:
		_lost = true   # (a joiner that's hosting has taken over)
	if not _lost:
		return ""
	return _judge_new_host(g) if net.is_hosting else _judge_rejoined(g, net)


## The new host: runs the bot and takes the other joiner back.
func _judge_new_host(g: Node) -> String:
	if g.bots.size() != 1 or not g.bots.has(g.FIRST_BOT_ID):
		return ""
	if g.player_of_peer.size() >= 2 and _verdict == "":
		if _mode == "leave" and not g.eliminated.has(1):
			return "FAIL: the old host left, but its agent isn't out"
		if _mode != "leave" and not g.away.has(1):
			return "FAIL: the old host's agent isn't being held for it"
		_verdict = "handover %s: ok (took over as host, runs the bot, the other joiner's back)" % _role
		_done_at = _t
	if _verdict == "":
		return ""
	# Give the other joiner time to see things moving, then go.
	return _verdict if g.player_of_peer.size() < 2 or _t - _done_at > 20.0 else ""


## The other joiner: back in, as its own agent, with the bot moving.
func _judge_rejoined(g: Node, net: Node) -> String:
	if net.reconnecting or g.local_agent.frozen or g.local_agent.get_multiplayer_authority() != multiplayer_id():
		return ""
	var old_host: Node = g.agent_of(1)
	var bot: Node = g.agent_of(g.FIRST_BOT_ID)
	if _bot_at == Vector2.INF:
		_bot_at = bot.position
		_done_at = _t
		print("%s: reconnected to the new host" % _role)
	var held: bool = old_host.out if _mode == "leave" else (old_host.away or old_host.out)
	if not held:
		return ""
	if bot.position.distance_to(_bot_at) > 40.0:
		return "handover %s: ok (back with the new host, the bot's moving)" % _role
	if _t - _done_at > 40.0:
		return "FAIL: %s is back, but the bot isn't moving" % _role
	return ""


func multiplayer_id() -> int:
	return root.multiplayer.get_unique_id()


func _finish(msg: String) -> bool:
	print(msg)
	root.get_node("Net").end_session("")
	quit(0 if msg.contains(": ok") else 1)
	return true
