#!/usr/bin/env python3
"""
Phase 1 Modular 1x1x1 Block Generator for Dawn & Bastion (Blender `bpy` -> `.glb`).

Usage (when Blender 4.x is installed):
    blender --background --python tools/blender/generate_phase1_blocks.py -- --out godot/assets/glb

Generates strictly grid-aligned 1.0 x 1.0 x 1.0 low-poly modular blocks whose top
walkway surface sits flush at `Y = 0.0` (Godot Y-up after glTF export, i.e. Blender `Z = 0.0`
with block body occupying `Z in [-1.0, 0.0]`):
  - `block_walkway_straight.glb`
  - `block_cliff_bridgehead.glb`
  - `pillar_monument_arch.glb`
  - `pedestal_star_core.glb`
"""

from __future__ import annotations

import os
import sys


def _parse_out_dir(argv: list[str]) -> str:
    if "--" in argv:
        tail = argv[argv.index("--") + 1 :]
        if "--out" in tail:
            idx = tail.index("--out")
            if idx + 1 < len(tail):
                return tail[idx + 1]
    return os.path.join("godot", "assets", "glb")


def _make_material(bpy_mod, name: str, rgba: tuple[float, float, float, float], roughness: float = 0.78):
    mat = bpy_mod.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def _clear_scene(bpy_mod) -> None:
    bpy_mod.ops.object.select_all(action="SELECT")
    bpy_mod.ops.object.delete(use_global=False)


def _export_glb(bpy_mod, filepath: str) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(filepath)), exist_ok=True)
    bpy_mod.ops.export_scene.gltf(
        filepath=os.path.abspath(filepath),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )


def build_all(out_dir: str) -> None:
    try:
        import bpy  # type: ignore
    except ImportError as exc:
        raise SystemExit(
            "This script must be executed inside Blender (`blender --background --python ...`)."
        ) from exc

    mat_coral = _make_material(bpy, "MonumentCoral", (0.95, 0.64, 0.71, 1.0))
    mat_jade = _make_material(bpy, "MonumentJade", (0.58, 0.84, 0.70, 1.0))
    mat_gold = _make_material(bpy, "MonumentGold", (0.96, 0.74, 0.38, 1.0), roughness=0.55)

    # 1) Standard 1x1x1 walkway block (top surface at Z=0 -> Godot Y=0)
    _clear_scene(bpy)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, -0.5))
    cube = bpy.context.active_object
    cube.name = "WalkwayStraight"
    cube.data.materials.append(mat_coral)
    _export_glb(bpy, os.path.join(out_dir, "block_walkway_straight.glb"))

    # 2) Cliff bridgehead block with subtle gold trim lip at +X edge
    _clear_scene(bpy)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, -0.5))
    base = bpy.context.active_object
    base.name = "BridgeheadBody"
    base.data.materials.append(mat_jade)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.46, 0.0, -0.03))
    lip = bpy.context.active_object
    lip.name = "BridgeheadLip"
    lip.scale = (0.08, 0.96, 0.06)
    lip.data.materials.append(mat_gold)
    _export_glb(bpy, os.path.join(out_dir, "block_cliff_bridgehead.glb"))

    # 3) Monument occlusion test column (radius 0.18, height 2.5)
    _clear_scene(bpy)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.18, depth=2.5, location=(0.0, 0.0, 0.0))
    col = bpy.context.active_object
    col.name = "MonumentOcclusionPillar"
    col.data.materials.append(mat_gold)
    _export_glb(bpy, os.path.join(out_dir, "pillar_monument_arch.glb"))

    # 4) Star Core pedestal block
    _clear_scene(bpy)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, -0.5))
    ped = bpy.context.active_object
    ped.name = "StarCorePedestal"
    ped.data.materials.append(mat_jade)
    _export_glb(bpy, os.path.join(out_dir, "pedestal_star_core.glb"))


if __name__ == "__main__":
    build_all(_parse_out_dir(sys.argv))
