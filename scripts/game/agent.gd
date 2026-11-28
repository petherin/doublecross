extends Node2D
## A player-controlled agent. The tablet that owns it simulates movement and
## streams its state; the other tablet just shows the received state.

## Emitted when the agent gloats (see shout()).
signal taunted
## Walked into a door that's locked to you (the secure room, no KEYCARD).
signal door_locked
## Host: this agent's player wants to use a gadget (see request_gadget()).
signal gadget_requested(gadget: String)
signal room_changed(room: Vector2i)
signal exit_touched
signal search_finished(room: Vector2i, idx: int)
signal trap_finished(info: Dictionary)
signal door_passed(from_room: Vector2i, dir: int)
## Emitted when a knock-out wears off (kind: "BOMB", "SPRING", "WIRE", "SHOCK", "DOWN" or "SLIP").
signal recovered(kind: String)
## Emitted when the agent ducks into a vent (true) or pops out of one (false).
signal vent_moved(entering: bool)

const World = preload("res://scripts/core/world.gd")
const Ui = preload("res://scripts/ui/ui.gd")
const Art = preload("res://scripts/render/art.gd")
const Icons = preload("res://scripts/ui/icons.gd")
const SPEED := 340.0
const RADIUS := 26.0
const SEND_RATE := 1.0 / 20.0
## Other devices' agents are drawn this far (seconds) behind the latest news
## of them, so there's nearly always a pair of updates to glide between,
## even when one goes missing or arrives late. A jittery connection adds to
## it (up to MAX_DELAY).
const INTERP_DELAY := 0.1
const MAX_DELAY := 0.3
## If the next update's late, they carry on the way they were going for up
## to this long (seconds) rather than stopping dead and then jumping.
const MAX_EXTRAPOLATE := 0.15

## Agent height on screen, in pixels, at normal size.
const SPRITE_HEIGHT := 120.0
## How long a knocked-out agent takes to go over before lying flat.
const FALL_TIME := 0.22
## How long the x-ray flicker and sparks last after a shock trap goes off.
const SHOCK_FRY_TIME := 1.3
## How long a slip takes: the skid, feet flying up, and the fall back.
const SLIP_TIME := 0.5
const SPRITE_METRES := 1.95
## How long a smoke bomb hides you, and how long glue slows you (and to what).
const SMOKE_TIME := 8.0
const GLUE_TIME := 6.0
const GLUE_SLOW := 0.3
## How long a taunt's speech bubble stays up.
const TAUNT_TIME := 2.2
## What agents shout when they gloat.
const TAUNTS := [
	"Ha! Too slow!", "Catch me if you can!", "Is that all you've got?", "Nice try, amateur!",
	"Better luck next time!", "You'll never take me alive!", "Mine now!", "Ha ha ha!",
	"Bye-bye!", "Was that a trap? Cute.",
]
## Who you can be: the spy, or one of the other characters (their sprite
## sheets have a second layer, tinted in the player's colour).
const SKINS := ["spy", "alien", "monster", "robot", "gorilla", "ghost", "box"]
## How each character's grunts and cries are pitched (times the seat's voice).
const SKIN_VOICE := {"spy": 1.0, "alien": 1.35, "monster": 0.72, "robot": 0.88, "gorilla": 0.62, "ghost": 1.2,
		"box": 1.08}
static var _meta := {}
static var _sheets := {}
static var _tints := {}
var world: World
var room := Vector2i.ZERO
var facing := 0.0
var moving := false
## Moving at (nearly) full speed: uses the run animation.
var running := false
## Plays the victory animation (set when this agent wins).
var celebrating := false
## Gloating: counts down while the taunt's speech bubble shows (and, while
## standing still, the agent does its victory jig).
var taunt_time := 0.0
var taunt_line := ""
## This device's player's own agent (so it can still see itself in smoke).
var yours := false
## Counts down while hidden by a smoke bomb: rivals don't see you.
var hidden_time := 0.0
## Counts down while stuck in a glue trap: you can barely move.
var glue_time := 0.0
var is_local := false
var move_input := Vector2.ZERO

var display_name := "Agent"
## Which sprite sheet to draw ("crimson" / "cobalt", or a skin: "alien").
var sheet_name := ""
## The seat's colour name ("crimson"...), whatever the character.
var team := ""
## Which character this agent is drawn as (see SKINS).
var skin := "spy"
var accent := Color("ff5a5f")
## Shape that tells agents apart without relying on colour.
var mark := "circle"
## Pitch of this agent's grunts and cries.
var voice := 1.0

## Set by the game: no movement at all (e.g. after the match ends).
var frozen := false
## In first person the player turns the agent, so walking doesn't turn it.
var face_lock := false
## Out of the match (clock ran out or left): no longer drawn or fought.
var out := false
## Their device has dropped out (they may be back): drawn faded, can't be
## hurt, and the clock's stopped.
var away := false
## Remote agents: when (net_clock) the last update arrived from their device.
var heard_at := -1.0
var has_case := false
## Carrying the real KEYCARD (it opens the secure room's doors).
var has_keycard := false
## True while rummaging through furniture (sent to the other tablet too).
var searching := false
var search_progress := 0.0

