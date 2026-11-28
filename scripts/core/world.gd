extends RefCounted
## The secret base: a grid of rooms with furniture, generated from a seed.
## Every device generates the same base from the same seed and player
## count, so only those need to be sent over the network. The base grows
## with the number of agents: 3x3 rooms for two, 4x3 for three, 4x4 for four.

enum Dir { UP, DOWN, LEFT, RIGHT }
const MAX_PLAYERS := 4
## Base size (columns, rows) by number of agents.
const SIZES := {2: Vector2i(3, 3), 3: Vector2i(4, 3), 4: Vector2i(4, 4)}
## Walkable floor area of a room, in screen pixels (viewport is 1280x800).
const ROOM := Rect2(100, 110, 1080, 640)
const WALL := 40.0
const DOOR_HALF := 75.0

## Isometric projection. Gameplay happens on a flat floor (ROOM, in floor
## units); these turn floor positions + height into screen positions.
## Floor "up" (towards the UP door) points to the upper-right of the screen.
const ISO_K := 0.68
const WALL_H := 110.0
const ISO_ORIGIN := Vector2(640.0 - (1080.0 - 640.0) * 0.68 * 0.5, 60.0 + 110.0 + 20.0)

const DIR_VEC := {
	Dir.UP: Vector2i(0, -1),
	Dir.DOWN: Vector2i(0, 1),
	Dir.LEFT: Vector2i(-1, 0),
	Dir.RIGHT: Vector2i(1, 0),
}
const OPPOSITE := {Dir.UP: Dir.DOWN, Dir.DOWN: Dir.UP, Dir.LEFT: Dir.RIGHT, Dir.RIGHT: Dir.LEFT}

const ROOM_NAMES := [
	"Command Centre", "Comms Array", "Armoury", "Laboratory", "Reactor Core",
	"Server Vault", "Hangar Bay", "Briefing Room", "Detention Block",
	"Archives", "Cipher Room", "Motor Pool", "Infirmary", "Situation Room",
	"Cryo Lab", "Mess Hall",
]
const ROOM_TINTS := [
	Color("3fd0ff"), Color("ff6b3d"), Color("7dff6b"), Color("c86bff"),
	Color("ffd23f"), Color("3dffc8"), Color("ff3f8e"), Color("6b8cff"), Color("ff9f3f"),
	Color("b4ff3f"), Color("3f8eff"), Color("ff5ad2"), Color("5affe6"), Color("ffb36b"),
	Color("9a7dff"), Color("ff7d7d"),
]

## Furniture footprint when standing against the top or bottom wall.
const TYPES := {
	"desk": Vector2(150, 70),
	"console": Vector2(180, 60),
	"cabinet": Vector2(70, 60),
	"locker": Vector2(110, 50),
	"crate": Vector2(80, 80),
	"shelf": Vector2(160, 45),
	"safe": Vector2(75, 75),
	"plant": Vector2(55, 55),
	"rack": Vector2(140, 40),
	"sofa": Vector2(170, 70),
	"kennel": Vector2(100, 80),
}
const WALL_TYPES := ["desk", "console", "cabinet", "locker", "shelf", "safe", "plant", "rack", "sofa"]
## Front walls (bottom/right) sit nearest the camera, so only low furniture
## goes there; tall pieces would hide the agents behind them.
const FRONT_TYPES := ["desk", "crate", "safe", "plant", "sofa", "console"]
const FREE_TYPES := ["crate", "desk", "plant", "crate"]

const INTEL := ["PASSPORT", "CASH", "MICROFILM", "KEYCARD"]
const BRIEFCASE := "BRIEFCASE"
## Gadgets go on your tool belt (they don't count towards the carry limit).
const GADGETS := ["WIRE CUTTERS", "EXTINGUISHER", "TOOLKIT", "RUBBER GLOVES"]
## Trap -> the gadget that defuses it.
## Trap -> the gadget that defuses it (glue has none: it only slows you down).
const TRAPS := {"BOMB": "EXTINGUISHER", "SPRING": "TOOLKIT", "WIRE": "WIRE CUTTERS", "SHOCK": "RUBBER GLOVES",
		"GLUE": ""}
