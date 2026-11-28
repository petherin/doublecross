"""Other characters to play as, besides the spy: an alien, a monster, a
robot, a gorilla in a tuxedo, a ghost in a sheet and a cardboard box. They share the spy's skeleton, poses and camera (agent_model.py), so
they animate, fall over and crawl through vents just the same.

Each is rendered once. The part that shows which player it is (the alien's
space suit, the monster's trench coat, the robot's paintwork) is made of
"accent" materials in plain light grey: build_agents.py renders a mask of
those parts, and the game tints them in the player's colour.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import agent_model as AM
from agent_model import SkinPart, _empty, _fabric, _lathe, _link, _principled, _prim_box, _prim_sphere, _smooth_all

## Materials whose names start with this are tinted in the player's colour.
ACCENT = "accent_"
GREY = (0.8, 0.8, 0.8)


def accent(name, rough=0.5, coat=0.0, metal=0.0, fabric=False, shade=1.0):
    col = tuple(c * shade for c in GREY)
    if fabric:
        return _fabric(ACCENT + name, col)
    return _principled(ACCENT + name, col, rough, metal=metal, coat=coat)


def glow(name, color, strength=4.0):
    m = _principled(name, color, 0.4)
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Emission Color"].default_value = (*color, 1.0)
    p.inputs["Emission Strength"].default_value = strength
    return m


def fur(name, color, scale=70.0):
    """Shaggy fur: a strong, stringy bump and a sheen (no hair particles,
    which would cost minutes a frame)."""
    m = _fabric(name, color, scale=scale, strength=0.9, rough=0.9, sheen=0.7)
    nt = m.node_tree
    for n in nt.nodes:
        if n.type == "TEX_WAVE":
            n.wave_type = "BANDS"
            n.bands_direction = "Z"
            n.inputs["Distortion"].default_value = 9.0
            n.inputs["Detail"].default_value = 6.0
    return m


def cylinder(name, r1, r2, length, material, parent, segs=24, z0=0.0):
    """A tube hanging down -Z from its parent's origin (a limb segment)."""
    return _lathe(name, [(0.0, z0), (r1, z0), (r2, z0 - length), (0.0, z0 - length)], material, parent, segs,
                  cap_top=False)