## Knocked out by a trap: can't move while this counts down.
var ko_time := 0.0
var ko_kind := ""
## 1.0 right after a bomb, fading to 0: blackened with soot and smouldering.
var soot := 0.0
## 1.0 right after slipping in Nacho's mess, fading to 0: smeared in it,
## with flies.
var muck := 0.0
## Combat. hp/darts mirror the host's match state (for drawing).
var hp := 3
var max_hp := 3
var attack_anim := 0.0       # counts down while swinging the cosh
var hurt_time := 0.0         # red flash after being hit
## Can't be hit for a moment after getting back up (flickers).
var protect_time := 0.0
## Index (world.vents) of the vent this agent is crawling through, or -1.
var vent := -1
var _ko_total := 1.0
var _vent_fx := 0.0   # ducking-in animation
var _pop_fx := 0.0    # popping-out animation
var _last_vent := -1
var _knock := Vector2.ZERO   # knock-back velocity

var _busy_kind := ""       # "search" or "trap"
var _trap_info := {}
var _search_time := 0.0
var _search_left := 0.0
var _search_room := Vector2i.ZERO
var _search_idx := -1
var _target := Vector2.ZERO
## Remote agents: recent updates, [sender's time, position], oldest first.
var _snaps: Array = []
## Remote agents: this device's clock minus the sender's (the smallest seen).
var _clock_gap := INF
## Remote agents: how much later than the quickest updates usually arrive.
var _jitter := 0.0
var _walk := 0.0
var _send_timer := 0.0


func configure(p_world: World, p_room: Vector2i, p_local: bool, style: Dictionary) -> void:
	world = p_world
	room = p_room
	is_local = p_local
	position = World.ROOM.get_center()
	_target = position
	display_name = style["name"]
	accent = style["accent"]
	mark = style.get("mark", "circle")
	voice = style.get("voice", 1.0)
	sheet_name = style.get("sheet", "")
	team = sheet_name
	skin = style.get("skin", "spy")
	if skin != "spy":
		if skin in SKINS and _load_meta().get("sheets", {}).has(skin):
			sheet_name = skin
		else:
			skin = "spy"   # (not one this build has)
	voice *= SKIN_VOICE[skin]


func _physics_process(delta: float) -> void:
	if is_local:
		_local_move(delta)
		_send_timer -= delta
		if _send_timer <= 0.0:
			_send_timer = SEND_RATE
			_send_state()
	elif _snaps.is_empty():
		position = position.lerp(_target, minf(1.0, delta * 15.0))
	else:
		var behind := minf(MAX_DELAY, INTERP_DELAY + _jitter * 2.0)
		var p := _interpolated(net_clock() - _clock_gap - behind)
		# Ease out any correction (an update that didn't match the guess).
		position = p if position.distance_to(p) < 2.0 else position.lerp(p, minf(1.0, delta * 25.0))
	if moving or searching:
		_walk += delta * (15.0 if running else 12.0)
	attack_anim = maxf(0.0, attack_anim - delta)
	taunt_time = maxf(0.0, taunt_time - delta)
	hidden_time = maxf(0.0, hidden_time - delta)
	glue_time = maxf(0.0, glue_time - delta)
	_vent_fx = maxf(0.0, _vent_fx - delta)
	_pop_fx = maxf(0.0, _pop_fx - delta)
	if ko_time <= 0.0:
		protect_time = maxf(0.0, protect_time - delta)
	hurt_time = maxf(0.0, hurt_time - delta)
	if ko_time > 0.0:
		ko_time = maxf(0.0, ko_time - delta)
		_walk += delta * 6.0
		if ko_time == 0.0:
			recovered.emit(ko_kind)
	else:
		# Soot and muck wear off a while after you come round.
		soot = maxf(0.0, soot - delta / 10.0)
		muck = maxf(0.0, muck - delta / 30.0)


func knock_out(kind: String, seconds: float) -> void:
	cancel_busy()
	ko_kind = kind
	ko_time = seconds
	_ko_total = seconds
	if kind == "BOMB":
		soot = 1.0
	elif kind == "SLIP":
		muck = 1.0


## Ducks into vent `idx` (the agent is hidden and can't be hit until it
## comes out again).
func enter_vent(idx: int) -> void:
	cancel_busy()
	vent = idx
	_last_vent = idx
	_vent_fx = 0.35
	_send_state()
	vent_moved.emit(true)


## Pops out of vent `idx` in another room.
func exit_vent(idx: int) -> void:
	var v: Dictionary = world.vents[idx]
	vent = -1
	room = v["room"]
	position = v["front"]
	_target = position
	_pop_fx = 0.35
	_send_state()
	room_changed.emit(room)
	vent_moved.emit(false)


func swing() -> void:
	attack_anim = 0.3


## Flinch from a hit coming from direction `from_dir` (floor space).
func hurt(from_dir: Vector2) -> void:
	hurt_time = 0.3
	cancel_busy()
	if is_local:
		_knock = from_dir.normalized() * 700.0


