extends RefCounted
## Little drawn icons for the items, used by the HUD.


static func draw(ci: CanvasItem, item: String, c: Vector2, s: float, lit := true) -> void:
	var k := func(col: Color) -> Color:
		return col if lit else Color(1, 1, 1, 0.16)
	match item:
		"PASSPORT":
			ci.draw_rect(Rect2(c + Vector2(-0.32, -0.42) * s, Vector2(0.64, 0.84) * s), k.call(Color("8b1e2d")))
			ci.draw_rect(Rect2(c + Vector2(-0.32, -0.42) * s, Vector2(0.08, 0.84) * s), k.call(Color("5e1420")))
			ci.draw_circle(c + Vector2(0.04, -0.06) * s, 0.15 * s, k.call(Color("e8c25a")))
			ci.draw_rect(Rect2(c + Vector2(-0.14, 0.2) * s, Vector2(0.36, 0.05) * s), k.call(Color("e8c25a")))
		"CASH":
			for i in 3:
				var o := Vector2(0, (1 - i) * 0.12) * s
				var note := Rect2(c + o + Vector2(-0.45, -0.2) * s, Vector2(0.9, 0.4) * s)
				ci.draw_rect(note, k.call(Color("2f8f46").darkened(i * 0.1)))
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.32) * s, Vector2(0.9, 0.4) * s), k.call(Color("4fbf6a")))
			ci.draw_circle(c + Vector2(0, -0.12) * s, 0.12 * s, k.call(Color("2f8f46")))
			ci.draw_rect(Rect2(c + Vector2(-0.08, -0.36) * s, Vector2(0.16, 0.6) * s), k.call(Color("e6e2c8")))
		"MICROFILM":
			ci.draw_rect(Rect2(c + Vector2(0.0, 0.12) * s, Vector2(0.5, 0.2) * s), k.call(Color("5a4a2a")))
			ci.draw_circle(c + Vector2(-0.08, -0.04) * s, 0.38 * s, k.call(Color("3a3f48")))
			ci.draw_circle(c + Vector2(-0.08, -0.04) * s, 0.3 * s, k.call(Color("8a6a3a")))
			ci.draw_circle(c + Vector2(-0.08, -0.04) * s, 0.1 * s, k.call(Color("c7ccd6")))
			for i in 3:
				var a := i * TAU / 3.0
				ci.draw_circle(c + Vector2(-0.08, -0.04) * s + Vector2.from_angle(a) * 0.2 * s, 0.05 * s, k.call(Color("3a3f48")))
		"KEYCARD":
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.3) * s, Vector2(0.9, 0.6) * s), k.call(Color("eef1f5")))
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.18) * s, Vector2(0.9, 0.12) * s), k.call(Color("ff5a5f")))
			ci.draw_rect(Rect2(c + Vector2(-0.33, 0.04) * s, Vector2(0.2, 0.15) * s), k.call(Color("e8c25a")))
			ci.draw_rect(Rect2(c + Vector2(0.0, 0.08) * s, Vector2(0.32, 0.04) * s), k.call(Color("9aa3b0")))
		"BRIEFCASE":
			ci.draw_arc(c + Vector2(0, -0.26) * s, 0.14 * s, PI, TAU, 12, k.call(Color("3b2a1c")), 0.06 * s)
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.26) * s, Vector2(0.9, 0.58) * s), k.call(Color("7a5238")))
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.26) * s, Vector2(0.9, 0.08) * s), k.call(Color("946645")))
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.24) * s, Vector2(0.1, 0.12) * s), k.call(Color("e8c25a")))
			ci.draw_rect(Rect2(c + Vector2(0.2, -0.24) * s, Vector2(0.1, 0.12) * s), k.call(Color("e8c25a")))

		"WIRE CUTTERS":
			ci.draw_line(c + Vector2(-0.35, -0.35) * s, c + Vector2(0.15, 0.15) * s, k.call(Color("c7ccd6")), 0.1 * s)
			ci.draw_line(c + Vector2(0.35, -0.35) * s, c + Vector2(-0.15, 0.15) * s, k.call(Color("c7ccd6")), 0.1 * s)
			ci.draw_line(c + Vector2(0.15, 0.15) * s, c + Vector2(0.38, 0.42) * s, k.call(Color("ff5a5f")), 0.14 * s)
			ci.draw_line(c + Vector2(-0.15, 0.15) * s, c + Vector2(-0.38, 0.42) * s, k.call(Color("ff5a5f")), 0.14 * s)
			ci.draw_circle(c, 0.07 * s, k.call(Color("50575f")))
		"EXTINGUISHER":
			ci.draw_rect(Rect2(c + Vector2(-0.16, -0.25) * s, Vector2(0.32, 0.68) * s), k.call(Color("d32f2f")))
			ci.draw_circle(c + Vector2(0, -0.25) * s, 0.16 * s, k.call(Color("d32f2f")))
			ci.draw_rect(Rect2(c + Vector2(-0.06, -0.48) * s, Vector2(0.12, 0.1) * s), k.call(Color("2b2f36")))
			ci.draw_line(c + Vector2(0.05, -0.44) * s, c + Vector2(0.35, -0.3) * s, k.call(Color("2b2f36")), 0.07 * s)
			ci.draw_rect(Rect2(c + Vector2(-0.16, 0.0) * s, Vector2(0.32, 0.1) * s), k.call(Color("eef1f5")))
		"TOOLKIT":
			ci.draw_line(c + Vector2(-0.3, 0.32) * s, c + Vector2(0.2, -0.18) * s, k.call(Color("9aa3b0")), 0.11 * s)
			ci.draw_arc(c + Vector2(0.24, -0.24) * s, 0.14 * s, -0.6, 4.2, 12, k.call(Color("9aa3b0")), 0.08 * s)
			ci.draw_line(c + Vector2(0.3, 0.3) * s, c + Vector2(-0.18, -0.18) * s, k.call(Color("e8c25a")), 0.09 * s)
			ci.draw_rect(Rect2(c + Vector2(0.2, 0.2) * s, Vector2(0.16, 0.16) * s), k.call(Color("3b2a1c")))
		"BOMB":
			ci.draw_circle(c + Vector2(-0.05, 0.08) * s, 0.32 * s, k.call(Color("15151a")))
			ci.draw_circle(c + Vector2(-0.16, -0.02) * s, 0.08 * s, k.call(Color(1, 1, 1, 0.35)))
			ci.draw_rect(Rect2(c + Vector2(0.06, -0.3) * s, Vector2(0.14, 0.12) * s), k.call(Color("2b2b33")))
			ci.draw_line(c + Vector2(0.13, -0.3) * s, c + Vector2(0.3, -0.42) * s, k.call(Color("c9a46a")), 0.05 * s)
			ci.draw_circle(c + Vector2(0.32, -0.44) * s, 0.08 * s, k.call(Color("ffd23f")))
		"SPRING":
			var pts := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				pts.append(c + Vector2((0.28 if i % 2 == 0 else -0.28), 0.36 - t * 0.66) * s)
			ci.draw_polyline(pts, k.call(Color("c7ccd6")), 0.07 * s, true)
			ci.draw_rect(Rect2(c + Vector2(-0.38, 0.36) * s, Vector2(0.76, 0.1) * s), k.call(Color("50575f")))
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.4) * s, Vector2(0.6, 0.1) * s), k.call(Color("ff5a5f")))
		"SHOCK":
			# A lightning bolt on a little junction box.
			ci.draw_rect(Rect2(c + Vector2(-0.34, -0.3) * s, Vector2(0.68, 0.64) * s), k.call(Color("2b2f36")))
			ci.draw_rect(Rect2(c + Vector2(-0.34, -0.3) * s, Vector2(0.68, 0.64) * s), k.call(Color("596273")), false, 0.05 * s)
			ci.draw_line(c + Vector2(-0.2, 0.34) * s, c + Vector2(-0.2, 0.46) * s, k.call(Color("9aa3b0")), 0.07 * s)
			ci.draw_line(c + Vector2(0.2, 0.34) * s, c + Vector2(0.2, 0.46) * s, k.call(Color("9aa3b0")), 0.07 * s)
			var bolt := PackedVector2Array([
				c + Vector2(0.08, -0.26) * s, c + Vector2(-0.14, 0.02) * s, c + Vector2(0.02, 0.02) * s,
				c + Vector2(-0.08, 0.3) * s, c + Vector2(0.16, -0.04) * s, c + Vector2(0.0, -0.04) * s,
			])
			ci.draw_colored_polygon(bolt, k.call(Color("ffe14d")))
		"RUBBER GLOVES":
			# A thick orange rubber glove, cuff at the bottom.
			var glove := PackedVector2Array([
				c + Vector2(-0.22, 0.42) * s, c + Vector2(-0.24, -0.04) * s, c + Vector2(-0.42, -0.2) * s,
				c + Vector2(-0.3, -0.3) * s, c + Vector2(-0.14, -0.14) * s, c + Vector2(-0.1, -0.44) * s,
				c + Vector2(0.16, -0.44) * s, c + Vector2(0.24, -0.1) * s, c + Vector2(0.24, 0.42) * s,
			])
			ci.draw_colored_polygon(glove, k.call(Color("ff8c1a")))
			ci.draw_rect(Rect2(c + Vector2(-0.22, 0.3) * s, Vector2(0.46, 0.14) * s), k.call(Color("d96a00")))
			ci.draw_line(c + Vector2(-0.03, -0.42) * s, c + Vector2(-0.03, -0.1) * s, k.call(Color("d96a00")), 0.03 * s)
			ci.draw_line(c + Vector2(0.1, -0.42) * s, c + Vector2(0.1, -0.1) * s, k.call(Color("d96a00")), 0.03 * s)
		"WIRE":
			ci.draw_rect(Rect2(c + Vector2(-0.44, -0.3) * s, Vector2(0.1, 0.6) * s), k.call(Color("e0b10b")))
			ci.draw_rect(Rect2(c + Vector2(0.34, -0.3) * s, Vector2(0.1, 0.6) * s), k.call(Color("e0b10b")))
			ci.draw_line(c + Vector2(-0.34, 0.12) * s, c + Vector2(0.34, 0.16) * s, k.call(Color("eef1f5")), 0.04 * s)
			ci.draw_circle(c + Vector2(0.0, 0.14) * s, 0.06 * s, k.call(Color("ff5a5f")))

		"COSH":
			ci.draw_line(c + Vector2(-0.3, 0.32) * s, c + Vector2(0.22, -0.2) * s, k.call(Color("7a5238")), 0.13 * s, true)
			ci.draw_circle(c + Vector2(0.26, -0.24) * s, 0.14 * s, k.call(Color("3b2a1c")))
			ci.draw_line(c + Vector2(-0.36, 0.38) * s, c + Vector2(-0.22, 0.24) * s, k.call(Color("15151a")), 0.15 * s)
		"DART":
			ci.draw_line(c + Vector2(-0.36, 0.2) * s, c + Vector2(0.3, -0.16) * s, k.call(Color("c7ccd6")), 0.06 * s, true)
			_tri(ci, c, s, [Vector2(0.42, -0.23), Vector2(0.26, -0.2), Vector2(0.31, -0.1)], k.call(Color("eef1f5")))
			_tri(ci, c, s, [Vector2(-0.36, 0.2), Vector2(-0.44, 0.06), Vector2(-0.22, 0.12)], k.call(Color("ff5a5f")))
			_tri(ci, c, s, [Vector2(-0.36, 0.2), Vector2(-0.3, 0.34), Vector2(-0.2, 0.16)], k.call(Color("ff5a5f")))

		"VENT":
			ci.draw_rect(Rect2(c + Vector2(-0.42, -0.3) * s, Vector2(0.84, 0.6) * s), k.call(Color("9aa3b0")))
			ci.draw_rect(Rect2(c + Vector2(-0.36, -0.24) * s, Vector2(0.72, 0.48) * s), k.call(Color("15171c")))
			for i in 4:
				var y := -0.18 + i * 0.12
				ci.draw_line(c + Vector2(-0.34, y) * s, c + Vector2(0.34, y + 0.04) * s, k.call(Color("6b7280")), 0.05 * s)
			_tri(ci, c, s, [Vector2(0.1, -0.5), Vector2(0.3, -0.62), Vector2(0.3, -0.38)], k.call(Color("ffd23f")))
		"TAUNT":
			# A speech bubble saying "HA!".
			ci.draw_circle(c + Vector2(0, -0.06) * s, 0.4 * s, k.call(Color("f5f2ea")))
			_tri(ci, c, s, [Vector2(-0.22, 0.22), Vector2(-0.36, 0.5), Vector2(0.0, 0.3)], k.call(Color("f5f2ea")))
			var f := ThemeDB.fallback_font
			var t := "HA!"
			var fs := int(0.36 * s)
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(f, c + Vector2(-w / 2.0, 0.07 * s), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, k.call(Color("b3141f")))
		"SMOKE BOMB":
			# A grey smoke grenade with a puff coming off it.
			ci.draw_circle(c + Vector2(-0.12, 0.14) * s, 0.24 * s, k.call(Color("6b7280")))
			ci.draw_rect(Rect2(c + Vector2(-0.2, -0.16) * s, Vector2(0.16, 0.1) * s), k.call(Color("3a3f48")))
			for p in [Vector2(0.14, -0.28), Vector2(0.3, -0.12), Vector2(0.26, -0.42)]:
				ci.draw_circle(c + p * s, 0.14 * s, k.call(Color("d8dde6", 0.9)))
		"GLUE":
			# A yellow glue pot with a drip.
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.12) * s, Vector2(0.6, 0.46) * s), k.call(Color("e8c25a")))
			ci.draw_rect(Rect2(c + Vector2(-0.34, -0.22) * s, Vector2(0.68, 0.12) * s), k.call(Color("9a7a2a")))
			ci.draw_circle(c + Vector2(0.18, 0.4) * s, 0.08 * s, k.call(Color("fff2a8")))
			ci.draw_line(c + Vector2(0.18, 0.2) * s, c + Vector2(0.18, 0.38) * s, k.call(Color("fff2a8")), 0.08 * s)
			ci.draw_string(ThemeDB.fallback_font, c + Vector2(-0.24, 0.2) * s, "GLUE", HORIZONTAL_ALIGNMENT_LEFT, -1,
					int(0.2 * s), k.call(Color("3b2a1c")))
		"BUG":
			# A listening bug: a black button with a little antenna and legs.
			for side in [-1, 1]:
				for y in [-0.12, 0.06, 0.24]:
					ci.draw_line(c + Vector2(0.18 * side, y) * s, c + Vector2(0.4 * side, y + 0.08) * s,
							k.call(Color("2a2d33")), 0.05 * s)
			ci.draw_circle(c + Vector2(0, 0.06) * s, 0.26 * s, k.call(Color("2a2d33")))
			ci.draw_circle(c + Vector2(0, 0.06) * s, 0.12 * s, k.call(Color("5dff8a")))
			ci.draw_line(c + Vector2(0, -0.2) * s, c + Vector2(0.12, -0.46) * s, k.call(Color("9aa3b0")), 0.04 * s)
			ci.draw_circle(c + Vector2(0.12, -0.46) * s, 0.05 * s, k.call(Color("ff5a5f")))