class Alien(AM.Agent):
    """A little green visitor: an enormous head, great black eyes, antennae
    and a space suit (the accent)."""

    def _materials(self, c):
        return {
            "skin": _principled("skin", (0.36, 0.66, 0.3), 0.35, coat=0.35, sss=0.1),
            "skin_dark": _principled("skin_dark", (0.16, 0.34, 0.12), 0.5),
            "suit": accent("suit", 0.32, coat=0.6),
            "suit_dark": accent("suit_dark", 0.4, coat=0.4, shade=0.55),
            "silver": _principled("silver", (0.78, 0.8, 0.84), 0.22, metal=1.0),
            "eye": _principled("eye", (0.004, 0.004, 0.008), 0.04, coat=1.0),
            "glow": glow("glow", (0.75, 1.0, 0.3)),
            "gun_glow": glow("gun_glow", (0.3, 1.0, 0.85), 6.0),
        }

    def _body(self, m):
        self.points = {}
        self.coat = SkinPart(
            "suit", m["suit"],
            ["coat_neck", "chest", "spine", "pelvis", "sh_l", "elbow_l", "wrist_l", "sh_r", "elbow_r", "wrist_r"],
            [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5), (5, 6), (1, 7), (7, 8), (8, 9)],
            [(0.08, 0.1), (0.13, 0.19), (0.115, 0.155), (0.13, 0.17), 0.075, 0.058, 0.052, 0.075, 0.058, 0.052],
            self.rig)
        self.legs = SkinPart(
            "suit_legs", m["suit"],
            ["pelvis", "hip_l", "knee_l", "ankle_l", "hip_r", "knee_r", "ankle_r"],
            [(0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 6)],
            [(0.12, 0.17), 0.075, 0.06, 0.055, 0.075, 0.06, 0.055],
            self.rig)
        self.shoes = SkinPart(
            "boots", m["silver"],
            ["ankle_l", "toe_l", "heel_l", "ankle_r", "toe_r", "heel_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [(0.062, 0.062), (0.05, 0.055), (0.05, 0.05), (0.062, 0.062), (0.05, 0.055), (0.05, 0.05)],
            self.rig)
        # Long three-fingered green hands.
        self.gloves = SkinPart(
            "hands", m["skin"],
            ["wrist_l", "hand_l", "fing_l", "thumb_l", "wrist_r", "hand_r", "fing_r", "thumb_r"],
            [(0, 1), (1, 2), (0, 3), (4, 5), (5, 6), (4, 7)],
            [0.032, (0.035, 0.045), 0.018, 0.016, 0.032, (0.035, 0.045), 0.018, 0.016],
            self.rig)
        self.neck = SkinPart("neck", m["skin"], ["chest_top", "head_base"], [(0, 1)], [0.04, 0.045], self.rig, 1)
        self.parts = [self.coat, self.legs, self.shoes, self.gloves, self.neck]

    def extra_points(self, J, P):
        for s in ("l", "r"):
            P["fing_" + s] = (J["hand_" + s] @ Matrix.Translation((0.02, 0, -0.07))).to_translation()

    def _head(self, m, colors):
        self.attach["head"] = _empty("head_rig", self.rig)
        head = _empty("head_scale", self.attach["head"])
        head.scale = (1.3, 1.3, 1.3)
        head.location = (0, 0, 0.01)
        # An upturned egg: a huge cranium over a small pointed chin.
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1.0)
        for v in bm.verts:
            d = v.co.copy()
            x, y, z = d.x * 0.15, d.y * 0.15, d.z * 0.19
            if d.z > 0.0:
                k = 1.0 + 0.32 * d.z
                x *= k
                y *= k
            else:
                t = -d.z
                x *= 1.0 - 0.35 * t
                y *= 1.0 - 0.5 * t
            v.co = Vector((x, y, z + 0.1))
        me = bpy.data.meshes.new("cranium")
        bm.to_mesh(me)
        bm.free()
        _smooth_all(me)
        _link(bpy.data.objects.new("cranium", me), head).data.materials.append(m["skin"])
        # Great black almond eyes, slanting up and back.
        for s in (1, -1):
            e = _prim_sphere("eye", 1.0, (0.128, 0.062 * s, 0.07), (0.03, 0.062, 0.036), m["eye"], head)
            e.rotation_euler = (math.radians(-28 * s), 0, math.radians(-22 * s))
        # A small, solemn mouth and two nostril dots.
        mouth = SkinPart("mouth", m["skin_dark"], ["a", "b"], [(0, 1)], [0.004, 0.004], head, 1)
        mouth.update({"a": Vector((0.118, 0.022, -0.035)), "b": Vector((0.118, -0.022, -0.035))})
        for s in (1, -1):
            _prim_sphere("nostril", 0.006, (0.142, 0.012 * s, 0.008), (1, 1, 1), m["skin_dark"], head, 8)
        # Antennae with glowing bobbles.
        for s in (1, -1):
            stalk = SkinPart("antenna", m["skin"], ["a", "b", "c"], [(0, 1), (1, 2)], [0.012, 0.008, 0.006], head, 1)
            stalk.update({"a": Vector((-0.01, 0.06 * s, 0.27)), "b": Vector((0.0, 0.1 * s, 0.35)),
                          "c": Vector((0.03, 0.13 * s, 0.41))})
            _prim_sphere("bobble", 0.026, (0.03, 0.13 * s, 0.42), (1, 1, 1), m["glow"], head, 12)

    def _tailoring(self, m):
        chest = _empty("chest_rig", self.rig)
        spine = _empty("spine_rig", self.rig)
        self.attach.update({"chest": chest, "spine": spine})
        # A silver collar ring and belt, a glowing badge and suit seams.
        ring = _lathe("collar", [(0.075, 0.0), (0.09, 0.01), (0.09, 0.035), (0.07, 0.04)], m["silver"], chest, 32,
                      cap_top=False)
        ring.location = (0, 0, 0.1)
        ring.scale = (0.95, 1.15, 1.0)
        belt = _lathe("belt", [(0.122, -0.03), (0.122, 0.03)], m["silver"], spine, 40, cap_top=False)
        belt.scale = (1.0, 1.32, 1.0)
        belt.modifiers.new("thick", "SOLIDIFY").thickness = 0.015
        _prim_sphere("badge", 0.03, (0.13, 0.0, 0.0), (0.5, 1, 1), m["gun_glow"], chest, 16)
        _prim_box("buckle", (0.02, 0.06, 0.045), (0.125, 0, 0), m["suit_dark"], spine, (0, 0, 0), 0.004)

    def _cosh(self, m):
        """A ray gun instead of a cosh."""
        hand = _empty("hand_r_rig", self.rig)
        self.attach["hand_r"] = hand
        self.cosh = _empty("cosh", hand)
        h = SkinPart("gun", m["silver"], ["a", "b", "c"], [(0, 1), (1, 2)], [0.022, 0.026, 0.016], self.cosh, 1)
        h.update({"a": Vector((-0.03, 0, -0.02)), "b": Vector((0.14, 0, -0.02)), "c": Vector((0.24, 0, -0.02))})
        _prim_sphere("gun_ring", 0.04, (0.16, 0, -0.02), (0.35, 1, 1), m["suit_dark"], self.cosh, 16)
        _prim_sphere("gun_tip", 0.045, (0.29, 0, -0.02), (1.2, 1, 1), m["gun_glow"], self.cosh, 16)