## Back on your feet in `start_room` after being taken out.
func respawn(start_room: Vector2i) -> void:
	room = start_room
	position = World.ROOM.get_center()
	_target = position
	_knock = Vector2.ZERO
	_send_state()
	room_changed.emit(room)


func cancel_busy() -> void:
	if searching:
		searching = false
		search_progress = 0.0
		_busy_kind = ""
		if is_local:
			_send_state()


## Spends `duration` setting a trap; emits trap_finished(info) afterwards.
func start_trap(info: Dictionary, duration: float) -> void:
	start_search(-1, duration)
	_busy_kind = "trap"
	_trap_info = info


## The furniture (index in this room) the agent is busy at, or -1. Other
## devices only know the agent is busy, so it's the nearest piece in reach.
func busy_furniture() -> int:
	if not searching:
		return -1
	if is_local and _search_idx >= 0:
		return _search_idx
	var best := -1
	var best_d := RADIUS + 70.0
	var items: Array = world.furniture(room)
	for i in items.size():
		var r: Rect2 = items[i]["rect"]
		var q := Vector2(clampf(position.x, r.position.x, r.end.x), clampf(position.y, r.position.y, r.end.y))
		if position.distance_to(q) < best_d:
			best_d = position.distance_to(q)
			best = i
	return best


func start_search(idx: int, duration: float) -> void:
	_busy_kind = "search"
	searching = true
	_search_time = duration
	_search_left = duration
	_search_room = room
	_search_idx = idx
	_send_state()


func _local_move(delta: float) -> void:
	if searching:
		_search_left -= delta
		search_progress = 1.0 - _search_left / _search_time
		if _search_left <= 0.0:
			searching = false
			search_progress = 0.0
			_send_state()
			# Clear the busy state *before* emitting: listeners may start a new action.
			var kind := _busy_kind
			_busy_kind = ""
			if kind == "trap":
				trap_finished.emit(_trap_info)
			else:
				search_finished.emit(_search_room, _search_idx)
	var v := move_input.limit_length(1.0) * SPEED * (GLUE_SLOW if glue_time > 0.0 else 1.0)
	if frozen or searching or ko_time > 0.0 or vent >= 0:
		v = Vector2.ZERO
	moving = v.length() > 25.0
	running = v.length() > SPEED * 0.8
	if moving and not face_lock:
		facing = v.angle()
	var p := position + (v + _knock) * delta
	_knock = _knock.move_toward(Vector2.ZERO, 3500.0 * delta)
	p = _resolve_furniture(p)
	p = _resolve_walls(p)
	if p != Vector2.INF:
		position = p


## Keeps the agent inside the room, except through openings. Walking far
## enough into a doorway moves the agent to the neighbouring room and
## returns Vector2.INF to signal that the position was already set.
## Walking into the exit emits `exit_touched` (the game decides what happens).
func _resolve_walls(p: Vector2) -> Vector2:
	var R := World.ROOM
	var c := R.get_center()
	var gap := World.DOOR_HALF - RADIUS
	var through := 20.0
	# [dir, axis (0 = x wall position / 1 = y), wall coordinate, sign pointing outwards]
	var walls := [
		[World.Dir.UP, 1, R.position.y, -1.0],
		[World.Dir.DOWN, 1, R.end.y, 1.0],
		[World.Dir.LEFT, 0, R.position.x, -1.0],
		[World.Dir.RIGHT, 0, R.end.x, 1.0],
	]
	for w in walls:
		var dir: int = w[0]
		var ax: int = w[1]
		var wall: float = w[2]
		var out: float = w[3]
		var other := 1 - ax
		# How far past the "touching the wall" line the agent is trying to go.
		if (p[ax] - (wall - out * RADIUS)) * out <= 0.0:
			continue
		var kind := world.opening(room, dir)
		var in_doorway := absf(position[other] - c[other]) <= gap
		if kind == 1 and not has_keycard and world.locked(room, dir):
			kind = 0   # the secure room: no KEYCARD, no entry
			if in_doorway:
				door_locked.emit()
		if kind != 0 and in_doorway:
			p[other] = clampf(p[other], c[other] - gap, c[other] + gap)
			if (p[ax] - wall) * out > through:
				if kind == 1:
					return _enter(dir)
				p[ax] = wall + out * through
				exit_touched.emit()
		else:
			p[ax] = wall - out * RADIUS
	return p


func _resolve_furniture(p: Vector2) -> Vector2:
	for f in world.furniture(room):
		var r: Rect2 = f["rect"]
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		var d := p - q
		var dist := d.length()
		if dist < RADIUS:
			if dist > 0.001:
				p = q + d / dist * RADIUS
			else:
				p = position
	return p


func _enter(dir: int) -> Vector2:
	door_passed.emit(room, dir)
	room += World.DIR_VEC[dir]
	position = World.entry_point(dir, RADIUS)
	_target = position
	_send_state()
	room_changed.emit(room)
	return Vector2.INF


