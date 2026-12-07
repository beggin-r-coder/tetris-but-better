class_name GameModeConfig
extends Resource
## Data-driven description of a game mode. GameSession reads only this.

enum GravitySequence { CLOCKWISE, COUNTER_CLOCKWISE, PENDULUM, CHAOS }
enum SettleMode { CELLS, CLUSTERS }

@export var id: StringName = &"shift"
@export var display_name: String = "SHIFT"
@export var tagline: String = ""
@export_multiline var description: String = ""
@export var accent: Color = Color("77e8ff")
@export var icon: StringName = &"shift"

@export_group("Board")
@export_range(8, 16) var board_size: int = 12
## Rows of seeded garbage (bottom of the starting orientation).
@export_range(0, 8) var garbage_rows: int = 0
## Optional fixed starting board, relative rows top->bottom ('.' empty).
@export var initial_rows: PackedStringArray = PackedStringArray()

@export_group("Gravity")
@export var gravity_enabled: bool = true
@export_range(1, 30) var shift_interval: int = 6
@export var gravity_sequence: GravitySequence = GravitySequence.CLOCKWISE
@export var settle_mode: SettleMode = SettleMode.CELLS

@export_group("Pacing")
@export_range(1, 30) var start_level: int = 1
@export_range(1, 30) var max_level: int = 30
@export var speed_factor: float = 1.0
@export_range(0, 600000) var time_limit_ms: int = 0
@export_range(0, 2000) var lock_delay_ms: int = 450
@export_range(0, 60) var max_lock_resets: int = 15
@export_range(0, 6) var preview_count: int = 3
@export var hold_enabled: bool = true
@export var score_multiplier: float = 1.0

@export_group("Session")
## Competitive modes never allow continues or rewarded advantages.
@export var competitive: bool = true
@export var daily: bool = false
## Softer presentation (Zen).
@export var calm_presentation: bool = false
## Zen: topping out clears the board and play continues.
@export var reset_on_top_out: bool = false
## Fixed seed (0 = random / daily-derived).
@export var fixed_seed: int = 0
## Forced opening piece ids (puzzles / daily).
@export var piece_sequence: PackedStringArray = PackedStringArray()

@export_group("Unlock")
@export var unlock_level: int = 0