class Monster(AM.Agent):
    """A big shaggy monster with horns and a toothy grin, squeezed into a
    trench coat (the accent) and a fedora, fooling nobody."""

    BULK = 1.18

    def _materials(self, c):
        return {
            "coat": accent("coat", fabric=True),
            "coat_dark": accent("coat_dark", 0.8, shade=0.5),
            "fur": fur("fur", (0.3, 0.12, 0.46)),
            "fur_dark": fur("fur_dark", (0.17, 0.06, 0.27), 90.0),
            "horn": _principled("horn", (0.88, 0.8, 0.62), 0.4, coat=0.3),
            "tooth": _principled("tooth", (0.96, 0.95, 0.9), 0.25, coat=0.5),
            "mouth": _principled("mouth", (0.22, 0.02, 0.05), 0.5),
            "tongue": _principled("tongue", (0.85, 0.3, 0.38), 0.4, sss=0.2),
            "eye": _principled("eye", (0.98, 0.98, 0.94), 0.15, coat=0.6),
            "pupil": _principled("pupil", (0.01, 0.01, 0.01), 0.1, coat=1.0),
            "iris": _principled("iris", (0.95, 0.75, 0.1), 0.3),
            "hat": _fabric("hat", (0.05, 0.05, 0.055), scale=400, strength=0.08, rough=0.85, sheen=0.5),
            "band": accent("band", 0.35, shade=0.8),
            "button": _principled("button", (0.08, 0.06, 0.05), 0.3, coat=0.6),
            "gold": _principled("gold", (1.0, 0.72, 0.25), 0.25, metal=1.0),
            "bone": _principled("bone", (0.9, 0.86, 0.76), 0.5),
        }

    def _body(self, m):
        k = self.BULK
        self.points = {}
        self.coat = SkinPart(
            "coat", m["coat"],
            ["coat_neck", "chest", "spine", "pelvis", "skirt", "hem",
             "sh_l", "elbow_l", "wrist_l", "sh_r", "elbow_r", "wrist_r"],
            [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (1, 6), (6, 7), (7, 8), (1, 9), (9, 10), (10, 11)],
            [(0.14 * k, 0.17 * k), (0.19 * k, 0.28 * k), (0.18 * k, 0.25 * k), (0.18 * k, 0.25 * k),
             (0.19 * k, 0.26 * k), (0.2 * k, 0.27 * k), 0.115 * k, 0.09 * k, 0.085 * k, 0.115 * k, 0.09 * k, 0.085 * k],
            self.rig)
        # Short furry legs showing below the (too short) coat, and big feet.
        self.legs = SkinPart(
            "legs", m["fur"],
            ["pelvis", "hip_l", "knee_l", "ankle_l", "hip_r", "knee_r", "ankle_r"],
            [(0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 6)],
            [(0.14, 0.2), 0.11, 0.095, 0.085, 0.11, 0.095, 0.085],
            self.rig)
        self.shoes = SkinPart(
            "feet", m["fur_dark"],
            ["ankle_l", "toe_l", "heel_l", "ankle_r", "toe_r", "heel_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [(0.08, 0.085), (0.075, 0.085), (0.06, 0.06), (0.08, 0.085), (0.075, 0.085), (0.06, 0.06)],
            self.rig)
        # Big furry paws with claws.
        self.gloves = SkinPart(
            "paws", m["fur"],
            ["wrist_l", "hand_l", "thumb_l", "wrist_r", "hand_r", "thumb_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [0.07, (0.06, 0.07), 0.03, 0.07, (0.06, 0.07), 0.03],
            self.rig)
        self.claws = SkinPart(
            "claws", m["horn"],
            ["hand_l", "claw_l1", "hand_l", "claw_l2", "hand_r", "claw_r1", "hand_r", "claw_r2",
             "toe_l", "tclaw_l", "toe_r", "tclaw_r"],
            [(0, 1), (2, 3), (4, 5), (6, 7), (8, 9), (10, 11)],
            [0.014, 0.004, 0.014, 0.004, 0.014, 0.004, 0.014, 0.004, 0.02, 0.006, 0.02, 0.006],
            self.rig, 1)
        self.neck = SkinPart("neck", m["fur"], ["chest_top", "head_base"], [(0, 1)], [0.11, 0.12], self.rig, 1)
        self.parts = [self.coat, self.legs, self.shoes, self.gloves, self.claws, self.neck]

    def extra_points(self, J, P):
        for s in ("l", "r"):
            sign = 1 if s == "l" else -1
            for n, dy in (("1", 0.02), ("2", -0.02)):
                P["claw_%s%s" % (s, n)] = (J["hand_" + s] @ Matrix.Translation((0.03, dy * sign, -0.1))).to_translation()
            P["tclaw_" + s] = (J["toe_" + s] @ Matrix.Translation((0.06, 0, -0.01))).to_translation()

    def _head(self, m, colors):
        self.attach["head"] = _empty("head_rig", self.rig)
        head = _empty("head_scale", self.attach["head"])
        head.scale = (1.35, 1.35, 1.35)
        head.location = (0, 0, 0.0)
        # A big round shaggy head, wider than it is tall.
        _prim_sphere("head", 1.0, (0.0, 0, 0.06), (0.16, 0.175, 0.15), m["fur"], head, 32)
        # A wide grin: dark mouth, tongue, a row of teeth and two fangs.
        mouth = _prim_sphere("mouth", 1.0, (0.12, 0, -0.01), (0.05, 0.12, 0.045), m["mouth"], head, 24)
        mouth.rotation_euler = (0, math.radians(10), 0)
        _prim_sphere("tongue", 1.0, (0.135, 0.02, -0.035), (0.03, 0.05, 0.014), m["tongue"], head, 16)
        for j in range(7):
            y = -0.09 + j * 0.03
            _prim_box("tooth", (0.012, 0.022, 0.022), (0.16 - abs(y) * 0.35, y, 0.022), m["tooth"], head,
                      (0, 0, 0), 0.004)
        for s in (1, -1):
            fang = _lathe("fang", [(0.012, 0.0), (0.0, -0.045)], m["tooth"], head, 12, cap_top=False)
            fang.location = (0.155, 0.055 * s, 0.03)
        # Two big googly eyes on top, looking slightly different ways.
        for s, look in ((1, 0.18), (-1, -0.05)):
            _prim_sphere("eye", 0.052, (0.1, 0.065 * s, 0.14), (1, 1, 1), m["eye"], head, 24)
            _prim_sphere("iris", 0.022, (0.143, 0.065 * s + look * 0.04, 0.15), (0.5, 1, 1), m["iris"], head, 16)
            _prim_sphere("pupil", 0.012, (0.152, 0.065 * s + look * 0.04, 0.15), (0.5, 1, 1), m["pupil"], head, 12)
        # Curling horns, out to the sides and up.
        for s in (1, -1):
            horn = SkinPart("horn", m["horn"], ["a", "b", "c", "d"], [(0, 1), (1, 2), (2, 3)],
                            [0.04, 0.032, 0.02, 0.006], head, 2)
            horn.update({"a": Vector((-0.02, 0.13 * s, 0.12)), "b": Vector((-0.03, 0.2 * s, 0.17)),
                         "c": Vector((-0.01, 0.23 * s, 0.25)), "d": Vector((0.03, 0.21 * s, 0.3))})
        # Shaggy tufts.
        for j in range(9):
            a = j / 9 * math.tau
            _prim_sphere("tuft", 0.045, (-0.05 + 0.1 * math.cos(a) * 0.5, 0.16 * math.sin(a), 0.17 - 0.04 * abs(math.cos(a))),
                         (1.2, 0.8, 0.7), m["fur_dark"], head, 12)
        # The disguise's finishing touch: a fedora, perched between the horns.
        AM.fedora(head, m["hat"], m["band"], (-0.02, 0, 0.2), 0.95)

    def _tailoring(self, m):
        k = self.BULK
        chest = _empty("chest_rig", self.rig)
        spine = _empty("spine_rig", self.rig)
        self.attach.update({"chest": chest, "spine": spine})
        # Buttons straining, and the belt let right out.
        for z in (-0.06, -0.15):
            for y in (0.07, -0.07):
                _prim_sphere("button", 0.018, (0.2 * k, y, z), (1, 1, 1), m["button"], chest, 12)
        belt = _lathe("belt", [(0.19 * k, -0.035), (0.19 * k, 0.035)], m["coat_dark"], spine, 40, cap_top=False)
        belt.scale = (1.0, 1.36, 1.0)
        belt.modifiers.new("thick", "SOLIDIFY").thickness = 0.02
        _prim_box("buckle", (0.02, 0.07, 0.055), (0.2 * k + 0.01, 0, 0), m["gold"], spine, (0, 0, 0), 0.004)
        # Fur bursting out at the collar.
        for j in range(7):
            a = math.radians(-90 + j * 30)
            _prim_sphere("ruff", 0.055, (0.11 * math.cos(a) - 0.02, 0.17 * math.sin(a), 0.13), (1, 1, 0.7),
                         m["fur"], chest, 12)

    def _cosh(self, m):
        """A big bone instead of a cosh."""
        hand = _empty("hand_r_rig", self.rig)
        self.attach["hand_r"] = hand
        self.cosh = _empty("cosh", hand)
        h = SkinPart("bone", m["bone"], ["a", "b"], [(0, 1)], [0.03, 0.03], self.cosh, 1)
        h.update({"a": Vector((-0.02, 0, -0.02)), "b": Vector((0.3, 0, -0.02))})
        for x in (-0.03, 0.31):
            for y in (0.03, -0.03):
                _prim_sphere("knob", 0.04, (x, y, -0.02), (1, 1, 1), m["bone"], self.cosh, 12)


class Robot(AM.Agent):
    """A clanking tin robot: steel limbs, a boxy head with glowing eyes and
    an antenna, and painted panels (the accent)."""

    def _materials(self, c):
        return {
            "steel": _principled("steel", (0.62, 0.64, 0.68), 0.3, metal=1.0),
            "dark": _principled("dark", (0.12, 0.13, 0.15), 0.45, metal=0.8),
            "paint": accent("paint", 0.28, coat=1.0),
            "paint_dark": accent("paint_dark", 0.35, coat=0.8, shade=0.5),
            "eye": glow("eye", (0.3, 0.95, 1.0), 5.0),
            "bulb": glow("bulb", (1.0, 0.2, 0.15), 5.0),
            "light": glow("light", (1.0, 0.8, 0.2), 3.0),
            "rubber": _principled("rubber", (0.03, 0.03, 0.03), 0.7),
        }

    def _joint(self, name):
        if name not in self.attach:
            self.attach[name] = _empty(name + "_rig", self.rig)
        return self.attach[name]

    def _body(self, m):
        self.points = {}
        self.parts = []
        self.attach["head"] = _empty("head_rig", self.rig)
        # Hips, an accordion waist and a barrel chest.
        _prim_box("hips", (0.2, 0.3, 0.13), (0, 0, -0.01), m["dark"], self._joint("pelvis"), (0, 0, 0), 0.03)
        for j in range(3):
            w = _lathe("waist", [(0.11, 0.0), (0.12, 0.03), (0.11, 0.06)], m["steel" if j % 2 else "dark"],
                       self._joint("spine"), 24, cap_top=False)
            w.location = (0, 0, -0.1 + j * 0.06)
            w.scale = (1.0, 1.25, 1.0)
        chest = self._joint("chest")
        _prim_box("chest", (0.3, 0.42, 0.3), (0, 0, 0.0), m["paint"], chest, (0, 0, 0), 0.05)
        _prim_box("panel", (0.02, 0.24, 0.16), (0.155, 0, 0.0), m["steel"], chest, (0, 0, 0), 0.01)
        for j, col in enumerate(("light", "eye", "bulb")):
            _prim_sphere("lamp", 0.018, (0.168, -0.07 + j * 0.07, 0.03), (0.5, 1, 1), m[col], chest, 12)
        for j in range(3):
            _prim_box("slot", (0.006, 0.18, 0.012), (0.168, 0, -0.03 - j * 0.025), m["dark"], chest, (0, 0, 0), 0)
        _lathe("neck", [(0.045, 0.0), (0.045, 0.1)], m["dark"], chest, 16, cap_top=False).location = (0, 0, 0.12)
        # Limbs: steel tubes with ball joints; painted forearms, shins and pauldrons.
        for s in ("l", "r"):
            sh = self._joint("shoulder_" + s)
            _prim_sphere("shoulder", 0.065, (0, 0, 0), (1, 1, 1), m["dark"], sh, 16)
            pad = _prim_sphere("pauldron", 0.09, (0, 0, 0.01), (1.05, 1, 0.75), m["paint"], sh, 20)
            pad.location = (0, 0, 0.015)
            cylinder("upper_arm", 0.04, 0.038, 0.27, m["steel"], sh, 16)
            el = self._joint("elbow_" + s)
            _prim_sphere("elbow", 0.05, (0, 0, 0), (1, 1, 1), m["dark"], el, 16)
            cylinder("forearm", 0.052, 0.045, 0.24, m["paint"], el, 16, -0.02)
            wr = self._joint("wrist_" + s)
            _prim_sphere("wrist", 0.035, (0, 0, 0), (1, 1, 1), m["dark"], wr, 12)
            # Pincer hands.
            for dy in (0.022, -0.022):
                _prim_box("pincer", (0.03, 0.014, 0.09), (0.01, dy, -0.06), m["steel"], wr, (0, 0, 0), 0.006)
            hip = self._joint("hip_" + s)
            _prim_sphere("hip", 0.06, (0, 0, 0), (1, 1, 1), m["dark"], hip, 16)
            cylinder("thigh", 0.058, 0.052, 0.41, m["steel"], hip, 16)
            kn = self._joint("knee_" + s)
            _prim_sphere("knee", 0.06, (0, 0, 0), (1, 1, 1), m["dark"], kn, 16)
            cylinder("shin", 0.07, 0.06, 0.38, m["paint"], kn, 16, -0.02)
            an = self._joint("ankle_" + s)
            _prim_box("foot", (0.25, 0.13, 0.07), (0.05, 0, -0.035), m["dark"], an, (0, 0, 0), 0.02)
            _prim_box("sole", (0.26, 0.135, 0.02), (0.05, 0, -0.07), m["rubber"], an, (0, 0, 0), 0.006)

    def _head(self, m, colors):
        head = _empty("head_scale", self.attach["head"])
        head.scale = (1.3, 1.3, 1.3)
        _prim_box("head", (0.22, 0.25, 0.2), (0.0, 0, 0.07), m["steel"], head, (0, 0, 0), 0.03)
        _prim_box("visor", (0.02, 0.2, 0.07), (0.11, 0, 0.1), m["dark"], head, (0, 0, 0), 0.01)
        for s in (1, -1):
            e = _lathe("eye", [(0.0, 0.0), (0.032, 0.0), (0.03, 0.012), (0.0, 0.014)], m["eye"], head, 20,
                       cap_top=False)
            e.location = (0.118, 0.055 * s, 0.1)
            e.rotation_euler = (0, math.radians(90), 0)
            ear = _lathe("ear", [(0.0, 0.0), (0.04, 0.0), (0.035, 0.03), (0.0, 0.03)], m["paint_dark"], head, 20,
                         cap_top=False)
            ear.location = (0.0, 0.125 * s, 0.07)
            ear.rotation_euler = (math.radians(-90 * s), 0, 0)
        for j in range(4):
            _prim_box("grille", (0.012, 0.11, 0.008), (0.112, 0, 0.025 - j * 0.016), m["dark"], head, (0, 0, 0), 0)
        _lathe("antenna", [(0.008, 0.0), (0.006, 0.12)], m["steel"], head, 10, cap_top=False).location = (0, 0, 0.17)
        _prim_sphere("bulb", 0.022, (0, 0, 0.3), (1, 1, 1), m["bulb"], head, 12)
        _prim_box("crest", (0.16, 0.03, 0.025), (0.0, 0, 0.175), m["paint"], head, (0, 0, 0), 0.008)

    def _tailoring(self, m):
        pass

    def _cosh(self, m):
        """A big spanner instead of a cosh."""
        hand = self._joint("hand_r")
        self.cosh = _empty("cosh", hand)
        _prim_box("handle", (0.3, 0.025, 0.04), (0.12, 0, -0.02), m["steel"], self.cosh, (0, 0, 0), 0.008)
        _prim_box("jaw", (0.06, 0.1, 0.05), (0.29, 0, -0.02), m["steel"], self.cosh, (0, 0, 0), 0.01)
        _prim_box("gap", (0.04, 0.04, 0.06), (0.31, 0, -0.02), m["dark"], self.cosh, (0, 0, 0), 0)


class Gorilla(AM.Agent):
    """A great silverback in a tuxedo, with a banana for a cosh. The bow tie
    and cummerbund are the accent."""

    def _materials(self, c):
        return {
            "fur": fur("fur", (0.06, 0.06, 0.07)),
            "silver": fur("silver", (0.32, 0.32, 0.34), 90.0),
            "skin": _principled("skin", (0.16, 0.14, 0.13), 0.55, coat=0.2),
            "tux": _fabric("tux", (0.03, 0.03, 0.035), scale=260, strength=0.1, sheen=0.4),
            "satin": _principled("satin", (0.02, 0.02, 0.025), 0.2, coat=0.6),
            "shirt": _principled("shirt", (0.92, 0.92, 0.9), 0.5),
            "tie": accent("tie", 0.3, coat=0.5),
            "sash": accent("sash", 0.35, coat=0.3, shade=0.85),
            "eye": _principled("eye", (0.12, 0.06, 0.02), 0.1, coat=1.0),
            "banana": _principled("banana", (0.95, 0.8, 0.2), 0.45),
            "stalk": _principled("stalk", (0.3, 0.22, 0.1), 0.6),
        }

    def _body(self, m):
        self.points = {}
        self.coat = SkinPart(
            "jacket", m["tux"],
            ["coat_neck", "chest", "spine", "pelvis", "sh_l", "elbow_l", "wrist_l", "sh_r", "elbow_r", "wrist_r"],
            [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5), (5, 6), (1, 7), (7, 8), (8, 9)],
            [(0.15, 0.2), (0.21, 0.31), (0.18, 0.25), (0.17, 0.23), 0.11, 0.095, 0.085, 0.11, 0.095, 0.085],
            self.rig)
        self.legs = SkinPart(
            "trousers", m["tux"],
            ["pelvis", "hip_l", "knee_l", "ankle_l", "hip_r", "knee_r", "ankle_r"],
            [(0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 6)],
            [(0.15, 0.21), 0.1, 0.085, 0.075, 0.1, 0.085, 0.075],
            self.rig)
        self.shoes = SkinPart(
            "feet", m["skin"],
            ["ankle_l", "toe_l", "heel_l", "ankle_r", "toe_r", "heel_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [(0.065, 0.07), (0.06, 0.075), (0.055, 0.055), (0.065, 0.07), (0.06, 0.075), (0.055, 0.055)],
            self.rig)
        self.gloves = SkinPart(
            "hands", m["skin"],
            ["wrist_l", "hand_l", "thumb_l", "wrist_r", "hand_r", "thumb_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [0.065, (0.06, 0.075), 0.03, 0.065, (0.06, 0.075), 0.03],
            self.rig)
        self.neck = SkinPart("neck", m["fur"], ["chest_top", "head_base"], [(0, 1)], [0.12, 0.12], self.rig, 1)
        self.parts = [self.coat, self.legs, self.shoes, self.gloves, self.neck]

    def _head(self, m, colors):
        self.attach["head"] = _empty("head_rig", self.rig)
        head = _empty("head_scale", self.attach["head"])
        head.scale = (1.3, 1.3, 1.3)
        _prim_sphere("skull", 1.0, (-0.01, 0, 0.07), (0.15, 0.15, 0.16), m["fur"], head, 32)
        _prim_sphere("crest", 1.0, (-0.04, 0, 0.17), (0.11, 0.06, 0.08), m["fur"], head, 20)
        _prim_sphere("silver", 1.0, (-0.08, 0, 0.06), (0.08, 0.14, 0.12), m["silver"], head, 20)
        # The face: a leathery muzzle under a heavy brow.
        _prim_sphere("face", 1.0, (0.09, 0, 0.04), (0.08, 0.115, 0.1), m["skin"], head, 24)
        _prim_sphere("muzzle", 1.0, (0.125, 0, -0.03), (0.07, 0.1, 0.065), m["skin"], head, 24)
        _prim_sphere("brow", 1.0, (0.135, 0, 0.085), (0.035, 0.12, 0.028), m["skin"], head, 20)
        for s in (1, -1):
            _prim_sphere("eye", 0.016, (0.152, 0.04 * s, 0.055), (1, 1, 1), m["eye"], head, 12)
            _prim_sphere("nostril", 0.014, (0.19, 0.018 * s, -0.01), (0.6, 1, 0.8), m["satin"], head, 10)
            _prim_sphere("ear", 1.0, (0.01, 0.15 * s, 0.05), (0.02, 0.02, 0.03), m["skin"], head, 12)

    def _tailoring(self, m):
        chest = _empty("chest_rig", self.rig)
        spine = _empty("spine_rig", self.rig)
        self.attach.update({"chest": chest, "spine": spine})
        # Shirt front, satin lapels, a bow tie and a cummerbund.
        _prim_sphere("shirt", 1.0, (0.185, 0, -0.02), (0.035, 0.1, 0.16), m["shirt"], chest, 20)
        for s in (1, -1):
            lap = _prim_box("lapel", (0.02, 0.06, 0.24), (0.19, 0.085 * s, -0.01), m["satin"], chest,
                            (math.radians(-20 * s), 0, 0), 0.005)
            lap.scale = (1, 1, 1)
            _prim_sphere("bow", 1.0, (0.215, 0.035 * s, 0.13), (0.018, 0.035, 0.025), m["tie"], chest, 12)
        _prim_sphere("knot", 0.016, (0.225, 0, 0.13), (1, 1, 1), m["tie"], chest, 10)
        band = _lathe("cummerbund", [(0.178, -0.05), (0.18, 0.05)], m["sash"], spine, 40, cap_top=False)
        band.scale = (1.0, 1.36, 1.0)
        band.modifiers.new("thick", "SOLIDIFY").thickness = 0.02
        for z in (-0.03, 0.0, 0.03):
            _prim_box("pleat", (0.01, 0.2, 0.004), (0.185, 0, z), m["satin"], spine, (0, 0, 0), 0)

    def _cosh(self, m):
        """A banana instead of a cosh."""
        hand = _empty("hand_r_rig", self.rig)
        self.attach["hand_r"] = hand
        self.cosh = _empty("cosh", hand)
        b = SkinPart("banana", m["banana"], ["a", "b", "c", "d"], [(0, 1), (1, 2), (2, 3)],
                     [0.02, 0.035, 0.034, 0.015], self.cosh, 2)
        b.update({"a": Vector((-0.02, 0, -0.02)), "b": Vector((0.1, 0, 0.01)), "c": Vector((0.22, 0, 0.0)),
                  "d": Vector((0.3, 0, -0.05))})
        _prim_sphere("stalk", 0.012, (-0.03, 0, -0.02), (1, 1, 1), m["stalk"], self.cosh, 8)


class Ghost(AM.Agent):
    """A ghost in a sheet (the accent: the whole sheet takes the player's
    colour), with eye holes, floating along, rattling a ball and chain."""

    def _materials(self, c):
        return {
            "sheet": accent("sheet", fabric=True),
            "hole": _principled("hole", (0.005, 0.005, 0.008), 0.9),
            "iron": _principled("iron", (0.2, 0.2, 0.22), 0.4, metal=0.9),
            "chain": _principled("chain", (0.5, 0.5, 0.52), 0.3, metal=1.0),
        }

    def _body(self, m):
        self.points = {}
        self.coat = SkinPart(
            "sheet", m["sheet"],
            ["crown", "head_c", "coat_neck", "chest", "spine", "pelvis", "skirt", "hem",
             "sh_l", "elbow_l", "wrist_l", "flap_l", "sh_r", "elbow_r", "wrist_r", "flap_r"],
            [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 7),
             (3, 8), (8, 9), (9, 10), (10, 11), (3, 12), (12, 13), (13, 14), (14, 15)],
            [0.05, (0.2, 0.21), (0.16, 0.19), (0.22, 0.28), (0.24, 0.3), (0.27, 0.32), (0.3, 0.34), (0.34, 0.37),
             0.1, 0.085, 0.09, 0.05, 0.1, 0.085, 0.09, 0.05],
            self.rig)
        self.parts = [self.coat]

    def extra_points(self, J, P):
        P["head_c"] = (J["head"] @ Matrix.Translation((0.0, 0, 0.1))).to_translation()
        P["crown"] = (J["head"] @ Matrix.Translation((-0.01, 0, 0.3))).to_translation()
        P["hem"] = (J["pelvis"] @ Matrix.Translation((0.03, 0, -0.78))).to_translation()
        for s in ("l", "r"):
            P["flap_" + s] = (J["hand_" + s] @ Matrix.Translation((0.0, 0, -0.06))).to_translation()

    def _head(self, m, colors):
        self.attach["head"] = _empty("head_rig", self.rig)
        head = self.attach["head"]
        # Two eye holes and a round "ooh" of a mouth, cut in the sheet.
        for s in (1, -1):
            e = _prim_sphere("eyehole", 1.0, (0.192, 0.07 * s, 0.14), (0.012, 0.035, 0.048), m["hole"], head, 16)
            e.rotation_euler = (math.radians(12 * s), 0, 0)
        _prim_sphere("mouthhole", 1.0, (0.198, 0, 0.04), (0.012, 0.032, 0.04), m["hole"], head, 16)

    def _tailoring(self, m):
        pass

    def _cosh(self, m):
        """A ball and chain instead of a cosh."""
        hand = _empty("hand_r_rig", self.rig)
        self.attach["hand_r"] = hand
        self.cosh = _empty("cosh", hand)
        for k in range(5):
            link = _lathe("link", [(0.02, -0.006), (0.028, 0.0), (0.02, 0.006)], m["chain"], self.cosh, 12,
                          cap_top=False)
            link.location = (0.04 + k * 0.045, 0, -0.02)
            link.rotation_euler = (math.radians(90 * (k % 2)), math.radians(90), 0)
        _prim_sphere("ball", 0.065, (0.3, 0, -0.02), (1, 1, 1), m["iron"], self.cosh, 20)


class Box(AM.Agent):
    """The oldest disguise in the book: a cardboard box with legs sticking
    out of the bottom and a pair of eyes peering through a slot. The parcel
    tape and the shipping label are the accent."""

    def _materials(self, c):
        return {
            "card": _fabric("card", (0.56, 0.4, 0.23), scale=40, strength=0.15, rough=0.9, sheen=0.0),
            "card_dark": _principled("card_dark", (0.3, 0.2, 0.11), 0.9),
            "tape": accent("tape", 0.35, coat=0.4),
            "label": accent("label", 0.7, shade=1.0),
            "ink": _principled("ink", (0.05, 0.05, 0.06), 0.8),
            "slot": _principled("slot", (0.01, 0.01, 0.012), 0.9),
            "eye": _principled("eye", (0.96, 0.96, 0.93), 0.2, coat=0.6),
            "pupil": _principled("pupil", (0.01, 0.01, 0.01), 0.1, coat=1.0),
            "trousers": _fabric("trousers", (0.06, 0.065, 0.08), scale=260, strength=0.15),
            "sleeve": _fabric("sleeve", (0.12, 0.12, 0.14), scale=200, strength=0.15),
            "glove": _principled("glove", (0.035, 0.03, 0.03), 0.28, coat=0.4),
            "shoe": _principled("shoe", (0.02, 0.02, 0.022), 0.15, coat=0.8),
            "paper": _principled("paper", (0.88, 0.86, 0.8), 0.7),
        }

    def _body(self, m):
        self.points = {}
        self.legs = SkinPart(
            "trousers", m["trousers"],
            ["pelvis", "hip_l", "knee_l", "ankle_l", "hip_r", "knee_r", "ankle_r"],
            [(0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 6)],
            [(0.12, 0.18), 0.085, 0.07, 0.06, 0.085, 0.07, 0.06],
            self.rig)
        self.shoes = SkinPart(
            "shoes", m["shoe"],
            ["ankle_l", "toe_l", "heel_l", "ankle_r", "toe_r", "heel_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [(0.05, 0.055), (0.045, 0.05), (0.045, 0.048), (0.05, 0.055), (0.045, 0.05), (0.045, 0.048)],
            self.rig)
        self.coat = SkinPart(
            "sleeves", m["sleeve"],
            ["sh_l", "elbow_l", "wrist_l", "sh_r", "elbow_r", "wrist_r"],
            [(0, 1), (1, 2), (3, 4), (4, 5)],
            [0.07, 0.06, 0.055, 0.07, 0.06, 0.055],
            self.rig)
        self.gloves = SkinPart(
            "gloves", m["glove"],
            ["wrist_l", "hand_l", "thumb_l", "wrist_r", "hand_r", "thumb_r"],
            [(0, 1), (0, 2), (3, 4), (3, 5)],
            [(0.04, 0.045), (0.042, 0.052), 0.02, (0.04, 0.045), (0.042, 0.052), 0.02],
            self.rig)
        self.parts = [self.legs, self.shoes, self.coat, self.gloves]

    def _head(self, m, colors):
        self.attach["head"] = _empty("head_rig", self.rig)   # (inside the box)

    def _tailoring(self, m):
        spine = _empty("spine_rig", self.rig)
        self.attach["spine"] = spine
        w, d, h = 0.5, 0.58, 0.92
        z = 0.24
        _prim_box("box", (w, d, h), (0.0, 0, z), m["card"], spine, (0, 0, 0), 0.008)
        # Top flaps, folded half up.
        for s in (1, -1):
            _prim_box("flap", (w * 0.98, d * 0.48, 0.01), (0.0, d * 0.25 * s, z + h / 2 + 0.06), m["card"], spine,
                      (math.radians(-35 * s), 0, 0), 0.003)
        # Parcel tape over the top and down the front and back.
        _prim_box("tape_top", (w + 0.004, 0.09, 0.006), (0, 0, z + h / 2 + 0.002), m["tape"], spine, (0, 0, 0), 0)
        for x in (1, -1):
            _prim_box("tape_side", (0.006, 0.09, 0.24), (x * (w / 2 + 0.002), 0, z + h / 2 - 0.12), m["tape"], spine,
                      (0, 0, 0), 0)
        # A shipping label on each side, with lines of ink and an arrow.
        for y in (1, -1):
            _prim_box("label", (0.26, 0.006, 0.18), (-0.02, y * (d / 2 + 0.003), z - 0.12), m["label"], spine,
                      (0, 0, 0), 0)
            for k in range(3):
                _prim_box("line", (0.18, 0.004, 0.012), (-0.02, y * (d / 2 + 0.007), z - 0.07 - k * 0.04), m["ink"],
                          spine, (0, 0, 0), 0)
            _prim_box("arrow", (0.03, 0.004, 0.12), (0.12, y * (d / 2 + 0.007), z + 0.18), m["card_dark"], spine,
                      (0, 0, 0), 0)
        # The eye slot, and two eyes peering out of it.
        _prim_box("slot", (0.012, 0.26, 0.06), (w / 2 + 0.002, 0, z + 0.26), m["slot"], spine, (0, 0, 0), 0)
        for s in (1, -1):
            _prim_sphere("eye", 0.026, (w / 2 - 0.006, 0.05 * s, z + 0.26), (1, 1, 1), m["eye"], spine, 12)
            _prim_sphere("pupil", 0.012, (w / 2 + 0.014, 0.05 * s, z + 0.258), (0.5, 1, 1), m["pupil"], spine, 10)

    def _cosh(self, m):
        """A rolled-up newspaper instead of a cosh."""
        hand = _empty("hand_r_rig", self.rig)
        self.attach["hand_r"] = hand
        self.cosh = _empty("cosh", hand)
        roll = _lathe("paper", [(0.0, 0.0), (0.035, 0.0), (0.035, 0.34), (0.0, 0.34)], m["paper"], self.cosh, 20,
                      cap_top=False)
        roll.rotation_euler = (0, math.radians(90), 0)
        roll.location = (-0.04, 0, -0.02)
        for k in range(4):
            band = _lathe("print", [(0.0362, 0.0), (0.0362, 0.03)], m["ink"], self.cosh, 20, cap_top=False)
            band.rotation_euler = (0, math.radians(90), 0)
            band.location = (0.02 + k * 0.07, 0, -0.02)


SKINS = {"alien": Alien, "monster": Monster, "robot": Robot, "gorilla": Gorilla, "ghost": Ghost, "box": Box}
