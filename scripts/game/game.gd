extends Node2D
## One match: builds the base, spawns the agents, wires up the HUD and runs
## the rules.
##
## The host is the referee (referee.gd). Players (and bots) ask the host to search,
## set a trap, walk through a door or escape; the host decides what happens,
## updates the match state and broadcasts the whole state plus an "event"
## describing what just happened. Every tablet then shows that event.
## Each tablet only draws the room its own agent is in.

signal leave_requested
signal rematch_requested
## Every match event, after it's been applied (handy for tests and effects).
signal event_happened(event: Dictionary)

const World = preload("res://scripts/core/world.gd")
const Agent = preload("res://scripts/game/agent.gd")
const RoomView = preload("res://scripts/render/room_view.gd")
const FpView = preload("res://scripts/render/fp_view.gd")
const Hud = preload("res://scripts/ui/hud/hud.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Bot = preload("res://scripts/game/bot.gd")
const Art = preload("res://scripts/render/art.gd")
const Grain = preload("res://scripts/render/grain.gd")
const Referee = preload("res://scripts/game/referee.gd")
const Tips = preload("res://scripts/game/tips.gd")
const EventPresenter = preload("res://scripts/game/event_presenter.gd")
const Dog = preload("res://scripts/game/dog.gd")
const Gadgets = preload("res://scripts/game/gadgets.gd")

## How fast left/right turns you in first person (radians a second).
const FP_TURN_SPEED := 2.6
## Radians turned per pixel dragged on the right half of the screen.
const FP_LOOK_SPEED := 0.006
## Looking up and down with keys or the right stick (radians a second).
const FP_PITCH_SPEED := 1.6
## Seconds left on your clock when the room's alarm light starts.
const ALARM_TIME := 30.0
## Peer ids of computer-controlled rivals in one-player games: 2, 3, 4.
const FIRST_BOT_ID := 2

const SEARCH_TIME := 0.8
const TRAP_TIME := 1.2
const SEARCH_REACH := 46.0
const DOOR_REACH := 120.0
const KO_TIME := 4.0
const MAX_TRAPS := 3

# Combat and clocks
const TIME_LIMIT := 360.0       # each agent's clock, in seconds
const TRAP_PENALTY := 20.0      # seconds lost when caught by a trap
const DOWN_PENALTY := 30.0      # seconds lost when taken out in a fight
const DOWN_TIME := 3.0
const PROTECT_TIME := 3.0       # can't be hit for this long after getting up
const MAX_HP := 3
const MAX_DARTS := 3
const MELEE_RANGE := 85.0
const MELEE_COOLDOWN := 0.55
const DART_COOLDOWN := 0.7
const DART_SPEED := 950.0
const AIM_CONE := 0.6           # auto-aim at a rival within this angle (radians)
## Bombs: three per life, shared between throwing them and hiding them in
## furniture as traps; refilled when you're taken out.
const MAX_BOMBS := 3
const THROW_COOLDOWN := 2.5
const THROW_RANGE := 480.0      # how far you can lob one (a floor square is 128)
const THROW_TIME := 0.7         # seconds in the air before it lands and goes off
const CRAWL_TIME := 2.4         # seconds spent crawling through an air duct

## Below this many frames a second for SLOW_TIME, first person drops to its
## light mode (on older phones).
const SLOW_FPS := 35.0
const SLOW_TIME := 3.0
## Seconds between taunts.
const TAUNT_COOLDOWN := 3.0

const STYLES := [
	{"name": "AGENT CRIMSON", "accent": Color("ff5a5f"), "sheet": "crimson", "mark": "circle", "voice": 1.0},
	{"name": "AGENT COBALT", "accent": Color("5ab0ff"), "sheet": "cobalt", "mark": "triangle", "voice": 0.84},
	{"name": "AGENT AMBER", "accent": Color("ffbf3a"), "sheet": "amber", "mark": "square", "voice": 1.18},
	{"name": "AGENT JADE", "accent": Color("4fe39a"), "sheet": "jade", "mark": "diamond", "voice": 0.93},
]

var world: World
var local_agent: Agent
var agents: Array[Agent] = []
var my_id := 1

# ---- Match state (owned by the host, mirrored on every tablet) ----
## What's in each piece of furniture: furniture_key -> item.
var contents := {}
## peer id -> { "items": [intel...], "case": bool, "gadgets": [gadget...] }
var inventories := {}
## furniture_key or door_key -> { "kind": "BOMB"|"SPRING"|"WIRE"|"SHOCK", "owner": peer id }
var traps := {}
var over := false
## Once over: { "winner": peer id or 0, "reason": "escape" | "time" | "left" }.
var result := {}
## peer id -> seconds left on that agent's clock (host counts down, syncs).
var clocks := {}

## Bot id -> its brain (one-player games only).
var bots := {}
## Agents knocked out of the match (clock ran out, or left): peer id -> true.
var eliminated := {}
## Darts in flight: { owner, room, pos, vel, live } (live = this device checks hits)
var darts: Array = []
## Thrown bombs in the air (for drawing): {room, from, to, t}.
var flying: Array = []
var time_limit := TIME_LIMIT
## Vent shortcuts the local player has been through: [vent index, partner].
var known_vents: Array = []
## The rulebook (used by the host, and by every device for its own bots).
var referee := Referee.new(self)
## Turns events into animations, messages and sounds on this device.
var presenter := EventPresenter.new(self)
var view: RoomView
var hud: Hud
## First-person view, built when first switched on.
var fp: FpView
var first_person := false
## Nacho, the base's dog.
var dog: Dog
var gadgets := Gadgets.new(self)
## What he's left behind: [{room, pos}]. They stay put, and anyone who treads
## in one slips and is taken out.
var turds: Array = []
## The agent the camera follows: you, or (once you're out) a rival you watch.
var watched: Agent
var spectating := false
## A one-player game (against bots, or practice): only these can be paused.
var solo := false
## Seconds of play so far (for the debrief's timeline).
var elapsed := 0.0
## Where the player's record is kept ("": the usual place; tests use their own).
var record_path := ""
## Commendations earned for the first time this match (shown at the end).
var new_commendations: Array = []
## The bots' level this match ("" if none).
var bot_level := ""
## The host's rules for this match: "traps" each agent may have set at once,
## "cases" ("usual": one fewer than agents; "one") and "exit" ("shown", or
## "hidden" until you find it).
var rules := {}
var max_traps := MAX_TRAPS
## Host: players whose device has dropped out -> seconds left to rejoin.
var away := {}
## Host: network peer -> player id. A player is known by the peer id they
## started with; if they drop out and rejoin they come back as a new peer.
var player_of_peer := {}
var _lost_contact := false
var _slow_time := 0.0
var _agent_by_id := {}
var _exit_cooldown := 0.0
var _rng := RandomNumberGenerator.new()
var _start_room := {}
var _melee_cd := 0.0
var _dart_cd := 0.0
var _throw_cd := 0.0
var _taunt_cd := 0.0
var _step_t := {}
var _was_searching := {}
var _last_tick := -1


## `ids` holds every human peer id in the match; the host (lowest id, 1)
## is Crimson. With a `bot_level`, `bot_count` computer rivals join in.
## `skins`: peer id -> the character each player chose (default: the spy).
func setup(seed_value: int, p_my_id: int, ids: Array, bot_level := "", minutes := 6, names := {},
		bot_count := 1, skins := {}, p_rules := {}) -> void:
	my_id = p_my_id
	# Match and referee dice come from the seed, so every match replays the same.
	_rng.seed = hash(["game", seed_value])
	referee.seed_rng(seed_value)
	var bot_ids := []
	if bot_level != "":
		for b in clampi(bot_count, 1, World.MAX_PLAYERS - ids.size()):
			bot_ids.append(FIRST_BOT_ID + b)
	ids = ids + bot_ids
	ids.sort()
	rules = p_rules
	self.bot_level = bot_level
	max_traps = clampi(int(rules.get("traps", MAX_TRAPS)), 1, 9)
	world = World.new(seed_value, ids.size(), 1 if rules.get("cases", "usual") == "one" else -1,
			rules.get("locks", "on") != "off")
	# The clock grows with the base: the setting is for a 3x3 base.
	time_limit = minutes * 60.0 * world.rooms.size() / 9.0
	contents = world.hidden.duplicate()
	# Darken the world a touch so the room's lights have something to do.
	var ambient := CanvasModulate.new()
	ambient.color = Color(0.66, 0.68, 0.76)
	add_child(ambient)
	view = RoomView.new()
	view.world = world
	add_child(view)
	view.base_position = Ui.center_offset(self)
	get_viewport().size_changed.connect(func(): view.base_position = Ui.center_offset(self))

	var starts := world.start_rooms()
	for i in ids.size():
		var id: int = ids[i]
		var a := Agent.new()
		a.name = "Agent_%d" % id
		var is_bot := id in bot_ids
		# Bots are run by the host (peer 1) and sent to everyone like a player.
		a.set_multiplayer_authority(1 if is_bot else id)
		var start: Vector2i = starts[i]
		var style: Dictionary = STYLES[i % STYLES.size()].duplicate()
		var chosen: String = str(names.get(id, "")).strip_edges().to_upper()
		if chosen != "":
			style["name"] = chosen
		if is_bot:
			style["name"] += " (%s BOT)" % bot_personality(seed_value, id).to_upper()
		style["skin"] = skins.get(id, "spy")
		# The host simulates the bots' agents, like the player's own.
		a.configure(world, start, id == my_id or (is_bot and multiplayer.is_server()), style)
		add_child(a)
		agents.append(a)
		_agent_by_id[id] = a
		inventories[id] = {"items": [], "case": false, "gadgets": [], "hp": MAX_HP, "darts": MAX_DARTS,
				"bombs": MAX_BOMBS}
		clocks[id] = time_limit
		_start_room[id] = start
		a.max_hp = MAX_HP
		a.hp = MAX_HP
		a.recovered.connect(func(kind): _on_recovered(id, kind))
		a.vent_moved.connect(func(entering): _on_vent_moved(a, entering))
		a.taunted.connect(presenter.taunted.bind(a))
		a.gadget_requested.connect(func(g): referee.handle_gadget(id, g))
		a.yours = id == my_id
		if id == my_id:
			local_agent = a
		if not is_bot:
			player_of_peer[id] = id
	view.agents = agents
	dog = Dog.new()
	add_child(dog)
	dog.setup(self)
	dog.alerted.connect(_on_dog_alerted)
	view.dog = dog
	view.turds = turds
	view.highlight_color = local_agent.accent
	view.my_id = my_id
	view.darts = darts
	view.flying = flying

	if multiplayer.is_server():
		for bid in bot_ids:
			_add_bot(bid, bot_level, bot_personality(seed_value, bid))
	add_child(Tips.new(self))

	var vig_layer := CanvasLayer.new()
	vig_layer.layer = 1
	add_child(vig_layer)
	var vig := TextureRect.new()
	vig.texture = Art.vignette()
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig_layer.add_child(vig)
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.size = Ui.view_size(self)
	vig_layer.add_child(Grain.new())

	hud = Hud.new()
	hud.layer = 2
	add_child(hud)
	hud.setup(world, local_agent.display_name, local_agent.accent)
	hud.exit_known = rules.get("exit", "shown") != "hidden"
	hud.leave_requested.connect(func(): leave_requested.emit())
	hud.rematch_requested.connect(func(): rematch_requested.emit())
	hud.search_pressed.connect(_try_search)
	hud.trap_chosen.connect(_try_trap)
	hud.attack_pressed.connect(_try_melee)
	hud.crawl_pressed.connect(_try_vent)
	hud.fire_pressed.connect(_try_fire)
	hud.throw_pressed.connect(_try_throw)
	hud.taunt_pressed.connect(_try_taunt)
	hud.gadget_pressed.connect(gadgets.use)
	hud.view_pressed.connect(toggle_view)
	hud.pause_pressed.connect(_set_paused.bind(true))
	hud.resumed.connect(_set_paused.bind(false))
	watched = local_agent
	for a in agents:
		a.room_changed.connect(func(r: Vector2i):
			if a == watched:
				_on_room_changed(r))
	local_agent.search_finished.connect(_on_local_search_finished)
	local_agent.trap_finished.connect(_on_local_trap_finished)
	local_agent.door_passed.connect(_on_local_door_passed)
	local_agent.exit_touched.connect(_on_exit_touched)
	local_agent.door_locked.connect(gadgets.on_door_locked)
	_on_room_changed(local_agent.room, false)
	# The briefing: everyone waits until it self-destructs (or is skipped).
	var rivals := "AGENT UNKNOWN is"
	if agents.size() > 2:
		rivals = "%d rival agents are" % (agents.size() - 1)
	else:
		for a in agents:
			if a != local_agent:
				rivals = a.display_name + " is"
	for a in _simulated_agents():
		a.frozen = true
	hud.briefing_done.connect(func():
		if not over:
			for a in _simulated_agents():
				a.frozen = false)
	hud.show_briefing(local_agent.display_name, rivals, int(time_limit / 60.0))
	_update_hud_status()
	solo = not multiplayer.has_multiplayer_peer() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	hud.set_pausable(solo)
	if not solo:
		multiplayer.peer_disconnected.connect(_on_peer_left)
		Net.reconnected.connect(_on_reconnected)


## Which personality bot `bid` plays this match: dealt round from the seed,
## so every device agrees and several bots each get a different one.
static func bot_personality(seed_value: int, bid: int) -> String:
	var n: int = Bot.PERSONALITIES.size()
	return Bot.PERSONALITIES[posmod(seed_value + bid - FIRST_BOT_ID, n)]


func _add_bot(bid: int, level: String, personality := "") -> void:
	var ba: Agent = _agent_by_id[bid]
	var b := Bot.new()
	add_child(b)
	b.setup(self, ba, bid, level, personality)
	bots[bid] = b
	ba.search_finished.connect(func(r, i): referee.handle_search(bid, r, i))
	ba.trap_finished.connect(func(info): referee.handle_trap(bid, info))
	ba.door_passed.connect(func(r, d): referee.handle_door(bid, r, d))
	ba.exit_touched.connect(func(): referee.handle_escape(bid))


## The agents this device moves itself: the player's own, plus any bots.
func _simulated_agents() -> Array:
	var out := [local_agent]
	for bid in bots:
		out.append(_agent_by_id[bid])
	return out


# The local player's agent finished an action: ask the referee to apply it.
func _on_local_search_finished(room: Vector2i, idx: int) -> void:
	if not over:
		request_search.rpc_id(1, room, idx)


func _on_local_trap_finished(info: Dictionary) -> void:
	if not over:
		request_trap.rpc_id(1, info)


func _on_local_door_passed(from_room: Vector2i, dir: int) -> void:
	if not over:
		request_door.rpc_id(1, from_room, dir)


func _process(delta: float) -> void:
	if local_agent == null:
		return
	_exit_cooldown -= delta
	# Keyboard / gamepad (see Project Settings > Input Map), or the touch stick.
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if hud.joystick.output != Vector2.ZERO:
		move = hud.joystick.output
	if first_person:
		# W/S or the sticks walk; ←/→ or the right stick turn; A/D or the
		# left stick sidestep. The touch stick walks and turns.
		var forward := -Input.get_axis("move_up", "move_down")
		var turn := Input.get_axis("turn_left", "turn_right")
		var strafe := Input.get_axis("strafe_left", "strafe_right")
		if hud.joystick.output != Vector2.ZERO:
			forward = -hud.joystick.output.y
			turn = hud.joystick.output.x
			strafe = 0.0
		if not (local_agent.frozen or local_agent.searching or local_agent.ko_time > 0.0):
			local_agent.facing = wrapf(local_agent.facing + turn * FP_TURN_SPEED * delta, -PI, PI)
			fp.look(Input.get_axis("look_down", "look_up") * FP_PITCH_SPEED * delta)
		var ahead := Vector2.from_angle(local_agent.facing)
		local_agent.move_input = (ahead * forward + ahead.orthogonal() * -strafe).limit_length(1.0)
		fp.update_view(local_agent, agents, nearest_furniture(local_agent), delta)
		fp.show_extras(view.effects.in_room(local_agent.room), view.my_traps, view.vent_highlight, darts)
		hud.set_facing(local_agent.facing)
		_watch_frame_rate(delta)
	else:
		# Controls are screen-relative: up on the stick = up the screen.
		local_agent.move_input = World.screen_to_floor_dir(move.limit_length(1.0))

	if not over:
		elapsed += delta
	_watch_contact()
	gadgets.tick()
	_melee_cd -= delta
	_dart_cd -= delta
	_throw_cd -= delta
	_taunt_cd -= delta
	for b in flying:
		b["t"] += delta
	flying.assign(flying.filter(func(b): return b["t"] < THROW_TIME + 0.5))
	if multiplayer.is_server() and not over:
		referee.tick_clocks(delta)
	_update_hud_status()
	_sounds(delta)
	view.lights.alarm = not over and not spectating and clocks.get(my_id, ALARM_TIME) < ALARM_TIME

	var busy := over or spectating or local_agent.searching or local_agent.ko_time > 0.0 or local_agent.vent >= 0
	hud.attack_button.enabled = not busy and _melee_cd <= 0.0
	hud.fire_button.enabled = not busy and _dart_cd <= 0.0 and inventories[my_id]["darts"] > 0
	hud.throw_button.enabled = not busy and _throw_cd <= 0.0 and inventories[my_id]["bombs"] > 0
	var near := -1 if busy else nearest_furniture(local_agent)
	var door := -1 if busy else near_door(local_agent)
	view.highlight = near
	hud.search_button.enabled = near != -1
	var vent_here := -1 if busy else world.vent_near(local_agent.room, local_agent.position)
	view.vent_highlight = vent_here
	hud.set_crawl(vent_here != -1)
	hud.set_trap_options(near != -1, door != -1)


func _unhandled_input(event: InputEvent) -> void:
	if first_person and _look_drag(event):
		return
	if event.is_echo():
		return
	for kind in World.TRAP_NAMES:
		if event.is_action_pressed("trap_" + kind.to_lower()):
			_try_trap(kind)
			return
	if event.is_action_pressed("search"):
		_try_search()
	elif event.is_action_pressed("use_gadget"):
		gadgets.use()
	elif event.is_action_pressed("attack"):
		_try_melee()
	elif event.is_action_pressed("crawl"):
		_try_vent()
	elif event.is_action_pressed("fire"):
		_try_fire()
	elif event.is_action_pressed("throw"):
		_try_throw()
	elif event.is_action_pressed("taunt"):
		_try_taunt()
	elif event.is_action_pressed("toggle_view"):
		toggle_view()
	elif event.is_action_pressed("pause"):
		_set_paused(true)


func _notification(what: int) -> void:
	# A one-player game holds itself when the app goes to the background.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_set_paused(true)


func _exit_tree() -> void:
	get_tree().paused = false


## Freezes (or restarts) a one-player game: clocks, agents, bots and darts.
func _set_paused(on: bool) -> void:
	if not solo or (on and over) or hud == null or get_tree().paused == on:
		return
	get_tree().paused = on
	hud.show_pause(on)
	Sound.play("paper", -4.0)


## First person: dragging on the right half of the screen (a finger, or the
## mouse with the button held) turns you. Returns true if it used the event.
func _look_drag(event: InputEvent) -> bool:
	var half := get_viewport().get_visible_rect().size.x / 2.0
	var d := Vector2.ZERO
	if event is InputEventScreenDrag and event.position.x > half:
		d = event.relative
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.position.x > half:
		d = event.relative
	else:
		return false
	if not (local_agent.frozen or local_agent.ko_time > 0.0):
		local_agent.facing = wrapf(local_agent.facing + d.x * FP_LOOK_SPEED, -PI, PI)
		fp.look(-d.y * FP_LOOK_SPEED)
	return true


## Switches between the isometric view and first person (or, once you're
## out, to the next agent to watch).
func toggle_view() -> void:
	if spectating:
		spectate()
		return
	first_person = not first_person
	if first_person and fp == null:
		fp = FpView.new()
		fp.dog = dog
		fp.flying = flying
		fp.turds = turds
		add_child(fp)
	view.visible = not first_person
	local_agent.face_lock = first_person
	if not first_person:
		hud.set_facing(NAN)
	fp.set_active(first_person)
	if first_person:
		_slow_time = -2.0  # give the new room a moment to settle
		fp.pitch = 0.0
		fp.detail_high = Settings.fp_detail
		fp.rebuild(world, local_agent.room)
	hud.set_first_person(first_person)


## If first person keeps running slowly, switches to its light mode (no
## rooms next door, still screens), remembers that, and says so.
func _watch_frame_rate(delta: float) -> void:
	if not fp.detail_high:
		return
	if Engine.get_frames_per_second() < SLOW_FPS:
		_slow_time += delta
	else:
		_slow_time = minf(_slow_time, 0.0)
	if _slow_time < SLOW_TIME:
		return
	_slow_time = 0.0
	fp.detail_high = false
	Settings.fp_detail = false
	Settings.save()
	fp.rebuild(world, local_agent.room)
	hud.toast("First person was running slowly, so it's switched to lighter detail. (Change it in SETTINGS.)",
			Color("ffd23f"), 3.5)


## Once you're out, the camera follows the agents still in the mission,
## room by room, until it's over; each call moves on to the next of them.
func spectate() -> void:
	if over:
		return
	if not spectating:
		if first_person:
			toggle_view()
		spectating = true
	var i := agents.find(watched)
	for step in range(1, agents.size() + 1):
		var a: Agent = agents[(i + step) % agents.size()]
		if a != local_agent and not a.out:
			watched = a
			_on_room_changed(a.room)
			hud.set_watching(a.display_name, a.accent)
			return


func _on_room_changed(room: Vector2i, animate := true) -> void:
	if first_person:
		_slow_time = -2.0
		fp.rebuild(world, room)
	view.room = room
	view.lights.rebuild(world, room)
	if room == world.exit_room and watched == local_agent and not hud.exit_known:
		hud.exit_known = true
		hud.toast("This is the way out! It's on your map now.", Color("5dff8a"), 2.5)
	hud.show_room(room, animate, view.base_position + World.iso(watched.position, 60.0))
	Sound.ambience(room_tone(world.rooms[room]["name"]))
	if animate:
		Sound.play("door", -6.0)


## Which room-tone loop suits a room: humming machines, dripping pipes, or
## the air-conditioning everywhere else.
static func room_tone(room_name: String) -> String:
	for word in ["Server", "Comms", "Command", "Reactor", "Cipher", "Situation", "Laboratory"]:
		if room_name.contains(word):
			return "amb_machines"
	for word in ["Detention", "Hangar", "Motor", "Cryo", "Mess", "Infirmary"]:
		if room_name.contains(word):
			return "amb_pipes"
	return "amb_hvac"


## Footsteps, rummaging, the low-time tick and music tempo.
func _sounds(delta: float) -> void:
	for a in agents:
		if a.room != watched.room:
			continue
		var vol := -12.0 if a == local_agent else -16.0
		if a.moving and a.ko_time <= 0.0:
			_step_t[a] = _step_t.get(a, 0.0) - delta
			if _step_t[a] <= 0.0:
				_step_t[a] = 0.3
				Sound.play("step", vol)
		if a.searching and not _was_searching.get(a, false):
			Sound.play("rummage", vol + 9.0)
		_was_searching[a] = a.searching
	if over:
		return
	var left: float = clocks.get(my_id, 999.0)
	Sound.music_tempo(1.08 if left < 60.0 else 1.0)
	# The music tightens up with a rival in the room and when time is short.
	var danger := 0.0
	for a in agents:
		if a != local_agent and not a.out and a.room == watched.room and a.ko_time <= 0.0:
			danger = 1.0
	Sound.music_layers(danger, 1.0 if left < 60.0 else 0.0)
	if left < 30.0 and int(left) != _last_tick:
		_last_tick = int(left)
		Sound.play("tick", -4.0, false, 0.0)


# ------------------------------------------------------------------ helpers

## The closest furniture within arm's reach of `a`, or -1.
func nearest_furniture(a: Agent) -> int:
	var best := -1
	var best_d := INF
	var items: Array = world.furniture(a.room)
	var p := a.position
	for i in items.size():
		var r: Rect2 = items[i]["rect"]
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		var d := p.distance_to(q)
		if d <= Agent.RADIUS + SEARCH_REACH and d < best_d:
			best = i
			best_d = d
	return best


## The doorway (to another room) that `a` is standing in front of, or -1.
func near_door(a: Agent) -> int:
	var R := World.ROOM
	var c := R.get_center()
	var best := -1
	var best_d := DOOR_REACH
	for dir in World.DIR_VEC:
		if world.opening(a.room, dir) != 1:
			continue
		var v := Vector2(World.DIR_VEC[dir])
		var door := c + v * R.size / 2.0
		var d := a.position.distance_to(door)
		if d < best_d:
			best_d = d
			best = dir
	return best


## The intel `pid` still needs before the exit will open.
func missing_intel(pid: int) -> Array:
	var out := []
	for item in World.INTEL:
		if not inventories[pid]["items"].has(item):
			out.append(item)
	return out


## The agent with peer id `id`, or null.
func agent_of(id: int) -> Agent:
	return _agent_by_id.get(id)


func agent_ids() -> Array:
	return _agent_by_id.keys()


## The player behind the request being handled (the host's own, if local).
func _sender() -> int:
	var peer := multiplayer.get_remote_sender_id()
	return player_of_peer.get(peer, peer) if peer != 0 else my_id


func traps_owned_by(pid: int) -> int:
	var n := 0
	for k in traps:
		if traps[k]["owner"] == pid:
			n += 1
	return n


# ------------------------------------------------------------------ local input

func _try_search() -> void:
	if over or local_agent.searching or local_agent.ko_time > 0.0:
		return
	var idx := nearest_furniture(local_agent)
	if idx != -1:
		local_agent.start_search(idx, SEARCH_TIME)


func _try_trap(kind: String) -> void:
	if over or local_agent.searching or local_agent.ko_time > 0.0:
		return
	var key := ""
	if kind == "WIRE":
		var dir := near_door(local_agent)
		if dir == -1:
			hud.toast("Stand by a doorway to rig a tripwire.", Color("ffd23f"), 2.0)
			return
		key = World.door_key(local_agent.room, dir)
	else:
		var idx := nearest_furniture(local_agent)
		if idx == -1:
			hud.toast("Stand next to some furniture to hide a trap in it.", Color("ffd23f"), 2.0)
			return
		key = World.furniture_key(local_agent.room, idx)
	if traps_owned_by(my_id) >= max_traps:
		hud.toast("You've already got %d traps set. Use them before setting more!" % max_traps, Color("ffd23f"), 2.5)
		return
	local_agent.start_trap({"kind": kind, "key": key}, TRAP_TIME)
	Sound.play("trap_set", -3.0)


func _on_exit_touched() -> void:
	if over or _exit_cooldown > 0.0:
		return
	_exit_cooldown = 2.0
	# (What you hold as far as you know: a decoy passes for the real thing.)
	var held: Array = inventories[my_id]["items"].map(World.shown_item)
	var missing := World.INTEL.filter(func(i): return not held.has(i))
	if missing.is_empty():
		request_escape.rpc_id(1)
	else:
		Sound.play("locked", -4.0)
		hud.toast("The exit won't open yet. Still missing: %s" % ", ".join(PackedStringArray(missing)), Color("ffd23f"), 3.0)


# ------------------------------------------------------------------ air-vent shortcuts

func _try_vent() -> void:
	if over or local_agent.searching or local_agent.ko_time > 0.0 or local_agent.vent >= 0:
		return
	var idx := world.vent_near(local_agent.room, local_agent.position)
	if idx != -1:
		do_vent(my_id, idx)


## Crawl agent `id` into vent `idx`; it comes out of the partner vent
## CRAWL_TIME later. Used for the local player and the bot.
func do_vent(id: int, idx: int) -> void:
	var a: Agent = _agent_by_id[id]
	var dest: int = world.vents[idx]["link"]
	a.enter_vent(idx)
	if id == my_id:
		presenter.count("vents")
		var sheet := a.crawl_sheet_path()
		var dog_sheet: Texture2D = null
		if dog.owner_id == my_id and ResourceLoader.exists("res://assets/sprites/crawl_dog.png"):
			dog_sheet = load("res://assets/sprites/crawl_dog.png")
		hud.show_duct(load(sheet) if ResourceLoader.exists(sheet) else null, CRAWL_TIME, dog_sheet)
		Sound.play("crawl", 0.0, false, 0.0)
		var pair := [mini(idx, dest), maxi(idx, dest)]
		if not known_vents.has(pair):
			known_vents.append(pair)
			hud.set_known_vents(known_vents)
	get_tree().create_timer(CRAWL_TIME).timeout.connect(func():
		if is_instance_valid(a) and a.vent == idx:
			a.exit_vent(dest)
			if id == my_id and not over:
				hud.toast("Out of the vent in the %s." % world.rooms[a.room]["name"].to_upper(), Color.WHITE, 2.0))


## Nacho has found something for his agent: tell them, if it's us.
func _on_dog_alerted(key: String, kind: String) -> void:
	if dog.room != watched.room:
		return
	Sound.play("growl" if kind == "trap" else "bark", -4.0)
	if dog.owner_id != my_id:
		return
	var what := "that doorway"
	var parts := key.split(",")
	if parts.size() == 3:
		var f: Dictionary = world.furniture(dog.room)[int(parts[2])]
		what = "the " + str(f["type"]).to_upper()
	if kind == "trap":
		hud.toast("Nacho growls at %s. It's trapped!" % what, Color("ff5a5f"), 3.0)
	else:
		hud.toast("Nacho barks at %s and wags his tail. Something's in there!" % what, Color("ffd23f"), 3.0)


func _on_vent_moved(a: Agent, entering: bool) -> void:
	# Grille rattles and a puff of dust, for whoever's in that room.
	if a.room != watched.room:
		return
	Sound.play("vent", -2.0)
	if not entering:
		view.add_effect("PUFF", a.room, a.position)


# ------------------------------------------------------------------ combat (local side)

func _update_hud_status() -> void:
	var rivals := []
	for id in _agent_by_id:
		if id != my_id:
			var out: bool = eliminated.has(id)
			var left := ceilf(clocks.get(id, 0.0))
			var ra: Agent = _agent_by_id[id]
			rivals.append({"clock": left, "accent": ra.accent, "mark": ra.mark, "out": out})
	hud.set_status(clocks.get(my_id, 0.0), rivals,
		inventories[my_id]["hp"], MAX_HP, inventories[my_id]["darts"], inventories[my_id]["bombs"])


## The nearest other agent in `a`'s room that can be hit, and within `reach`.
func rival_near(a: Agent, reach: float) -> Agent:
	var best: Agent = null
	var best_d := reach
	for o in agents:
		if o == a or o.out or o.away or o.hidden_time > 0.0 or o.room != a.room or o.ko_time > 0.0 or o.vent >= 0:
			continue
		var d := a.position.distance_to(o.position)
		if d < best_d:
			best_d = d
			best = o
	return best


## A split second of slow motion to sell a knockout.
func hit_stop(seconds := 0.12) -> void:
	if Settings.reduced_motion:
		return
	Engine.time_scale = 0.25
	get_tree().create_timer(seconds, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


## The peer id of agent `a`, or -1.
func id_of(a: Agent) -> int:
	for id in _agent_by_id:
		if _agent_by_id[id] == a:
			return id
	return -1


func _try_melee() -> void:
	if over or local_agent.searching or local_agent.ko_time > 0.0 or _melee_cd > 0.0:
		return
	_melee_cd = MELEE_COOLDOWN
	do_melee(my_id)


func _try_fire() -> void:
	if over or local_agent.searching or local_agent.ko_time > 0.0 or _dart_cd > 0.0:
		return
	if inventories[my_id]["darts"] <= 0:
		hud.toast("Out of darts! They refill when you're taken out… or use your cosh.", Color("ffd23f"), 2.0)
		return
	_dart_cd = DART_COOLDOWN
	do_fire(my_id, 0.0)


func _try_taunt() -> void:
	if over or spectating or local_agent.out or local_agent.ko_time > 0.0 or _taunt_cd > 0.0:
		return
	_taunt_cd = TAUNT_COOLDOWN
	taunt(my_id)


## Agent `id` gloats (a random line), on every device.
func taunt(id: int) -> void:
	_agent_by_id[id].shout.rpc(randi() % Agent.TAUNTS.size())


func _try_throw() -> void:
	if over or local_agent.searching or local_agent.ko_time > 0.0 or local_agent.vent >= 0 or _throw_cd > 0.0:
		return
	if inventories[my_id]["bombs"] <= 0:
		hud.toast("Out of bombs! You get %d more when you're taken out." % MAX_BOMBS, Color("ffd23f"), 2.0)
		return
	_throw_cd = THROW_COOLDOWN
	do_throw(my_id, 0.0)


## Lobs a bomb. It lands on a rival roughly in front (anyone, for a bot)
## within range, or a good way ahead; `aim_error` is how far off (in floor
## units) a bot's throw may land.
func do_throw(id: int, aim_error: float) -> void:
	var a: Agent = _agent_by_id[id]
	var ahead := Vector2.from_angle(a.facing)
	var to := a.position + ahead * THROW_RANGE * 0.7
	var target := rival_near(a, THROW_RANGE)
	if target and (id != my_id or absf(ahead.angle_to(target.position - a.position)) < AIM_CONE):
		to = target.position
	to += Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * aim_error
	a.facing = (to - a.position).angle()
	a.swing()
	if bots.has(id) or multiplayer.is_server():
		referee.handle_throw(id, to)
	else:
		_request_throw.rpc_id(1, to)


## Swing the cosh. Used for the local player and the bot.
func do_melee(id: int) -> void:
	var a: Agent = _agent_by_id[id]
	var target := rival_near(a, MELEE_RANGE)
	# Nacho (someone else's) can be hit too, if he's the nearer.
	var dog_d := INF
	if dog.owner_id not in [0, id] and dog.room == a.room and dog.visible_now():
		dog_d = dog.position.distance_to(a.position)
	var at_dog := dog_d < MELEE_RANGE * 1.2 and (target == null or dog_d < target.position.distance_to(a.position))
	if at_dog:
		a.facing = (dog.position - a.position).angle()
	elif target:
		a.facing = (target.position - a.position).angle()
	a.swing()
	_attack_sound("swing", a.room)
	show_attack.rpc("melee", id, a.position, Vector2.from_angle(a.facing))
	if at_dog:
		_send_hit(id, Dog.DOG_ID, "melee")
	elif target:
		_send_hit(id, id_of(target), "melee")


## Fire a dart. Auto-aims at a rival roughly in front; `aim_error` (radians)
## makes the bot miss sometimes.
func do_fire(id: int, aim_error: float) -> void:
	var a: Agent = _agent_by_id[id]
	var dir := Vector2.from_angle(a.facing)
	var target := rival_near(a, 2000.0)
	if target:
		var to := (target.position - a.position).normalized()
		if absf(dir.angle_to(to)) < AIM_CONE or id != my_id:
			dir = to
	dir = dir.rotated(_rng.randf_range(-aim_error, aim_error))
	a.facing = dir.angle()
	a.swing()
	var start := a.position + dir * 34.0
	darts.append({"owner": id, "room": a.room, "pos": start, "vel": dir * DART_SPEED, "live": true})
	_attack_sound("dart", a.room)
	show_attack.rpc("dart", id, start, dir)
	if bots.has(id) or multiplayer.is_server():
		referee.handle_fire(id)
	else:
		request_fire.rpc_id(1)


## Cosmetic copy of the other side's attack (the attacker's device decides hits).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func show_attack(kind: String, id: int, pos: Vector2, dir: Vector2) -> void:
	if not _agent_by_id.has(id):
		return
	var a: Agent = _agent_by_id[id]
	a.facing = dir.angle()
	a.swing()
	_attack_sound("dart" if kind == "dart" else "swing", a.room)
	if kind == "dart":
		darts.append({"owner": id, "room": a.room, "pos": pos, "vel": dir * DART_SPEED, "live": false})


func _attack_sound(sound_name: String, room: Vector2i) -> void:
	if room == watched.room:
		Sound.play(sound_name, -3.0)


func _physics_process(delta: float) -> void:
	# Move darts; the device that fired a dart decides whether it hits.
	var keep := []
	for d in darts:
		var old: Vector2 = d["pos"]
		d["pos"] = old + d["vel"] * delta
		var p: Vector2 = d["pos"]
		var stop := not World.ROOM.has_point(p)
		for f in world.furniture(d["room"]):
			if (f["rect"] as Rect2).has_point(p):
				stop = true
				break
		if d["live"] and not stop:
			for o in agents:
				var oid := id_of(o)
				if oid == d["owner"] or o.room != d["room"] or o.ko_time > 0.0 or o.vent >= 0:
					continue
				if Geometry2D.get_closest_point_to_segment(o.position, old, p).distance_to(o.position) < 30.0:
					_send_hit(d["owner"], oid, "dart")
					stop = true
					break
		# Darts hit Nacho too (and he goes for whoever threw it).
		if d["live"] and not stop and dog.owner_id not in [0, d["owner"]] and dog.room == d["room"] \
				and dog.visible_now() \
				and Geometry2D.get_closest_point_to_segment(dog.position, old, p).distance_to(dog.position) < 30.0:
			_send_hit(d["owner"], Dog.DOG_ID, "dart")
			stop = true
		if not stop:
			keep.append(d)
	darts.clear()
	darts.append_array(keep)


func _send_hit(by: int, target: int, kind: String) -> void:
	if bots.has(by) or multiplayer.is_server():
		referee.handle_hit(by, target, kind)
	else:
		request_hit.rpc_id(1, target, kind)


func _on_recovered(id: int, kind: String) -> void:
	# After being taken out you wake up back where you started.
	if kind in ["DOWN", "SLIP"] and (id == my_id or bots.has(id)):
		_agent_by_id[id].respawn(_start_room[id])


# ------------------------------------------------------------------ host: requests

@rpc("any_peer", "call_local", "reliable")
func request_hit(target: int, kind: String) -> void:
	if multiplayer.is_server():
		referee.handle_hit(_sender(), target, kind)


@rpc("any_peer", "call_local", "reliable")
func _request_throw(to: Vector2) -> void:
	if multiplayer.is_server():
		referee.handle_throw(_sender(), to)


@rpc("any_peer", "call_local", "reliable")
func request_fire() -> void:
	if multiplayer.is_server():
		referee.handle_fire(_sender())


@rpc("any_peer", "call_local", "reliable")
func request_search(room: Vector2i, idx: int) -> void:
	if multiplayer.is_server():
		referee.handle_search(_sender(), room, idx)


@rpc("any_peer", "call_local", "reliable")
func request_trap(info: Dictionary) -> void:
	if multiplayer.is_server():
		referee.handle_trap(_sender(), info)


@rpc("any_peer", "call_local", "reliable")
func request_door(from_room: Vector2i, dir: int) -> void:
	if multiplayer.is_server():
		referee.handle_door(_sender(), from_room, dir)


@rpc("any_peer", "call_local", "reliable")
func request_escape() -> void:
	if multiplayer.is_server():
		referee.handle_escape(_sender())


# ------------------------------------------------------------------ host: rules


## Host: a device has gone. Leaving on purpose is leaving the mission;
## otherwise it's held for them for a while, in case they're back.
func _on_peer_left(peer: int) -> void:
	if not multiplayer.is_server() or over or not player_of_peer.has(peer):
		return
	var pid: int = player_of_peer[peer]
	player_of_peer.erase(peer)
	if Net.left_on_purpose(peer):
		referee.eliminate(pid, "left")
	else:
		referee.set_away(pid)


## Joiner: freezes our agent and shows the "signal lost" card while this
## device is trying to get back through to the host.
func _watch_contact() -> void:
	if Net.reconnecting and not _lost_contact:
		_lost_contact = true
		local_agent.cancel_busy()
		local_agent.frozen = true
	if _lost_contact and Net.reconnecting:
		hud.show_signal_lost(Net.rejoin_seconds_left())


## Joiner: through to the host again: ask for our agent back.
func _on_reconnected() -> void:
	_rejoin.rpc_id(1, my_id)


## Host: a player's device is back after dropping out (as a new peer).
@rpc("any_peer", "call_remote", "reliable")
func _rejoin(pid: int) -> void:
	if multiplayer.is_server():
		take_back(pid, multiplayer.get_remote_sender_id())


## Host: player `pid` is now peer `peer`: catch their device up on the match
## and give them their agent back (if they're still in it).
func take_back(pid: int, peer: int) -> void:
	var a := agent_of(pid)
	if a == null or bots.has(pid) or pid == my_id:
		Net.kick(peer)
		return
	# Their old connection may not have timed out here yet.
	for old in player_of_peer.keys():
		if player_of_peer[old] == pid:
			player_of_peer.erase(old)
			Net.kick(old)
	player_of_peer[peer] = pid
	var connected := multiplayer.get_peers().has(peer)
	if connected:
		var authority := {}
		for id in _agent_by_id:
			authority[id] = _agent_by_id[id].get_multiplayer_authority()
		authority[pid] = peer
		_welcome_back.rpc_id(peer, {"contents": contents, "inventories": inventories, "traps": traps,
				"clocks": clocks, "out": eliminated, "away": away, "authority": authority, "elapsed": elapsed,
				"turds": turds, "nacho": dog.owner_id})
	if over:
		if connected:
			game_over.rpc_id(peer, result["winner"], result["reason"])
		return
	if not away.has(pid):
		return
	away.erase(pid)
	a.set_multiplayer_authority(peer)
	broadcast({"type": "back", "pid": pid, "peer": peer})


## Joiner, back after a drop: the match as it stands now.
@rpc("authority", "call_remote", "reliable")
func _welcome_back(m: Dictionary) -> void:
	_lost_contact = false
	hud.show_signal_lost(-1.0)
	clocks = m["clocks"]
	elapsed = m["elapsed"]
	for id in m["authority"]:
		if _agent_by_id.has(id):
			_agent_by_id[id].set_multiplayer_authority(m["authority"][id])
	for a in agents:
		var id := id_of(a)
		a.away = m["away"].has(id)
		if m["out"].has(id) and not a.out:
			eliminated[id] = true
			a.out = true
			a.frozen = true
	turds.assign(m["turds"])
	if m["nacho"] != dog.owner_id:
		if m["nacho"] == 0:
			dog.go_home()
		else:
			dog.found_by(m["nacho"])
	local_agent.frozen = over or local_agent.out
	sync_state(m["contents"], m["inventories"], m["traps"], {"type": "rejoined", "pid": my_id})
	if local_agent.out and not spectating:
		spectate()


@rpc("authority", "call_local", "unreliable_ordered")
func sync_clocks(c: Dictionary) -> void:
	clocks = c


## Host: sends the whole match state plus what just happened to everyone.
func broadcast(event: Dictionary) -> void:
	sync_state.rpc(contents, inventories, traps, event)


# ------------------------------------------------------------------ everyone: results

@rpc("authority", "call_local", "reliable")
func sync_state(p_contents: Dictionary, p_inventories: Dictionary, p_traps: Dictionary, event: Dictionary) -> void:
	contents = p_contents
	inventories = p_inventories
	traps = p_traps
	for id in inventories:
		if _agent_by_id.has(id):
			_agent_by_id[id].has_case = inventories[id]["case"]
			_agent_by_id[id].has_keycard = inventories[id]["items"].has(World.KEYCARD)
			_agent_by_id[id].hp = inventories[id]["hp"]
	var mine := {}
	for k in traps:
		if traps[k]["owner"] == my_id:
			mine[k] = traps[k]["kind"]
	view.my_traps = mine
	var inv: Dictionary = inventories[my_id]
	hud.set_inventory(inv["items"].map(World.shown_item), inv["case"], inv["gadgets"])
	presenter.present(event)
	for b in bots.values():
		b.on_event(event)
	event_happened.emit(event)


@rpc("authority", "call_local", "reliable")
func game_over(winner: int, reason := "escape") -> void:
	if over:
		return
	over = true
	result = {"winner": winner, "reason": reason}
	for a in agents:
		a.frozen = true
	if _agent_by_id.has(winner):
		_agent_by_id[winner].celebrating = true
		if reason == "escape":
			presenter.note(_agent_by_id[winner], "escaped with the intel")
	var name := ""
	if _agent_by_id.has(winner):
		name = _agent_by_id[winner].display_name
	Sound.music(false)
	Sound.ambience("", 1.5)
	Sound.music_tempo(1.0)
	Sound.play("win" if winner == my_id else "lose")
	if _agent_by_id.has(winner):
		var w: Agent = _agent_by_id[winner]
		if winner == my_id or w.room == watched.room:
			Sound.play("haha", -2.0, false, 0.03, w.voice)
	new_commendations = presenter.file_record(winner, reason)
	hud.show_end(winner, my_id, name, reason, multiplayer.is_server(), presenter.timeline, new_commendations)