func _send_state() -> void:
	# (Not while rejoining after a drop, until the host says this is us.)
	if multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0 \
			and is_multiplayer_authority():
		net_state.rpc(room, position, facing, (2 if running else 1) if moving else 0, searching, vent,
				net_clock())


## Seconds of game time on this device: what updates are stamped with.
static func net_clock() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


@rpc("authority", "call_remote", "unreliable_ordered")
func net_state(r: Vector2i, pos: Vector2, f: float, m: int, s: bool, v := -1, t := -1.0) -> void:
	if v != vent:
		# The other tablet's agent went into, or came out of, a vent.
		if v >= 0:
			vent = v
			_vent_fx = 0.35
			vent_moved.emit(true)
		else:
			vent = -1
			room = r
			position = pos
			_snaps.clear()
			_pop_fx = 0.35
			vent_moved.emit(false)
	searching = s
	if r != room:
		# Through a door (or back at the start): jump, don't glide.
		room = r
		position = pos
		_snaps.clear()
	_target = pos
	facing = f
	moving = m > 0
	running = m == 2
	heard_at = net_clock()
	if t >= 0.0:
		_remember(t, pos)


## Files an update stamped `t` by the sender, for drawing a moment later.
func _remember(t: float, pos: Vector2) -> void:
	var gap := net_clock() - t
	# The smallest gap seen is the quickest news gets here. Let it creep up,
	# in case the two clocks drift apart.
	_clock_gap = gap if gap < _clock_gap else _clock_gap + minf(gap - _clock_gap, 0.0005)
	_jitter = lerpf(_jitter, gap - _clock_gap, 0.05)
	if not _snaps.is_empty() and t <= _snaps.back()[0]:
		return
	_snaps.append([t, pos])
	if _snaps.size() > 40:
		_snaps.pop_front()


## Where the sender's agent was at its time `t`, between the updates either
## side; past the newest, a little further the way it was going.
func _interpolated(t: float) -> Vector2:
	while _snaps.size() > 2 and _snaps[1][0] <= t:
		_snaps.pop_front()
	var a: Array = _snaps[0]
	if t <= a[0] or _snaps.size() == 1:
		return a[1] if t <= a[0] else _snaps.back()[1]
	var b: Array = _snaps[1]
	var span: float = b[0] - a[0]
	if t < b[0]:
		return (a[1] as Vector2).lerp(b[1], (t - a[0]) / span)
	if span > 0.25:
		return b[1]   # (a long silence: don't guess)
	var ahead := minf(t - b[0], MAX_EXTRAPOLATE)
	return (b[1] as Vector2) + ((b[1] as Vector2) - a[1]) / span * ahead


## Forgets the updates in hand (their device dropped out, or they jumped).
func forget_updates() -> void:
	_snaps.clear()


## Draws this agent onto the room renderer `ci` (so it can be depth-sorted
## with the furniture), using the Blender-rendered sprite sheet if there is one.
func paint(ci: CanvasItem) -> void:
	if out or (hidden_time > 0.0 and not yours):
		return
	if glue_time > 0.0:
		_paint_glue(ci)
	if _sheet() != null:
		_paint_sprite(ci)


# ---------------------------------------------------------------- sprites


static func _load_meta() -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists("res://assets/sprites/agents.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/agents.json"))
		if parsed is Dictionary:
			_meta = parsed
	return _meta


func _sheet() -> Texture2D:
	if sheet_name == "":
		return null
	if not _sheets.has(sheet_name):
		var m := _load_meta()
		var tex: Texture2D = null
		if m.has("sheets") and m["sheets"].has(sheet_name) and ResourceLoader.exists(m["sheets"][sheet_name]):
			var ct := CanvasTexture.new()
			ct.diffuse_texture = load(m["sheets"][sheet_name])
			# A normal map lets the room's lights shade the agent.
			var normals: Dictionary = m.get("normals", {})
			if normals.has(sheet_name) and ResourceLoader.exists(normals[sheet_name]):
				ct.normal_texture = load(normals[sheet_name])
			tex = ct
		_sheets[sheet_name] = tex
	return _sheets[sheet_name]


## Which animation and frame to show right now. Animations a sheet doesn't
## have fall back to older ones, so older sprite sheets still work.
func _sprite_frame() -> Array:
	var m := _load_meta()
	var anims: Dictionary = m["anims"]
	var knocked := _knocked_frame(anims)
	if not knocked.is_empty():
		return knocked
	if attack_anim > 0.0:
		return ["swing", int(clampf(1.0 - attack_anim / 0.3, 0.0, 0.999) * 4.0)]
	if searching and _busy_kind == "trap" and anims.has("trap"):
		return ["trap", int(_walk * 0.8) % int(anims["trap"]["count"])]
	if searching:
		return ["search", int(_walk * 0.6) % 4]
	if (celebrating or (taunt_time > 0.0 and not moving)) and m["anims"].has("victory"):
		return ["victory", int(Time.get_ticks_msec() / 110) % int(m["anims"]["victory"]["count"])]
	if moving:
		var anim := "run" if running and m["anims"].has("run") else "walk"
		var n: int = m["anims"][anim]["count"]
		return [anim, int(fposmod(_walk, TAU) / TAU * n) % n]
	return ["idle", int(Time.get_ticks_msec() / 700) % 2]


