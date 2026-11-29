class_name AdaptationData
extends Resource
## One adaptation card (spec 8.2). Modifiers are applied by AdaptationController.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Percent-of-stage-base stat bonuses, summed per stat then applied once.
@export var stat_pct: Dictionary = {}
## Action multiplier overrides / factors keyed by name (see BalanceConfig).
@export var action: Dictionary = {}
