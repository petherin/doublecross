extends Node
## Networking: hosting/joining a 2-4 player game over the local network,
## plus LAN discovery so nobody has to type IP addresses.
##
## Discovery works two ways, because many Android phones silently drop
## broadcast packets:
## - the host broadcasts "DBLX1|codename|version" every few seconds, and
## - joiners scan: they send a probe to every address on their subnet and a
##   host answers each probe directly (unicast), which phones always receive.
##
## If a joiner's Wi-Fi drops mid-match it keeps dialling the host; the host
## holds that player's agent for REJOIN_TIME seconds (see Game). Leaving on
## purpose says goodbye first, so nobody waits for you.
##
## If it's the host that drops out (or leaves), the match carries on: every
## device works through the same rota (the old host for a moment, then each
## device in the takeover order the host shared, see Handover), and when the
## rota reaches a device, that device becomes the host. A host left with
## nobody stands down and does the same, so if it was its own Wi-Fi that
## failed, it comes back as an ordinary player.

signal opponent_joined(peer_id: int)
## A peer left the lobby before the match started.
signal opponent_left(peer_id: int)
signal joined_host
signal join_failed
signal session_ended(reason: String)
signal hosts_changed
## Mid-match the host stopped answering: this device is dialling it again.
signal connection_lost
## Through to the host again after a drop (the game then asks to rejoin).
signal reconnected
## The host dropped out (or left, `host_left`) and this device has taken over.
signal promoted(host_left: bool)

const GAME_PORT := 47810
## Players per match, host included.
const MAX_PLAYERS := 4
const DISCOVERY_PORT := 47811
const PROBE_PORT := 47812
const PROBE := "DBLX1?"
## Seconds between automatic subnet scans while idle on the multiplayer menu.
const SCAN_INTERVAL := 10.0
## Minimum gap between scans, including manual refreshes.
const MIN_SCAN_GAP := 2.0
## Seconds between host announcements.
const BROADCAST_INTERVAL := 3.0
const MAGIC := "DBLX1"
const HOST_TIMEOUT := 25.0
## Seconds a dropped player has to get back into the match.
const REJOIN_TIME := 60.0
## Seconds spent on each device in the rota before moving on to the next.
const TAKEOVER_STEP := 8.0
## Seconds to keep trying before giving up on the match altogether.
const GIVE_UP := 90.0
## A peer that's gone silent is given up on after between these (ms), so a
## drop is noticed in seconds rather than half a minute.
const PEER_TIMEOUT_MIN := 4000
const PEER_TIMEOUT_MAX := 10000
## Seconds between attempts to get back through to the host.
const REDIAL_INTERVAL := 3.0

## This build's version ("0.27" on released builds, "dev" from the editor).
## Both devices must run the same version to play together.
var version: String = str(ProjectSettings.get_setting("application/config/version", "dev"))
## True once a two-player match has started (before that, a host keeps its
## lobby open if a joiner is turned away).
var in_game := false

var is_hosting := false
var in_session := false
## Joiner: who it dialled, to dial again after a drop.
var host_ip := ""
var host_port := GAME_PORT
## Joiner: true while trying to get back through to the host.
var reconnecting := false
## Who takes over if the host goes: [[player id, address], ...] in order
## (shared by the host, see Handover).
var lineup: Array = []
## This device's player id in the match (to find itself in the lineup).
var my_player := 0
## Set by the game: whether a lost host should be replaced (not once the
## match is over).
var migratable := false
## ip -> { "name": String, "version": String, "seen": float }
var discovered := {}

var _broadcaster: PacketPeerUDP
var _responder: PacketPeerUDP
var _listener: PacketPeerUDP
var _broadcast_timer := 0.0
var _scan_timer := 0.0
var _last_scan_clock := -MIN_SCAN_GAP
var _clock := 0.0
var _lost_at := 0.0
var _redial := 0.0
var _host_closed := false
var _host_left := false
var _dialing := ""
## Connections closed after a goodbye: [peer, when to close], kept open a
## moment so the goodbye isn't lost with the disconnect.
var _closing: Array = []
## Host: peers that said goodbye before going (they left on purpose).
var _leaving := {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_lost)


func host() -> Error:
	end_session("")
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_hosting = true
	in_session = true
	_start_broadcasting()
	return OK


func join(ip: String, port := GAME_PORT) -> Error:
	end_session("")
	host_ip = ip
	host_port = port
	var err := _dial()
	if err != OK:
		return err
	in_session = true
	return OK


func _dial(ip := "") -> Error:
	_dialing = ip if ip != "" else host_ip
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(_dialing, host_port)
	if err != OK:
		return err
	peer.get_peer(1).set_timeout(32, PEER_TIMEOUT_MIN, PEER_TIMEOUT_MAX)
	multiplayer.multiplayer_peer = peer
	return OK