const TRAP_NAMES := {"BOMB": "BOMB", "SPRING": "SPRING TRAP", "WIRE": "TRIPWIRE", "SHOCK": "SHOCK TRAP",
		"GLUE": "GLUE TRAP"}
## Gadgets you use when you choose: a smoke bomb hides you, a bug lets you
## watch a room from anywhere. One of each per base.
const SMOKE := "SMOKE BOMB"
const BUG := "BUG"
const ACTIVE_GADGETS := [SMOKE, BUG]
## A fake piece of intel. Whoever finds it thinks it's one they're missing,
## until they try to leave with it. In someone's hands it's "DECOY:<intel>".
const DECOY := "DECOY"
## The intel that opens the secure room's doors.
const KEYCARD := "KEYCARD"
## Traps that hide in furniture (the tripwire goes across a doorway instead).
const FURNITURE_TRAPS := ["BOMB", "SPRING", "SHOCK", "GLUE"]

const VENT_HALF := 34.0
var seed_value := 0
var players := 2
## How many briefcases are hidden (usually one fewer than there are agents).
var briefcases := 1
var cols := 3
var rows := 3
## The one room with a way out, and which (outer, back) wall it's on.
var exit_room := Vector2i(1, 0)
var exit_dir: int = Dir.UP
## Starting contents of the furniture: furniture_key -> item name.
var hidden := {}
## Nacho's kennel: the one in the base, as [room, furniture index].
var kennel := [Vector2i(-1, -1), -1]
## Air-vent shortcuts: { room, dir (UP/LEFT wall), along (x or y on that
## wall), front (floor point to stand at), link (index of the partner vent) }.
var vents: Array = []
## The secure room: its doors only let in an agent carrying the KEYCARD
## (anyone may leave, and vents still lead in). (-1, -1) if there isn't one.
var secure_room := Vector2i(-1, -1)
## Vector2i -> { "name": String, "tint": Color, "furniture": Array[Dictionary] }
var rooms := {}


## `cases`: how many briefcases to hide (-1: one fewer than the agents);
## `secure`: whether one room is locked (see secure_room).
func _init(seed_in: int, player_count := 2, cases := -1, secure := true) -> void:
	seed_value = seed_in
	players = clampi(player_count, 2, MAX_PLAYERS)
	briefcases = players - 1 if cases < 0 else clampi(cases, 1, players - 1)
	cols = SIZES[players].x
	rows = SIZES[players].y
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_in
	var names := _shuffled(ROOM_NAMES, rng)
	var tints := _shuffled(ROOM_TINTS, rng)
	var i := 0
	for y in rows:
		for x in cols:
			rooms[Vector2i(x, y)] = {
				"name": names[i],
				"tint": tints[i],
				"furniture": _make_furniture(rng),
			}
			i += 1
	# The exit is on a back (upper) outer wall so it's always in view,
	# and never in a starting room.
	var starts := start_rooms()
	var exits := []
	for x in range(1, cols):
		if not Vector2i(x, 0) in starts:
			exits.append([Vector2i(x, 0), Dir.UP])
	for y in range(1, rows):
		if not Vector2i(0, y) in starts:
			exits.append([Vector2i(0, y), Dir.LEFT])
	var e: Array = exits[rng.randi_range(0, exits.size() - 1)]
	exit_room = e[0]
	exit_dir = e[1]
	_place_kennel(rng)
	_hide_items(rng)
	_place_vents(rng)
	if secure:
		_secure_a_room()


## Where each agent starts: opposite corners first, then the other two.
func start_rooms() -> Array:
	var corners := [Vector2i(0, 0), Vector2i(cols - 1, rows - 1), Vector2i(cols - 1, 0), Vector2i(0, rows - 1)]
	return corners.slice(0, players)


