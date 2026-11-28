extends Node
## Keeps a Wi-Fi match going when the host's device drops out or leaves.
##
## The host shares, every couple of seconds, who'd take over and in what
## order (the joiners in seat order, with their addresses) and a copy of the
## referee's private state (its dice, Nacho's timers, bombs in the air). When
## the host goes, Net works through that rota on every device; the device
## whose turn it is takes charge here: it referees from the latest copy, runs
## the bots, and holds the others' agents while they reconnect to it (as if
## they'd dropped out, see Game.take_back). A host left with nobody stands
## down, in case it was its own Wi-Fi that failed.

const World = preload("res://scripts/core/world.gd")

## Seconds between sharing the takeover order and the referee's state.
const SHARE_EVERY := 2.0
## A host alone this long (everyone else dropped out): it's probably us.
## Long enough for a joiner's Wi-Fi blip to come back and rejoin as usual.
const ALONE_GRACE := 20.0
## A new host waits this long for the others before wondering the same.
const NEW_HOST_GRACE := 24.0

var game: Node
## The player whose device is the host.
var host_pid := 1
## The host's latest copy of the referee's state.
var backup := {}
var _share := 0.0
var _alone := 0.0
var _took_charge := -100.0
var _stood_down := false
var _clock := 0.0


func _init(p_game: Node) -> void:
	game = p_game
	name = "Handover"


func _ready() -> void:
	Net.my_player = game.my_id
	Net.promoted.connect(_take_charge)


func _process(delta: float) -> void:
	_clock += delta
	Net.migratable = not game.over
	if not Net.in_session or not Net.is_hosting or game.over:
		return
	_share -= delta
	if _share <= 0.0:
		_share = SHARE_EVERY
		_send()
	_watch_alone(delta)


## Host: who'd take over (connected players, in seat order, those still in
## the mission first), and the referee's state.
func _send() -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var active := []
	var out := []
	for a in game.agents:
		var pid: int = game.id_of(a)
		var peer := _peer_of(pid)
		if peer <= 1 or enet.get_peer(peer) == null:
			continue
		var entry := [pid, enet.get_peer(peer).get_remote_address()]
		(out if a.out else active).append(entry)
	Net.lineup = active + out
	_update.rpc(game.my_id, Net.lineup, game.referee.snapshot())


@rpc("authority", "call_remote", "reliable")
func _update(host: int, lineup: Array, referee_state: Dictionary) -> void:
	if host != host_pid and game.agent_of(host):
		game.hud.toast("%s's device is running the mission now." % game.agent_of(host).display_name,
				Color("5dff8a"), 3.0)
	host_pid = host
	Net.lineup = lineup
	backup = referee_state


## Host: if everyone else has dropped out at once, it's likely this device
## that's lost the Wi-Fi: stand down and find the others (once; after that,
## carry on alone).
func _watch_alone(delta: float) -> void:
	var alone: bool = multiplayer.get_peers().is_empty() and not game.away.is_empty()
	_alone = _alone + delta if alone else 0.0
	if not alone:
		_stood_down = false
		return
	var grace := NEW_HOST_GRACE if _clock - _took_charge < 30.0 else ALONE_GRACE
	if _alone > grace and not _stood_down:
		_stand_down()


func _stand_down() -> void:
	_stood_down = true
	_alone = 0.0
	for bid in game.bots:
		game.bots[bid].queue_free()
		game.agent_of(bid).is_local = false
	game.bots.clear()
	game.player_of_peer.clear()
	game.away.clear()
	Net.stand_down()


## The host's gone and it's this device's turn: take charge of the match.
func _take_charge(host_left: bool) -> void:
	var old_host := host_pid
	host_pid = game.my_id
	_took_charge = _clock
	var me: Node = game.local_agent
	me.set_multiplayer_authority(1)
	game.player_of_peer = {1: game.my_id}
	if not backup.is_empty():
		game.referee.restore(backup)
	for a in game.agents:
		var id: int = game.id_of(a)
		if _is_bot(id):
			a.set_multiplayer_authority(1)
			a.is_local = true
			a.forget_updates()
			if not game.bots.has(id):
				game._add_bot(id, game.bot_level, game.bot_personality(game.world.seed_value, id))
		elif id != game.my_id and not game.eliminated.has(id):
			game.referee.set_away(id)
	if host_left and old_host != game.my_id:
		game.referee.eliminate(old_host, "left")
	# Back in action.
	game._lost_contact = false
	game.hud.show_signal_lost(-1.0)
	me.frozen = game.over or me.out
	game.broadcast({"type": "handover", "pid": game.my_id})


func _is_bot(id: int) -> bool:
	return game.bots.has(id) or (id >= game.FIRST_BOT_ID and id < game.FIRST_BOT_ID + World.MAX_PLAYERS)


func _peer_of(pid: int) -> int:
	for peer in game.player_of_peer:
		if game.player_of_peer[peer] == pid:
			return peer
	return 0
