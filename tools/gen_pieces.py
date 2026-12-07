#!/usr/bin/env python3
"""Generates the default GRAVITY//SHIFT piece library as Godot .tres files.

The piece set mixes 3-, 4- and 5-cell shapes. Edit PIECES and re-run:
    python3 tools/gen_pieces.py
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "resources", "pieces")

# id, name, cells, pivot2, color_slot, weight
PIECES = [
    ("beam",   "Beam",   [(0,1),(1,1),(2,1),(3,1)], (4,4), 0, 2),
    ("core",   "Core",   [(0,0),(1,0),(0,1),(1,1)], (2,2), 1, 2),
    ("prism",  "Prism",  [(1,0),(0,1),(1,1),(2,1)], (3,3), 2, 2),
    ("hook",   "Hook",   [(2,0),(0,1),(1,1),(2,1)], (3,3), 3, 2),
    ("latch",  "Latch",  [(0,0),(0,1),(1,1),(2,1)], (3,3), 4, 2),
    ("step",   "Step",   [(1,0),(2,0),(0,1),(1,1)], (3,3), 5, 2),
    ("stair",  "Stair",  [(0,0),(1,0),(1,1),(2,1)], (3,3), 6, 2),
    ("shard",  "Shard",  [(0,0),(1,0),(0,1)],       (2,2), 7, 1),
    ("rail",   "Rail",   [(0,1),(1,1),(2,1)],       (3,3), 0, 1),
    ("nova",   "Nova",   [(1,0),(0,1),(1,1),(2,1),(1,2)], (3,3), 2, 1),
    ("vertex", "Vertex", [(0,0),(0,1),(0,2),(1,2),(2,2)], (3,3), 4, 1),
]

def v2list(cells):
    return "Array[Vector2i]([" + ", ".join(f"Vector2i({x}, {y})" for x, y in cells) + "])"

def main():
    os.makedirs(ROOT, exist_ok=True)
    lib_ext = ['[ext_resource type="Script" path="res://core/pieces/piece_library.gd" id="lib"]',
               '[ext_resource type="Script" path="res://core/pieces/piece_definition.gd" id="def"]']
    refs = []
    for i, (pid, name, cells, piv, slot, weight) in enumerate(PIECES):
        rotate = "false" if pid == "core" else "true"
        body = f'''[gd_resource type="Resource" script_class="PieceDefinition" load_steps=2 format=3]

[ext_resource type="Script" path="res://core/pieces/piece_definition.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"{pid}"
display_name = "{name}"
cells = {v2list(cells)}
pivot2 = Vector2i({piv[0]}, {piv[1]})
color_slot = {slot}
spawn_weight = {weight}
can_rotate = {rotate}
'''
        with open(os.path.join(ROOT, f"{pid}.tres"), "w") as f:
            f.write(body)
        lib_ext.append(f'[ext_resource type="Resource" path="res://resources/pieces/{pid}.tres" id="p{i}"]')
        refs.append(f'ExtResource("p{i}")')
    lib = f'''[gd_resource type="Resource" script_class="PieceLibrary" load_steps={len(PIECES) + 3} format=3]

{chr(10).join(lib_ext)}

[resource]
script = ExtResource("lib")
pieces = Array[ExtResource("def")]([{", ".join(refs)}])
'''
    with open(os.path.join(ROOT, "default_library.tres"), "w") as f:
        f.write(lib)
    print(f"Wrote {len(PIECES)} pieces")

if __name__ == "__main__":
    main()