func has_door(room: Vector2i, dir: int) -> bool:
	var n: Vector2i = room + DIR_VEC[dir]
	return n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows


func is_exit(room: Vector2i, dir: int) -> bool:
	return room == exit_room and dir == exit_dir


## Whether the door from `room` in direction `dir` leads into the secure
## room (and so needs the KEYCARD).
func locked(room: Vector2i, dir: int) -> bool:
	return secure_room.x >= 0 and room != secure_room and room + DIR_VEC[dir] == secure_room


## Picks the secure room (with its own dice, so the rest of the base is the
## same either way): not a start room, the exit or Nacho's, and holding a
## piece of intel, which is never the KEYCARD that opens it.
func _secure_a_room() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["secure", seed_value])
	var starts := start_rooms()
	var options := []
	for r in rooms:
		if not r in starts and r != exit_room and r != kennel[0]:
			options.append(r)
	options.sort()
	if options.is_empty():
		return
	secure_room = options[rng.randi_range(0, options.size() - 1)]
	var inside := hidden.keys().filter(func(k): return _room_of_key(k) == secure_room)
	var outside := hidden.keys().filter(func(k): return _room_of_key(k) != secure_room)
	outside.sort()
	# The KEYCARD goes outside, swapped for something that isn't intel.
	for k in inside:
		if hidden[k] == KEYCARD:
			for o in outside:
				if not hidden[o] in INTEL:
					hidden[k] = hidden[o]
					hidden[o] = KEYCARD
					break
	# And something worth the trouble goes in.
	if not inside.any(func(k): return hidden[k] in INTEL):
		var prize := ""
		for o in outside:
			if hidden[o] in INTEL and hidden[o] != KEYCARD:
				prize = o
				break
		var spot: String = inside[0] if not inside.is_empty() else furniture_key(secure_room, 0)
		if prize != "":
			var was = hidden.get(spot)
			hidden[spot] = hidden[prize]
			if was == null:
				hidden.erase(prize)
			else:
				hidden[prize] = was


static func _room_of_key(key: String) -> Vector2i:
	var p := key.split(",")
	return Vector2i(int(p[0]), int(p[1]))


## 0 = solid wall, 1 = door to another room, 2 = the exit.
func opening(room: Vector2i, dir: int) -> int:
	if has_door(room, dir):
		return 1
	if is_exit(room, dir):
		return 2
	return 0


static func furniture_key(room: Vector2i, idx: int) -> String:
	return "%d,%d,%d" % [room.x, room.y, idx]


## One key per doorway, the same from both sides of it.
static func door_key(room: Vector2i, dir: int) -> String:
	if dir == Dir.UP or dir == Dir.LEFT:
		room += DIR_VEC[dir]
		dir = OPPOSITE[dir]
	return "D%d,%d,%d" % [room.x, room.y, dir]


func furniture(room: Vector2i) -> Array:
	return rooms[room]["furniture"]


## Where a player appears after walking through a door in direction `dir`.
static func entry_point(dir: int, radius: float) -> Vector2:
	var c := ROOM.get_center()
	match dir:
		Dir.UP: return Vector2(c.x, ROOM.end.y - radius - 6)
		Dir.DOWN: return Vector2(c.x, ROOM.position.y + radius + 6)
		Dir.LEFT: return Vector2(ROOM.end.x - radius - 6, c.y)
		_: return Vector2(ROOM.position.x + radius + 6, c.y)


## Floor position (room coordinates) + height above the floor -> screen.
static func iso(p: Vector2, z := 0.0) -> Vector2:
	var u := p.x - ROOM.position.x
	var v := p.y - ROOM.position.y
	return ISO_ORIGIN + Vector2((u - v) * ISO_K, (u + v) * ISO_K * 0.5 - z)


