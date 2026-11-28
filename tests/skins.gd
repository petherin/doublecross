extends SceneTree
## Headless regression for the characters players can choose (skins):
## every one has its art (sprite sheet, normal map, player-colour layer and a
## crawl strip per seat colour); a match puts each player in the character
## they chose, in their seat's colour, with that character's voice; an
## unknown choice (say, from a newer version) falls back to the spy; bots
## stay spies; and the menu's ◀ ▶ steps through them.
##   godot --headless --fixed-fps 60 -s res://tests/skins.gd

const Agent = preload("res://scripts/game/agent.gd")

var g: Node
var _f := 0
var _failures := 0


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_check_art()
		g = load("res://scripts/game/game.gd").new()
		root.add_child(g)
		g.setup(7, 1, [1, 5, 6], "easy", 6, {1: "ME", 5: "RIVAL", 6: "OTHER"}, 1,
				{1: "alien", 5: "robot", 6: "time-lord"})
		return false
	if _f == 30:
		var me: Node = g.agent_of(1)
		_check(me.skin == "alien" and me.sheet_name == "alien" and me.team == "crimson",
				"you're the character you chose, in your seat's colour")
		_check(me.tint_sheet() != null, "with your colour painted on")
		_check(is_equal_approx(me.voice, g.STYLES[0]["voice"] * Agent.SKIN_VOICE["alien"]), "and their voice")
		_check(me.crawl_sheet_path().ends_with("crawl_alien_crimson.png"), "crawling through ducts as them too")
		_check(g.agent_of(5).skin == "robot" and g.agent_of(5).team not in ["", me.team], "each player as their own choice")
		var odd: Node = g.agent_of(6)
		_check(odd.skin == "spy" and odd.sheet_name == odd.team and odd.tint_sheet() == null,
				"an unknown character: the spy instead")
		var bot: Node = g.agent_of(g.FIRST_BOT_ID)
		_check(bot != null and bot.skin == "spy", "bots stay spies")
		# The menu's picker steps through them, and wraps round.
		var settings := root.get_node("Settings")
		var was: String = settings.skin
		var menu: Node = load("res://scripts/ui/menu.gd").new()
		root.add_child(menu)
		settings.skin = "spy"
		var seen := []
		for i in Agent.SKINS.size():
			menu._change_disguise(1)
			seen.append(settings.skin)
		_check(seen == Agent.SKINS.slice(1) + ["spy"], "◀ ▶ step through every character (%s)" % [seen])
		menu._change_disguise(-1)
		_check(settings.skin == Agent.SKINS.back(), "and back")
		settings.skin = was
		settings.save()
		menu.queue_free()
		print("skins: %s" % ("ok" if _failures == 0 else "%d failure(s)" % _failures))
		g.queue_free()
		quit(0 if _failures == 0 else 1)
		return true
	return false


func _check_art() -> void:
	var m = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/agents.json"))
	for skin in Agent.SKINS:
		if skin == "spy":
			continue
		for kind in ["sheets", "normals", "tints"]:
			var ok: bool = m.get(kind, {}).has(skin) and ResourceLoader.exists(m[kind][skin])
			_check(ok, "%s: %s" % [skin, kind])
		_check(m["rects"].has(skin) and m["rects"][skin].size() == m["rects"]["crimson"].size(),
				"%s: every frame" % skin)
		for team in ["crimson", "cobalt", "amber", "jade"]:
			_check(ResourceLoader.exists("res://assets/sprites/crawl_%s_%s.png" % [skin, team]),
					"%s: crawl strip in %s" % [skin, team])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL: ", what)