## Seconds left to get back in touch after a drop.
func rejoin_seconds_left() -> float:
	return maxf(0.0, GIVE_UP - (_clock - _lost_at)) if reconnecting else 0.0


## The host has nobody left: it's probably this device that's cut off. It
## stops hosting and works through the rota like everyone else.
func stand_down() -> void:
	if not is_hosting:
		return
	stop_broadcasting()
	multiplayer.multiplayer_peer.close()
	is_hosting = false
	_start_search()


## Host: whether peer `id` said goodbye before it went (rather than dropping).
func left_on_purpose(id: int) -> bool:
	return _leaving.has(id)


func stop_broadcasting() -> void:
	_broadcast_timer = 0.0
	if _broadcaster:
		_broadcaster.close()
		_broadcaster = null
	if _responder:
		_responder.close()
		_responder = null


## Tears down the current connection. A non-empty reason is reported to the UI.
func end_session(reason: String) -> void:
	stop_broadcasting()
	var said_bye := _say_goodbye()
	var was_in_session := in_session
	reconnecting = false
	_host_closed = false
	_host_left = false
	_leaving.clear()
	lineup.clear()
	migratable = false
	in_game = false
	is_hosting = false
	in_session = false
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		if said_bye:
			_closing.append([multiplayer.multiplayer_peer, _clock + 0.5])
		else:
			multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if was_in_session and reason != "":
		session_ended.emit(reason)


func start_listening() -> void:
	if _listener:
		return
	_listener = PacketPeerUDP.new()
	if _listener.bind(DISCOVERY_PORT) != OK:
		# Port busy (e.g. a second copy on this computer): any port will do
		# for scanning, since hosts answer probes directly.
		_listener = PacketPeerUDP.new()
		if _listener.bind(0) != OK:
			_listener = null
	scan()


func stop_listening() -> void:
	if _listener:
		_listener.close()
		_listener = null
	_scan_timer = 0.0
	_last_scan_clock = -MIN_SCAN_GAP
	var had_hosts := not discovered.is_empty()
	discovered.clear()
	if had_hosts:
		hosts_changed.emit()


## Probes every address on this device's local subnet(s) for a host.
func scan() -> void:
	if _listener == null:
		return
	# FIND HOST can request an immediate scan, but repeated clicks must not
	# turn into a burst of hundreds of UDP probes.
	if _clock - _last_scan_clock < MIN_SCAN_GAP:
		return
	_last_scan_clock = _clock
	_scan_timer = SCAN_INTERVAL
	var probe := PROBE.to_utf8_buffer()
	var mine := IP.get_local_addresses()
	for addr: String in _lan_addresses():
		var prefix := addr.substr(0, addr.rfind(".") + 1)
		for i in range(1, 255):
			var target: String = prefix + str(i)
			if target in mine:
				continue
			_listener.set_dest_address(target, PROBE_PORT)
			_listener.put_packet(probe)


## This device's private IPv4 addresses (home/office Wi-Fi ranges).
func _lan_addresses() -> Array:
	var out := []
	for addr in IP.get_local_addresses():
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			out.append(addr)
	return out


## Best guess at this device's LAN address, shown on the host screen
## so the other player can type it in if auto-discovery is blocked.
func local_ip() -> String:
	var best := ""
	for addr in IP.get_local_addresses():
		if addr.contains(":") or addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
		best = addr
	return best if best != "" else "unknown"


func _process(delta: float) -> void:
	_clock += delta
	while not _closing.is_empty() and _closing[0][1] <= _clock:
		_closing.pop_front()[0].close()
	if reconnecting:
		_redial_host(delta)
	if _broadcaster:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = BROADCAST_INTERVAL
			_broadcaster.put_packet(_announcement())
	if _responder:
		# Answer joiners' probes directly.
		while _responder.get_available_packet_count() > 0:
			var data := _responder.get_packet().get_string_from_utf8()
			if data == PROBE:
				_responder.set_dest_address(_responder.get_packet_ip(), _responder.get_packet_port())
				_responder.put_packet(_announcement())
	if _listener:
		_scan_timer -= delta
		if _scan_timer <= 0.0:
			scan()
		var changed := false
		while _listener.get_available_packet_count() > 0:
			var data := _listener.get_packet().get_string_from_utf8()
			var ip := _listener.get_packet_ip()
			var parts := data.split("|")
			if parts.size() >= 2 and parts[0] == MAGIC and ip != "":
				if not discovered.has(ip):
					changed = true
				discovered[ip] = {"name": parts[1], "version": parts[2] if parts.size() > 2 else "?", "seen": _clock}
		for ip in discovered.keys():
			if _clock - discovered[ip]["seen"] > HOST_TIMEOUT:
				discovered.erase(ip)
				changed = true
		if changed:
			hosts_changed.emit()