## Converts a direction the player pushes on screen into a floor direction,
## so "up on the joystick" always means "up the screen".
static func screen_to_floor_dir(s: Vector2) -> Vector2:
	if s == Vector2.ZERO:
		return Vector2.ZERO
	var d := Vector2(s.x + 2.0 * s.y, 2.0 * s.y - s.x) * 0.5
	return d.normalized() * minf(s.length(), 1.0)


## Floor direction -> screen direction (for choosing which way a sprite faces).
static func floor_to_screen_dir(d: Vector2) -> Vector2:
	return Vector2(d.x - d.y, (d.x + d.y) * 0.5)


func _make_furniture(rng: RandomNumberGenerator) -> Array:
	var slots := []
	for x in [230.0, 410.0, 870.0, 1050.0]:
		slots.append({"wall": "top", "c": x})
		slots.append({"wall": "bottom", "c": x})
	for y in [230.0, 630.0]:
		slots.append({"wall": "left", "c": y})
		slots.append({"wall": "right", "c": y})
	slots.append({"wall": "free", "c": Vector2(400, 430)})
	slots.append({"wall": "free", "c": Vector2(880, 430)})
	slots = _shuffled(slots, rng)

	var want := rng.randi_range(4, 6)
	var out := []
	for s in slots:
		if out.size() >= want:
			break
		var pool: Array = WALL_TYPES
		if s["wall"] == "free":
			pool = FREE_TYPES
		elif s["wall"] == "bottom" or s["wall"] == "right":
			pool = FRONT_TYPES
		var t: String = pool[rng.randi_range(0, pool.size() - 1)]
		var sz: Vector2 = TYPES[t]
		var r: Rect2
		match s["wall"]:
			"top": r = Rect2(s["c"] - sz.x / 2, ROOM.position.y, sz.x, sz.y)
			"bottom": r = Rect2(s["c"] - sz.x / 2, ROOM.end.y - sz.y, sz.x, sz.y)
			"left": r = Rect2(ROOM.position.x, s["c"] - sz.x / 2, sz.y, sz.x)
			"right": r = Rect2(ROOM.end.x - sz.y, s["c"] - sz.x / 2, sz.y, sz.x)
			_: r = Rect2(s["c"] - sz / 2, sz)
		var clash := false
		for f in out:
			if (f["rect"] as Rect2).grow(14).intersects(r):
				clash = true
				break
		if not clash:
			out.append({"type": t, "rect": r, "wall": s["wall"], "detail": rng.randi()})
	return out


## Hides each intel item and the briefcase in a different room.
## Pairs of vents joining rooms that are at least two rooms apart.
func _place_vents(rng: RandomNumberGenerator) -> void:
	var all_rooms: Array = _shuffled(rooms.keys(), rng)
	var used := {}
	var pairs := 0
	for a in all_rooms:
		if pairs >= rooms.size() / 3:
			break
		if used.has(a):
			continue
		var partners := []
		for b in all_rooms:
			if not used.has(b) and absi(a.x - b.x) + absi(a.y - b.y) >= 2:
				partners.append(b)
		for b in partners:
			var va := _vent_spot(a, rng)
			var vb := _vent_spot(b, rng)
			if va.is_empty() or vb.is_empty():
				continue
			va["link"] = vents.size() + 1
			vb["link"] = vents.size()
			vents.append(va)
			vents.append(vb)
			used[a] = true
			used[b] = true
			pairs += 1
			break