## The frame while hurt or knocked out, or [] if neither.
func _knocked_frame(anims: Dictionary) -> Array:
	var now := Time.get_ticks_msec()
	var ko := ko_time > 0.0
	if ko and ko_kind == "SLIP":
		# Feet out from under you, then flat on your back.
		return ["hurt", 0] if _ko_total - ko_time < SLIP_TIME else ["down", int(anims["down"]["count"]) - 1]
	if ko and ko_kind == "DOWN":
		# Going over, then flat on the floor.
		var last := int(anims["down"]["count"]) - 1
		return ["down", 0 if _ko_total - ko_time < FALL_TIME else last]
	if ko and ko_kind != "SHOCK" and anims.has("dizzy"):
		return ["dizzy", int(now / 260) % int(anims["dizzy"]["count"])]
	if hurt_time > 0.0 or ko:
		return ["hurt", int(now / 120) % int(anims["hurt"]["count"])]
	return []


## The player-colour layer of this agent's sprite atlas (the same layout),
## to draw over it tinted in the agent's colour; null for the spies.
func tint_sheet() -> Texture2D:
	if not _tints.has(sheet_name):
		var m := _load_meta()
		var tex: Texture2D = null
		var tints: Dictionary = m.get("tints", {})
		if tints.has(sheet_name) and ResourceLoader.exists(tints[sheet_name]):
			var ct := CanvasTexture.new()
			ct.diffuse_texture = load(tints[sheet_name])
			var normals: Dictionary = m.get("normals", {})
			if normals.has(sheet_name) and ResourceLoader.exists(normals[sheet_name]):
				ct.normal_texture = load(normals[sheet_name])
			tex = ct
		_tints[sheet_name] = tex
	return _tints[sheet_name]


## Where atlas rect `r` is in the player-colour layer (which is smaller).
static func tint_region(r: Rect2) -> Rect2:
	var k: float = _load_meta().get("tint_scale", 1.0)
	return Rect2(r.position * k, r.size * k)


## The side-on crawling strip for the air-duct cut-away.
func crawl_sheet_path() -> String:
	var path := "res://assets/sprites/crawl_%s_%s.png" % [skin, team]
	if skin == "spy" or not ResourceLoader.exists(path):
		path = "res://assets/sprites/crawl_%s.png" % team
	return path


## This agent's sprite atlas (with its normal map), for other views.
func sprite_sheet() -> Texture2D:
	return _sheet()


## The current animation frame as seen from a camera at floor point (cx, cy),
## for the first-person view: { region (atlas rect), scale (game units per
## atlas pixel), centre (frame centre relative to the feet, in atlas pixels) }.
func frame_for_view(cx: float, cy: float) -> Dictionary:
	var m := _load_meta()
	var dirs: int = m["directions"]
	var fr := _sprite_frame()
	var anim: Dictionary = m["anims"][fr[0]]
	# The sheets were rendered for the isometric camera, which looks along
	# floor angle 225 degrees; pick the frame showing the same side of the
	# agent as this camera would see.
	var view := atan2(position.y - cy, position.x - cx)
	var d := posmod(int(round((facing - view + deg_to_rad(225.0)) / (TAU / dirs))), dirs)
	var fid: int = d * int(m["frames_per_direction"]) + int(anim["start"]) + int(fr[1])
	var r: Array = m["rects"][sheet_name][fid]
	var size := Vector2(r[2], r[3])
	var anchor := Vector2(m["anchor"][0], m["anchor"][1])
	return {
		"region": Rect2(r[0], r[1], r[2], r[3]),
		"scale": SPRITE_HEIGHT / (SPRITE_METRES * float(m["pixels_per_metre"])),
		"centre": -anchor + Vector2(r[4], r[5]) + size / 2.0,
	}