## An agent's identifying shape, with a dark outline so it reads on any
## background: "circle", "triangle", "square" or "diamond", radius `r`.
static func mark(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	match kind:
		"triangle":
			for i in 3:
				pts.append(c + Vector2.from_angle(-PI / 2 + i * TAU / 3.0) * r * 1.2)
		"square":
			for v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				pts.append(c + v * r * 0.85)
		"diamond":
			for v in [Vector2(0, -1.2), Vector2(1, 0), Vector2(0, 1.2), Vector2(-1, 0)]:
				pts.append(c + v * r)
		_:
			ci.draw_circle(c, r + 1.5, Color(0, 0, 0, 0.6 * col.a))
			ci.draw_circle(c, r, col)
			return
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, Color(0, 0, 0, 0.6 * col.a), 3.0, true)
	ci.draw_colored_polygon(pts, col)


## A magnifying glass, for the search button.
static func magnifier(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(-0.08, -0.08) * s, 0.24 * s, 0, TAU, 28, col, 0.08 * s, true)
	ci.draw_line(c + Vector2(0.1, 0.1) * s, c + Vector2(0.32, 0.32) * s, col, 0.11 * s, true)


## A filled triangle; `pts` are in icon units around centre `c`, scaled by `s`.
static func _tri(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + pts[0] * s, c + pts[1] * s, c + pts[2] * s]), col)
