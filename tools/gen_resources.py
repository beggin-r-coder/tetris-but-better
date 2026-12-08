#!/usr/bin/env python3
"""Generates game mode, theme and rules resources (.tres) for GRAVITY//SHIFT.
Edit the tables below and re-run:  python3 tools/gen_resources.py
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "resources")

def col(h):
    h = h.lstrip("#")
    a = 1.0
    if len(h) == 8:
        a = int(h[6:8], 16) / 255
    r, g, b = (int(h[i:i+2], 16) / 255 for i in (0, 2, 4))
    return f"Color({r:.4f}, {g:.4f}, {b:.4f}, {a:.4f})"

def val(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str) and v.startswith("#"):
        return col(v)
    if isinstance(v, str) and v.startswith("Color("):
        return v
    if isinstance(v, str) and v.startswith("&"):
        return f'&"{v[1:]}"'
    if isinstance(v, str):
        return '"' + v.replace('"', '\\"') + '"'
    if isinstance(v, list):
        if v and isinstance(v[0], str) and v[0].startswith("#"):
            return "PackedColorArray(" + ", ".join(col(c)[6:-1] for c in v) + ")"
        if v and isinstance(v[0], int):
            return "PackedInt32Array(" + ", ".join(str(x) for x in v) + ")"
        return "PackedStringArray(" + ", ".join(f'"{x}"' for x in v) + ")"
    return str(v)

def write(path, script, cls, props):
    lines = [f'[gd_resource type="Resource" script_class="{cls}" load_steps=2 format=3]', "",
             f'[ext_resource type="Script" path="{script}" id="1"]', "", "[resource]",
             'script = ExtResource("1")']
    for k, v in props.items():
        lines.append(f"{k} = {val(v)}")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")

# GravitySequence: 0 CLOCKWISE, 1 COUNTER, 2 PENDULUM, 3 CHAOS. SettleMode: 0 CELLS, 1 CLUSTERS
MODES = [
    dict(id="&shift", display_name="SHIFT", tagline="The flagship experience.",
         description="Gravity rotates every six placements. Read the meter, shape the stack, and let the shift do the work.",
         accent="#77e8ff", icon="&shift", shift_interval=6, gravity_sequence=0, settle_mode=0),
    dict(id="&zen", display_name="ZEN", tagline="No pressure. Just flow.",
         description="Slower pieces, gentle shifts and a calm soundtrack. Topping out simply resets the board.",
         accent="#5bffb0", icon="&zen", shift_interval=8, speed_factor=0.55, max_level=10,
         lock_delay_ms=700, competitive=False, calm_presentation=True, reset_on_top_out=True, score_multiplier=0.5),
    dict(id="&time_attack", display_name="TIME ATTACK", tagline="Two minutes. Everything counts.",
         description="A fixed two-minute sprint. Combos and cascades are your only route to the top.",
         accent="#ffb45c", icon="&time", shift_interval=5, start_level=3, speed_factor=1.0, time_limit_ms=120000),
    dict(id="&daily", display_name="DAILY SHIFT", tagline="One seed. Everyone, every day.",
         description="The same starting board, piece sequence and gravity pattern for the whole day. Scores are kept on this device.",
         accent="#a78bfa", icon="&daily", shift_interval=6, gravity_sequence=2, garbage_rows=3, daily=True, unlock_level=2),
    dict(id="&chaos", display_name="CHAOS", tagline="Unpredictable gravity.",
         description="Shifts every four placements in a seeded random direction, and blocks fall as connected structures, so chain reactions run deep.",
         accent="#ff5470", icon="&chaos", shift_interval=4, gravity_sequence=3, settle_mode=1,
         start_level=3, speed_factor=1.15, score_multiplier=1.5, unlock_level=3),
]

PAL = {
    # Optical crystal: aquamarine, amethyst, rose quartz, amber, sapphire,
    # emerald, ruby, moonstone (slot order matches the other palettes).
    "optical":  ["#39cde0", "#9165e8", "#e779ae", "#e8b65d", "#5285ed", "#43cfa1", "#e85d78", "#9fb4d8"],
    "aurora":   ["#77e8ff", "#a78bfa", "#ff4fb8", "#ffc24d", "#5b8cff", "#5bffb0", "#ff6b8a", "#4de0d0"],
    "obsidian": ["#f2f4f8", "#aeb4c0", "#6f7786", "#dfe3ea", "#8f96a3", "#c4c9d2", "#5c6370", "#e9ecf1"],
    "cryo":     ["#cfefff", "#8fd8ff", "#5fb8ff", "#e8f7ff", "#a8c8ff", "#7fe6ff", "#b9e2f5", "#4c9eea"],
    "inferno":  ["#ff6a2b", "#ffb347", "#ff3d3d", "#ffd36b", "#e8501c", "#ff8f3a", "#c9302c", "#ffe08a"],
    "matrix":   ["#39ff88", "#1fd16b", "#9dffb8", "#2bb673", "#6cff9e", "#14a85a", "#c4ffd6", "#4dff7c"],
    "sakura":   ["#ffb7d5", "#d9a7ff", "#ff8fb8", "#f4cfff", "#c49bff", "#ffd1e3", "#e58fd0", "#ffc4e6"],
    "cosmos":   ["#8a6bff", "#4f5bff", "#d16bff", "#6be0ff", "#ff6bd6", "#5a3dd8", "#b5a3ff", "#3d8bff"],
    "chromium": ["#e6ebf2", "#b9c3d1", "#8e9bb0", "#d4dce8", "#a6b2c4", "#f2f5fa", "#7d8aa0", "#c8d1de"],
}

THEMES = [
    dict(id="&optical", display_name="OPTICAL", description="Polished optical crystal under soft studio light.", unlock_level=0,
         background_top="#050609", background_bottom="#0a0c14", surface="#11141d", accent="#7fe3f0", accent2="#a98bfa", highlight="#f1f4f8",
         grid="Color(0.106, 0.125, 0.169, 1)",
         glass_opacity=0.66, bevel_width=0.17, glass_depth=0.78, fresnel_strength=0.85, specular_strength=0.8,
         specular_softness=0.55, iridescence_strength=0.28, emission_strength=0.1, shadow_strength=0.45,
         environment_tint="#8fd8ff", environment_tint2="#b49cff", shatter=0, ambient=1),
    dict(id="&aurora", display_name="AURORA", description="Iridescent glass washed in flowing northern light.", unlock_level=0,
         background_top="#06070c", background_bottom="#101326", accent="#77e8ff", accent2="#ff3da5", highlight="#eafbff",
         glass_opacity=0.72, glass_depth=0.65, fresnel_strength=0.95, specular_strength=0.75, iridescence_strength=0.7,
         emission_strength=0.18, environment_tint="#77e8ff", environment_tint2="#ff7fd0", shatter=0, ambient=1),
    dict(id="&obsidian", display_name="OBSIDIAN", description="Black glass. White light. Nothing else.", unlock_level=2,
         background_top="#040404", background_bottom="#0c0d10", accent="#f2f4f8", accent2="#8f96a3", highlight="#ffffff",
         glass_opacity=0.92, glass_depth=0.95, fresnel_strength=1.1, specular_strength=1.0, specular_softness=0.35,
         iridescence_strength=0.05, emission_strength=0.02, environment_tint="#ffffff", environment_tint2="#c9ced8", shatter=0, ambient=0),
    dict(id="&cryo", display_name="CRYO", description="Frozen crystal under pale arctic light.", unlock_level=4,
         background_top="#050a11", background_bottom="#0c1826", accent="#9fe4ff", accent2="#e8f7ff", highlight="#ffffff",
         glass_opacity=0.7, glass_depth=0.6, fresnel_strength=1.0, specular_strength=0.85, iridescence_strength=0.15,
         emission_strength=0.1, frost_amount=0.75, environment_tint="#cfefff", environment_tint2="#9fc8ff",
         shatter=2, ambient=4, particle_gravity=600.0),
    dict(id="&inferno", display_name="INFERNO", description="Molten glass that breaks into embers.", unlock_level=6,
         background_top="#0b0504", background_bottom="#1a0a06", accent="#ff8f3a", accent2="#ff3d3d", highlight="#fff1d6",
         glass_opacity=0.84, glass_depth=0.55, fresnel_strength=0.7, specular_strength=0.6, specular_softness=0.75,
         iridescence_strength=0.05, emission_strength=0.45, environment_tint="#ffb070", environment_tint2="#ff5a3a",
         shatter=5, ambient=3, particle_gravity=-120.0),
    dict(id="&matrix", display_name="MATRIX", description="Emerald signal glass on absolute black.", unlock_level=8,
         background_top="#020403", background_bottom="#04100a", accent="#39ff88", accent2="#9dffb8", highlight="#e6fff0",
         glass_opacity=0.8, bevel_width=0.12, glass_depth=0.6, fresnel_strength=0.7, specular_strength=0.55, specular_softness=0.3,
         iridescence_strength=0.0, emission_strength=0.3, environment_tint="#7dffb0", environment_tint2="#2bb673",
         shatter=1, ambient=6, particle_gravity=500.0, corner_radius=0.06),
    dict(id="&sakura", display_name="SAKURA", description="Pearlescent glass in lavender dusk.", unlock_level=10,
         background_top="#0c070f", background_bottom="#1b1120", accent="#ffb7d5", accent2="#d9a7ff", highlight="#fff3f8",
         glass_opacity=0.74, glass_depth=0.5, fresnel_strength=0.9, specular_strength=0.7, specular_softness=0.7,
         iridescence_strength=0.45, emission_strength=0.14, environment_tint="#ffd1e8", environment_tint2="#d9b8ff",
         shatter=6, ambient=5, particle_gravity=180.0, corner_radius=0.26),
    dict(id="&cosmos", display_name="COSMOS", description="Galaxy-infused crystal adrift in deep space.", unlock_level=13,
         background_top="#05040c", background_bottom="#0f0a24", accent="#8a6bff", accent2="#ff6bd6", highlight="#f2edff",
         glass_opacity=0.78, glass_depth=0.8, fresnel_strength=0.9, specular_strength=0.75, iridescence_strength=0.55,
         emission_strength=0.2, frost_amount=0.2, environment_tint="#8a6bff", environment_tint2="#ff8fe0",
         shatter=7, ambient=2, particle_gravity=60.0),
    dict(id="&chromium", display_name="CHROMIUM", description="Liquid chrome, machined to the micron.", unlock_level=16,
         background_top="#06070a", background_bottom="#13161b", accent="#d4dce8", accent2="#77e8ff", highlight="#ffffff",
         glass_opacity=0.97, bevel_width=0.2, glass_depth=0.3, fresnel_strength=1.2, specular_strength=1.1, specular_softness=0.3,
         iridescence_strength=0.1, emission_strength=0.0, metallic=1.0, environment_tint="#e8eef7", environment_tint2="#9fb0c8",
         shatter=4, ambient=0, corner_radius=0.1),
]

def main():
    for m in MODES:
        write(os.path.join(ROOT, "modes", m["id"][1:] + ".tres"), "res://core/game_modes/game_mode_config.gd", "GameModeConfig", m)
    for t in THEMES:
        tid = t["id"][1:]
        props = dict(t)
        props["piece_colors"] = PAL[tid]
        write(os.path.join(ROOT, "themes", tid + ".tres"), "res://core/themes/theme_definition.gd", "ThemeDefinition", props)
    write(os.path.join(ROOT, "rules", "default_rules.tres"), "res://core/scoring/score_rules.gd", "ScoreRules", {})
    print(f"Wrote {len(MODES)} modes, {len(THEMES)} themes, rules")

if __name__ == "__main__":
    main()