## A clear stretch of back wall for a vent in `room`, or {} if there isn't one.
func _vent_spot(room: Vector2i, rng: RandomNumberGenerator) -> Dictionary:
	var c := ROOM.get_center()
	var options := []
	for dir in [Dir.UP, Dir.LEFT]:
		var lo := ROOM.position.x if dir == Dir.UP else ROOM.position.y
		var hi := ROOM.end.x if dir == Dir.UP else ROOM.end.y
		var mid := c.x if dir == Dir.UP else c.y
		var a := lo + 70.0
		while a < hi - 70.0:
			if absf(a - mid) > DOOR_HALF + VENT_HALF + 30.0:
				var front := Vector2(a, ROOM.position.y + 60) if dir == Dir.UP else Vector2(ROOM.position.x + 60, a)
				var clear := Rect2(front - Vector2(VENT_HALF + 10, 60), Vector2(VENT_HALF * 2 + 20, 120)) if dir == Dir.UP \
					else Rect2(front - Vector2(60, VENT_HALF + 10), Vector2(120, VENT_HALF * 2 + 20))
				var blocked := false
				for f in rooms[room]["furniture"]:
					if (f["rect"] as Rect2).grow(8).intersects(clear):
						blocked = true
						break
				if not blocked:
					options.append({"room": room, "dir": dir, "along": a, "front": front})
			a += 40.0
	if options.is_empty():
		return {}
	return options[rng.randi_range(0, options.size() - 1)]


## The vent in `room` that `p` is standing at, or -1.
func vent_near(room: Vector2i, p: Vector2, reach := 70.0) -> int:
	for i in vents.size():
		if vents[i]["room"] == room and (vents[i]["front"] as Vector2).distance_to(p) < reach:
			return i
	return -1


## How an item shows in its holder's hands: a decoy passes for real intel.
static func shown_item(item: String) -> String:
	return item.get_slice(":", 1) if item.begins_with(DECOY + ":") else item


func _hide_items(rng: RandomNumberGenerator) -> void:
	var spots := []
	for r in rooms:
		for i in (rooms[r]["furniture"] as Array).size():
			if not is_kennel(r, i):
				spots.append([r, i])
	spots = _shuffled(spots, rng)
	var used_rooms := {}
	# One of each piece of intel, however many agents: that's what the
	# fighting is for. Always one briefcase fewer than there are agents, so
	# somebody goes without. Bigger games get a second set of gadgets.
	var items: Array = INTEL.duplicate()
	for b in briefcases:
		items.append(BRIEFCASE)
	items += GADGETS
	if players > 2:
		items += GADGETS
	# Then the extras: in a room of their own if there's one left, otherwise
	# anywhere (so the items above are where they always were for a seed).
	items += [SMOKE, BUG, DECOY]
	for item in items:
		var placed := false
		for spot in spots:
			var key := furniture_key(spot[0], spot[1])
			if hidden.has(key) or used_rooms.has(spot[0]):
				continue
			hidden[key] = item
			used_rooms[spot[0]] = true
			placed = true
			break
		if not placed and item in [SMOKE, BUG, DECOY]:
			for spot in spots:
				var key := furniture_key(spot[0], spot[1])
				if not hidden.has(key):
					hidden[key] = item
					break


## Puts Nacho's kennel against the back wall of one room (never a starting
## room), in place of a piece of furniture there.
func _place_kennel(rng: RandomNumberGenerator) -> void:
	var starts := start_rooms()
	var sz: Vector2 = TYPES["kennel"]
	for r in _shuffled(rooms.keys(), rng):
		if r in starts:
			continue
		var items: Array = rooms[r]["furniture"]
		for i in items.size():
			var f: Dictionary = items[i]
			if f["wall"] != "top" and f["wall"] != "left":
				continue
			var c: Vector2 = (f["rect"] as Rect2).get_center()
			var rect := Rect2(c.x - sz.x / 2, ROOM.position.y, sz.x, sz.y) if f["wall"] == "top" \
					else Rect2(ROOM.position.x, c.y - sz.x / 2, sz.y, sz.x)
			var clash := false
			for j in items.size():
				if j != i and (items[j]["rect"] as Rect2).grow(14).intersects(rect):
					clash = true
			if clash:
				continue
			items[i] = {"type": "kennel", "rect": rect, "wall": f["wall"], "detail": f["detail"]}
			kennel = [r, i]
			return


func is_kennel(room: Vector2i, idx: int) -> bool:
	return kennel[0] == room and kennel[1] == idx


static func _shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
	return a
