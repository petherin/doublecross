#!/usr/bin/env python3
"""Renders the agents crawling through an air duct, seen side-on.

Used for the vent-shortcut cut-away. Same model and lights as the main
agent sprites, but an orthographic camera looking straight at the agent's
side, so the crawl reads like a cross-section of the duct.

    .blendenv/bin/python tools/blender/build_crawl.py

Writes assets/sprites/crawl_<agent>.png: FRAMES frames in a row, facing right.
The other characters (skins.py) get one per seat colour, their accent parts
painted in it: crawl_<skin>_<colour>.png.

    .blendenv/bin/python tools/blender/build_crawl.py --only alien,monster,robot
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_agents as BA  # noqa: E402
import skins  # noqa: E402

FRAMES = 8
W, H = 288, 176


def _paint_accent(colour):
    """Paints a skin's accent materials in a seat's colour."""
    for m in bpy.data.materials:
        if m.name.startswith(skins.ACCENT) and m.use_nodes:
            p = m.node_tree.nodes.get("Principled BSDF")
            if p is None:
                continue
            shade = 0.5 if m.name.endswith("_dark") else 0.8
            col = (*(c * shade for c in colour), 1.0)
            link = p.inputs["Base Color"].links
            if link:   # (fabric: the colour comes through a mix node)
                mix = link[0].from_node
                mix.inputs["A"].default_value = col
                mix.inputs["B"].default_value = (*(c * shade * 0.6 for c in colour), 1.0)
            else:
                p.inputs["Base Color"].default_value = col


def main():
    from PIL import Image
    out_dir = os.path.join(BA.ROOT, "assets", "sprites")
    jobs = []
    for name, colors in BA.AGENTS.items():
        if BA.ONLY and name not in BA.ONLY.split(","):
            continue
        if name in skins.SKINS:
            jobs += [(f"{name}_{team}", name, c["band"]) for team, c in BA.AGENTS.items() if team not in skins.SKINS]
        else:
            jobs.append((name, name, None))
    for out_name, name, accent in jobs:
        colors = BA.AGENTS[name]
        scene = BA.reset_scene()
        BA.add_lights()
        scene.render.resolution_x = W
        scene.render.resolution_y = H
        scene.render.line_thickness = 2.0
        cam_data = bpy.data.cameras.new("side")
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = 2.5
        cam = bpy.data.objects.new("side", cam_data)
        bpy.context.collection.objects.link(cam)
        cam.location = Vector((0, -8, 0.42))
        cam.rotation_euler = (math.radians(90), 0, 0)
        scene.camera = cam
        agent = BA.make_agent(name, colors)
        if accent:
            _paint_accent(accent)
        sheet = Image.new("RGBA", (W * FRAMES, H), (0, 0, 0, 0))
        for i in range(FRAMES):
            agent.pose("crawl", i, FRAMES)
            path = f"/tmp/crawl_{out_name}_{i}.png"
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            sheet.paste(Image.open(path).convert("RGBA"), (i * W, 0))
            os.remove(path)
        out = os.path.join(out_dir, f"crawl_{out_name}.png")
        sheet.save(out, optimize=True)
        print("wrote", out, flush=True)


if __name__ == "__main__":
    main()