func _on_peer_connected(id: int) -> void:
	if is_hosting:
		var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if enet and enet.get_peer(id):
			enet.get_peer(id).set_timeout(32, PEER_TIMEOUT_MIN, PEER_TIMEOUT_MAX)
		if multiplayer.get_peers().size() >= MAX_PLAYERS - 1:
			stop_broadcasting()   # full house: stop advertising
		opponent_joined.emit(id)


func _on_peer_disconnected(id: int) -> void:
	if is_hosting and not in_game:
		# A joiner left (or was turned away) before the match: keep waiting.
		_start_broadcasting()
		opponent_left.emit(id)
		return
	# Mid-match the game holds that agent for a while in case they come
	# back; a client only cares about the host (server_disconnected).


## Disconnects a joining device (e.g. one running a different version).
func kick(id: int) -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)


func _start_broadcasting() -> void:
	if _broadcaster == null:
		_broadcaster = PacketPeerUDP.new()
		_broadcaster.set_broadcast_enabled(true)
		_broadcaster.set_dest_address("255.255.255.255", DISCOVERY_PORT)
		_broadcast_timer = 0.0
	if _responder == null:
		_responder = PacketPeerUDP.new()
		if _responder.bind(PROBE_PORT) != OK:
			_responder = null


## What a host says about itself: magic|codename|version.
func _announcement() -> PackedByteArray:
	var host_name := Settings.player_name.strip_edges().left(14)
	if host_name == "":
		host_name = "UNKNOWN"
	return ("%s|%s|%s" % [MAGIC, host_name, version]).to_utf8_buffer()


func _on_connected() -> void:
	if reconnecting:
		reconnecting = false
		host_ip = _dialing   # (this is the host now)
		_host_left = false
		_host_closed = false
		reconnected.emit()
	else:
		joined_host.emit()


func _on_connection_failed() -> void:
	if reconnecting:
		return   # dial again shortly
	end_session("")
	join_failed.emit()


func _on_server_lost() -> void:
	if in_game and not is_hosting and (migratable or not _host_closed):
		# Mid-match: the Wi-Fi, or the host has gone. Get back in touch, or
		# take over.
		_host_left = _host_closed
		_start_search()
		return
	end_session("The host left the game.")


func _start_search() -> void:
	reconnecting = true
	_lost_at = _clock
	_redial = 0.0   # straight away (a closed peer can't even say who it is)
	connection_lost.emit()


## The rota: the old host (unless it left), then the takeover order, with
## this device in it somewhere ([player id, address]; 0 is the old host).
func _rota() -> Array:
	var out := []
	if host_ip != "" and not _host_left:
		out.append([0, host_ip])
	out.append_array(lineup)
	if not lineup.any(func(e): return e[0] == my_player):
		out.append([my_player, ""])
	return out


func _redial_host(delta: float) -> void:
	var gone := _clock - _lost_at
	if gone > GIVE_UP:
		end_session("Lost contact with the other agents.")
		return
	var rota := _rota()
	var turn: Array = rota[int(gone / TAKEOVER_STEP) % rota.size()]
	if turn[0] == my_player and my_player != 0:
		if migratable:
			_take_over()
		return
	_redial -= delta
	if _redial > 0.0 and _dialing == turn[1]:
		return
	_redial = REDIAL_INTERVAL
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	# (If that fails, the closed peer stays: never offline, which would make
	# this device think it's the host.)
	_dial(turn[1])


## This device's turn on the rota: it becomes the host.
func _take_over() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(GAME_PORT, MAX_PLAYERS - 1) != OK:
		return   # (try again next frame)
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = peer
	is_hosting = true
	reconnecting = false
	var left := _host_left
	_host_left = false
	_host_closed = false
	promoted.emit(left)


## Mid-match, tells the others this device is leaving on purpose (so they
## don't hold its agent for it), and makes sure that's sent before it goes.
func _say_goodbye() -> bool:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not in_game or enet == null or enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	if multiplayer.get_peers().is_empty():
		return false
	if is_hosting:
		_goodbye.rpc()
	else:
		_goodbye.rpc_id(1)
	enet.host.flush()
	return true


@rpc("any_peer", "call_remote", "reliable")
func _goodbye() -> void:
	var from := multiplayer.get_remote_sender_id()
	if from == 1:
		_host_closed = true
	elif is_hosting:
		_leaving[from] = true