func _paint_sprite(ci: CanvasItem) -> void:
	if vent >= 0 and _vent_fx <= 0.0:
		return
	var m := _load_meta()
	var tex := _sheet()
	var dirs: int = m["directions"]
	var anchor := Vector2(m["anchor"][0], m["anchor"][1])
	var scale_f := SPRITE_HEIGHT / (SPRITE_METRES * float(m["pixels_per_metre"]))
	var foot := World.iso(position)
	var squash := 1.0
	if vent >= 0 and _vent_fx > 0.0:
		# Ducking into the vent: shrink down towards the grille.
		var k := 1.0 - _vent_fx / 0.35
		var v: Dictionary = world.vents[vent]
		var mouth: Vector2 = v["front"] + (Vector2(0, -60) if v["dir"] == World.Dir.UP else Vector2(-60, 0))
		foot = foot.lerp(World.iso(mouth, 12.0), k)
		squash = 1.0 - 0.75 * k
	elif _pop_fx > 0.0:
		squash = 1.0 - 0.5 * (_pop_fx / 0.35)
	var ko := ko_time > 0.0
	var ko_age := _ko_total - ko_time
	if ko and ko_kind == "SPRING" and ko_age < 0.9:
		foot.y -= sin(ko_age / 0.9 * PI) * 160.0
	var slip_tilt := 0.0
	if ko and ko_kind == "SLIP" and ko_age < SLIP_TIME:
		# Skids on, goes up, and topples over backwards.
		var k := ko_age / SLIP_TIME
		var ahead := World.floor_to_screen_dir(Vector2.from_angle(facing))
		foot += ahead * k * 30.0
		foot.y -= sin(k * PI) * 34.0
		slip_tilt = -signf(ahead.x if absf(ahead.x) > 0.05 else 1.0) * 1.4 * k
	# Electrocuted: the agent judders about and every other instant shows as
	# an x-ray, skeleton and all.
	var zapped := ko and ko_kind == "SHOCK" and ko_age < SHOCK_FRY_TIME
	var xray := false
	if zapped:
		var now := Time.get_ticks_msec() / 1000.0
		foot += Vector2(sin(now * 97.0) * 4.0, cos(now * 83.0) * 3.0)
		xray = int(now * 16.0) % 2 == 0

	# Shadow and team ring on the floor.
	ci.draw_set_transform(World.iso(position), 0.0, Vector2(1.0, 0.5))
	ci.draw_texture_rect(Art.soft(), Rect2(-40, -40, 80, 80), false, Color(0, 0, 0, 0.7))
	ci.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 40, Color(accent, 0.6), 3.0, true)

	var fr := _sprite_frame()
	var anim: Dictionary = m["anims"][fr[0]]
	var d := posmod(int(round(facing / (TAU / dirs))), dirs)
	# Tightly packed atlas: each frame is trimmed, so draw it at its offset.
	var fid: int = d * int(m["frames_per_direction"]) + int(anim["start"]) + int(fr[1])
	var r: Array = m["rects"][sheet_name][fid]
	var region := Rect2(r[0], r[1], r[2], r[3])
	var offset := Vector2(r[4], r[5])
	# Dizzy wobble while knocked out by a trap.
	var tilt := sin(_walk * 1.3) * 0.18 if ko and ko_kind not in ["DOWN", "SLIP"] and not zapped else 0.0
	if ko and ko_kind == "SLIP":
		tilt = slip_tilt
	var tint := Color.WHITE
	if zapped:
		tint = Color(0.02, 0.03, 0.05) if xray else Color(0.8, 0.97, 1.0)
	if soot > 0.0:
		tint = tint.lerp(Color(0.28, 0.25, 0.23), minf(1.0, soot * 1.4))
	if muck > 0.0:
		tint = tint.lerp(Color(0.5, 0.33, 0.16), minf(0.55, muck * 0.7))
	if hurt_time > 0.0:
		tint = tint.lerp(Color(1.0, 0.45, 0.45), hurt_time / 0.3)
	if protect_time > 0.0 and ko_time <= 0.0:
		tint.a = 0.35 if int(Time.get_ticks_msec() / 90) % 2 == 0 else 0.85
	if away:
		tint.a *= 0.4
	if hidden_time > 0.0:
		tint.a *= 0.35   # (only you see yourself in the smoke)
	ci.draw_set_transform(foot, tilt, Vector2(scale_f, scale_f * squash))
	ci.draw_texture_rect_region(tex, Rect2(-anchor + offset, region.size), region, tint)
	var tint_tex := tint_sheet()
	if tint_tex != null:
		# The character's player-colour parts (suit, coat, paintwork).
		ci.draw_texture_rect_region(tint_tex, Rect2(-anchor + offset, region.size), tint_region(region), tint * accent)
	if xray:
		_paint_skeleton(ci)
	if has_case and not searching and attack_anim <= 0.0 and not ko:
		# The briefcase, carried at the side.
		var side := Vector2.from_angle(facing + PI / 2)
		var hand := World.floor_to_screen_dir(side) * 26.0 / scale_f + Vector2(0, -52.0 / scale_f)
		ci.draw_set_transform(foot + hand * scale_f, 0.0, Vector2.ONE)
		ci.draw_rect(Rect2(-10, -2, 20, 14), Color("7a5238"))
		ci.draw_rect(Rect2(-10, -2, 20, 3), Color("946645"))
		ci.draw_rect(Rect2(-2, 0, 4, 3), Color("e8c25a"))
		ci.draw_rect(Rect2(-10, -2, 20, 14), Color(0, 0, 0, 0.6), false, 1.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if vent >= 0:
		return
	_paint_overlays(ci, foot, ko, SPRITE_HEIGHT + 24.0 if not (ko and ko_kind in ["DOWN", "SLIP"]) else 50.0)


## Asks the host to use a gadget (sent to the host's copy of this agent).
@rpc("any_peer", "call_local", "reliable")
func request_gadget(gadget: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and (from <= 1 or from == get_multiplayer_authority()):
		gadget_requested.emit(gadget)


## A sticky yellow puddle round the feet, with strings of glue.
func _paint_glue(ci: CanvasItem) -> void:
	var foot := World.iso(position)
	var a := minf(1.0, glue_time)
	ci.draw_set_transform(foot, 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, 46.0, Color(0.95, 0.82, 0.25, 0.75 * a))
	ci.draw_circle(Vector2(-14, -6), 18.0, Color(1.0, 0.95, 0.6, 0.6 * a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 3:
		var x := -12.0 + i * 12.0
		ci.draw_line(foot + Vector2(x, 0), foot + Vector2(x * 0.6, -18.0 - 6.0 * sin(_walk + i)),
				Color(0.95, 0.85, 0.3, 0.7 * a), 2.0)


## Gloats on every device: line `line` of TAUNTS. Only the agent's own
## device (or the host, for bots) may make it.
@rpc("any_peer", "call_local", "reliable")
func shout(line: int) -> void:
	var from := multiplayer.get_remote_sender_id()
	if (from > 1 and from != get_multiplayer_authority()) or out:
		return
	taunt(TAUNTS[posmod(line, TAUNTS.size())])
	taunted.emit()


## Gloats: `line` in a speech bubble for a couple of seconds.
func taunt(line: String) -> void:
	taunt_line = line
	taunt_time = TAUNT_TIME


func _paint_bubble(ci: CanvasItem, at: Vector2, text: String, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var size := int(17 * Ui.scale())
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Rect2(at + Vector2(-w / 2.0 - 10.0, -size - 8.0), Vector2(w + 20.0, size + 14.0))
	var paper := Color(0.97, 0.95, 0.9, 0.95 * alpha)
	ci.draw_rect(box.grow(2.0), Color(0, 0, 0, 0.7 * alpha))
	ci.draw_rect(box, paper)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, 6), at + Vector2(6, 6), at + Vector2(-2, 18)]), paper)
	ci.draw_string(font, Vector2(box.position.x + 10.0, box.end.y - 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			Color(0.7, 0.08, 0.12, alpha))


## Name tag, health pips, smoke, dizzy stars and the search bubble.
## Muck all over (lying down: along the body), a stink rising and a few
## flies buzzing round.
func _paint_muck(ci: CanvasItem, foot: Vector2, lying: bool) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var a := minf(1.0, muck * 1.5)
	var spots := [Vector2(-9, -30), Vector2(7, -52), Vector2(-4, -78), Vector2(10, -96), Vector2(-12, -60)]
	for i in spots.size():
		var p: Vector2 = spots[i]
		if lying:
			p = Vector2(p.y * 0.45, -12.0 + p.x * 0.6)
		ci.draw_circle(foot + p, 6.0 - i * 0.6, Color(0.3, 0.18, 0.07, 0.85 * a))
		ci.draw_circle(foot + p + Vector2(-1.5, -1.5), 2.0, Color(0.6, 0.42, 0.22, 0.6 * a))
	var top := -30.0 if lying else -112.0
	for k in 3:
		var life := fmod(now * 0.5 + k * 0.33, 1.0)
		var pts := PackedVector2Array()
		for j in 6:
			pts.append(foot + Vector2(-14.0 + k * 14.0 + sin(now * 3.0 + j + k) * 4.0, top - life * 40.0 - j * 5.0))
		ci.draw_polyline(pts, Color(0.7, 0.85, 0.45, 0.55 * (1.0 - life) * a), 2.0, true)
	for f in 3:
		var ang := now * (5.0 + f * 1.7) + f * 2.1
		var fp := foot + Vector2(cos(ang) * (22.0 + f * 6.0), top + 20.0 + sin(ang * 1.3) * 12.0)
		ci.draw_circle(fp, 2.2, Color(0.05, 0.05, 0.05, a))
		var flap := 2.5 if int(now * 30.0 + f) % 2 == 0 else 1.2
		ci.draw_circle(fp + Vector2(-2, -flap), 1.6, Color(0.85, 0.9, 1.0, 0.6 * a))
		ci.draw_circle(fp + Vector2(2, -flap), 1.6, Color(0.85, 0.9, 1.0, 0.6 * a))


## The cartoon x-ray: bones drawn over the blacked-out sprite, in sprite
## units (the caller has set the transform so 0,0 is the feet).
func _paint_skeleton(ci: CanvasItem) -> void:
	var bone := Color(0.95, 1.0, 1.0)
	var glow := Color(0.6, 0.9, 1.0, 0.45)
	var w := 4.0
	# Skull: dome, sockets, grin.
	var skull := Vector2(0, -124)
	ci.draw_circle(skull, 19.0, glow)
	ci.draw_circle(skull, 15.0, bone)
	ci.draw_rect(Rect2(skull + Vector2(-9, 8), Vector2(18, 10)), bone)
	ci.draw_circle(skull + Vector2(-6, -2), 4.0, Color(0.02, 0.03, 0.05))
	ci.draw_circle(skull + Vector2(6, -2), 4.0, Color(0.02, 0.03, 0.05))
	for i in 4:
		ci.draw_line(skull + Vector2(-7 + i * 4.5, 11), skull + Vector2(-7 + i * 4.5, 18), Color(0.02, 0.03, 0.05), 1.5)
	# Spine and ribs.
	ci.draw_line(Vector2(0, -106), Vector2(0, -52), bone, w)
	for i in 4:
		var y := -98.0 + i * 11.0
		ci.draw_arc(Vector2(0, y + 10), 15.0 - i * 1.5, PI * 1.1, PI * 1.9, 10, bone, 3.0, true)
	# Pelvis.
	ci.draw_arc(Vector2(0, -46), 12.0, PI, TAU, 10, bone, w, true)
	# Arms (out to the sides, as in the hurt pose) and legs.
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 14, -100)
		var el := Vector2(side * 34, -84)
		var hand := Vector2(side * 44, -62)
		ci.draw_line(sh, el, bone, w)
		ci.draw_line(el, hand, bone, w)
		ci.draw_circle(hand, 4.0, bone)
		var hip := Vector2(side * 8, -46)
		var knee := Vector2(side * 12, -24)
		var foot_b := Vector2(side * 14, -2)
		ci.draw_line(hip, knee, bone, w)
		ci.draw_line(knee, foot_b, bone, w)
		ci.draw_line(foot_b, foot_b + Vector2(side * 8, 0), bone, w)


func _paint_overlays(ci: CanvasItem, foot: Vector2, ko: bool, top := 104.0) -> void:
	# Name tag (unflipped)
	var font := ThemeDB.fallback_font
	var size := int(16 * Ui.scale())
	var tag := display_name + ("  · NO SIGNAL" if away else "")
	var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, foot + Vector2(-w / 2 + 9, -top), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, size, accent)
	Icons.mark(ci, mark, foot + Vector2(-w / 2 - 5, -top - size * 0.33), 6.0 * Ui.scale(), accent)
	for i in max_hp:
		var pip := foot + Vector2((i - (max_hp - 1) / 2.0) * 12.0, -top + 6.0)
		ci.draw_circle(pip, 4.0, Color(0, 0, 0, 0.6))
		ci.draw_circle(pip, 3.0, accent if i < hp else Color(1, 1, 1, 0.15))

	if taunt_time > 0.0 and taunt_line != "":
		_paint_bubble(ci, foot + Vector2(0, -top - 30.0), taunt_line, minf(1.0, taunt_time * 3.0))

	# Smeared in Nacho's mess: brown splodges, a green whiff and flies.
	if muck > 0.05:
		_paint_muck(ci, foot, ko and ko_kind == "SLIP")

	# Smouldering: smoke wisps curl up and the odd ember glows.
	if soot > 0.05:
		var now := Time.get_ticks_msec() / 1000.0
		for i in 5:
			var life := fmod(now * 0.8 + i * 0.2, 1.0)
			var wp := foot + Vector2(sin(now * 2.0 + i * 1.7) * 10.0 + (i - 2) * 6.0, -60.0 - life * 70.0)
			ci.draw_circle(wp, 5.0 + life * 9.0, Color(0.35, 0.33, 0.32, (1.0 - life) * 0.45 * soot))
		for i in 3:
			var flick := 0.5 + 0.5 * sin(now * 9.0 + i * 2.3)
			ci.draw_circle(foot + Vector2(-8 + i * 8, -40 - i * 9), 1.8, Color(1.0, 0.55, 0.1, flick * soot))

	# Sparks crawling over a shocked agent.
	if ko and ko_kind == "SHOCK" and _ko_total - ko_time < SHOCK_FRY_TIME:
		var now := Time.get_ticks_msec() / 1000.0
		var frame := floorf(now * 30.0)
		for i in 5:
			var y := -20.0 - i * 20.0
			var pts := PackedVector2Array()
			for k in 6:
				pts.append(foot + Vector2(-30.0 + k * 12.0 + sin(frame * 2.1 + i + k * 7.0) * 6.0,
						y + sin(frame * 3.3 + i * 5.0 + k * 2.0) * 7.0))
			ci.draw_polyline(pts, Color(0.8, 0.97, 1.0, 0.85), 2.0, true)
		return

	# Dizzy stars while knocked out
	if ko:
		for i in 4:
			var a := _walk * 1.5 + i * TAU / 4.0
			var sp := foot + Vector2(cos(a) * 26.0, -top + 2.0 + sin(a) * 8.0)
			_star(ci, sp, 7.0, Color("ffd23f"))

	# Thought bubble while searching (with a progress ring for your own agent)
	if searching:
		var b := foot + Vector2(30, -top - 24.0)
		ci.draw_circle(foot + Vector2(18, -top), 3.0, Color.WHITE)
		ci.draw_circle(b, 17.0, Color.WHITE)
		if is_local:
			ci.draw_arc(b, 21.0, -PI / 2, -PI / 2 + TAU * search_progress, 32, accent, 4.0, true)
		var q := "?"
		var qw := font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		ci.draw_string(font, b + Vector2(-qw / 2, 8), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("15171c"))


static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI / 2 + i * TAU / 10.0) * rr)
	ci.draw_colored_polygon(pts, col)
