class_name PresentationConfig
extends Resource
## Tunables for the experience/readability layer (Experience Addendum v1.0). All values
## are first-pass, not playtested; edit resources/balance/presentation.tres.

# ---- observation (sec 1.2)
@export var observe_range: float = 240.0          # visual notice radius from the player
@export var sample_interval: float = 0.2          # 5 Hz observation sampling
@export var max_records: int = 160
@export var max_facts: int = 8
@export var inspector_autoclose: float = 10.0
@export var hover_delay: float = 0.45

# ---- contextual symbols (sec 4)
@export var icon_life: Dictionary = {&"q": 0.65, &"bang": 0.9, &"drop": 0.75, &"z": 0.8, &"food": 0.75, &"injury": 0.75, &"contest": 0.9, &"growth": 0.8}
@export var icon_priority: Dictionary = {&"bang": 6, &"injury": 5, &"contest": 4, &"growth": 3, &"q": 2, &"drop": 1, &"z": 1, &"food": 1}
@export var max_icons: int = 6
@export var max_icons_per_group: int = 2
@export var max_routine_icons: int = 2
@export var icon_cooldown: float = 5.0
@export var combat_window: float = 2.0
@export var combat_clear_radius: float = 64.0
@export var injury_frac: float = 0.4

# ---- activity feed (sec 5)
@export var feed_brief_time: float = 4.0
@export var feed_group_window: float = 3.0
@export var feed_insert_gap: float = 1.5
@export var feed_history: int = 60
@export var feed_rows: int = 5
@export var feed_drink_repeat: float = 25.0       # same herd's drink visit is reported once per this long
@export var feed_alarm_repeat: float = 20.0       # same herd's panic is reported once per this long

# ---- traces (sec 7)
@export var track_step: float = 18.0
@export var track_step_run: float = 12.0
@export var track_life: float = 18.0
@export var track_cap: int = 120
@export var wake_life: float = 1.1
@export var wake_interval: float = 0.6
@export var wake_cap: int = 48
@export var ripple_life: float = 0.8
@export var ripple_interval: float = 2.0
@export var wound_life: float = 22.0
@export var wound_step: float = 20.0
@export var wound_gap: float = 1.0
@export var wound_cap: int = 48
@export var remains_life: float = 25.0
@export var remains_cap: int = 12
@export var trace_cell: float = 16.0
@export var trace_per_cell: int = 2
@export var visible_trace_cap: int = 36
@export var visible_caps: Dictionary = {&"track": 24, &"wake": 12, &"wound": 12, &"remains": 6}
@export var teleport_jump: float = 40.0

# ---- wound-evidence investigation (sec 7, behind a flag; default OFF until validated)
@export var wound_ai_enabled: bool = false
@export var wound_ai_radius: float = 32.0
@export var wound_ai_max_age: float = 10.0
@export var wound_ai_conf: float = 0.35
@export var wound_ai_expiry: float = 8.0
@export var wound_ai_gap: float = 5.0

# ---- audio (sec 8). Linear volumes; converted with linear_to_db.
@export var vol_master: float = 0.8
@export var vol_player: float = 0.85
@export var vol_wildlife: float = 0.65
@export var vol_ambience: float = 0.25
@export var max_voices: int = 8
@export var max_low_voices: int = 3
@export var full_volume_radius: float = 12.0
@export var submerged_mix: float = 0.35
# key: [range px, per-source cooldown s, priority 0 low / 1 medium / 2 high]
@export var sounds: Dictionary = {
	&"snap": [45.0, 0.3, 2], &"miss": [45.0, 0.3, 2], &"splash": [55.0, 0.5, 2],
	&"struggle": [45.0, 1.2, 2], &"alarm": [85.0, 4.0, 2], &"hiss": [55.0, 4.0, 2],
	&"hoof": [42.0, 0.45, 0], &"drink": [32.0, 2.0, 0], &"feed": [35.0, 1.5, 0], &"wake": [28.0, 1.2, 0],
}
