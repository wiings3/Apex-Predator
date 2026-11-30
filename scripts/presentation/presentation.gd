class_name EcoPresentation
extends Node2D
## Experience layer root (Addendum 1). Read-only adapters over the simulation:
## observation filter, contextual symbols, physical traces, feed model and audio.
## Stepped on simulation time from Ecosystem.step (frozen with the world); drawing
## and audio run per frame from current state. Nothing here writes ecological state
## or consumes ecological RNG.

const PRES_CFG := preload("res://resources/balance/presentation.tres")

var eco
var pc: PresentationConfig
var obs: PlayerObservations
var cues: CueDirector
var feed: ActivityFeed
var audio: EcologyAudio
var trace_layer: Node2D
var cue_layer: Node2D
var lookup: Dictionary = {}
var lookup_n: int = -1
var sample_acc: float = 0.0
var selected_id: int = 0          # inspector selection (UI sets this)
var layers: Dictionary = {"icons": true, "traces": true, "audio": true}   # debug view toggles
var events_seen: int = 0


func setup(p_eco) -> void:
	eco = p_eco
	pc = PRES_CFG
	PresentationSettings.load_once()
	obs = PlayerObservations.new(eco, pc)
	cues = CueDirector.new(eco, pc, obs)
	feed = ActivityFeed.new(eco, pc, obs)
	trace_layer = Node2D.new()
	trace_layer.set_script(preload("res://scripts/presentation/trace_layer.gd"))
	trace_layer.name = "TraceLayer"
	trace_layer.pres = self
	eco.add_child(trace_layer)
	eco.move_child(trace_layer, eco.carcass_layer.get_index())
	cue_layer = Node2D.new()
	cue_layer.set_script(preload("res://scripts/presentation/cue_layer.gd"))
	cue_layer.name = "CueLayer"
	cue_layer.pres = self
	add_child(cue_layer)
	audio = EcologyAudio.new()
	audio.name = "EcologyAudio"
	add_child(audio)
	audio.setup(eco, pc, obs)
	eco.telemetry.emitted.connect(_on_event)


func animal(id: int) -> Animal:
	if id <= 0:
		return null
	if lookup_n != eco.next_id:
		lookup.clear()
		for a in eco.animals:
			lookup[a.entity_id] = a
		for a in eco.graveyard:
			if is_instance_valid(a):
				lookup[a.entity_id] = a
		lookup_n = eco.next_id
	var a = lookup.get(id)
	return a if a != null and is_instance_valid(a) else null


func _on_event(raw: Dictionary) -> void:
	var e = PublicEvents.public(raw)
	if e.is_empty():
		return
	events_seen += 1
	cues.on_event(e)
	feed.on_event(e)
	if layers["audio"]:
		audio.on_event(e)
	match String(e["kind"]):
		"lunge":
			eco.traces.on_disturbance(Vector2(float(e["x"]), float(e["y"])), int(e["ev"]))
		"corpse_removed":
			var cc = null
			for c in eco.carcasses:
				if c.death_id == int(e.get("body", 0)):
					cc = c
			if cc:
				eco.traces.on_remains(cc.global_position, int(e["ev"]))


## Simulation-time step (called at the end of Ecosystem.step).
func sim_step(dt: float) -> void:
	cues.step()
	feed.step()
	sample_acc += dt
	if sample_acc >= pc.sample_interval:
		sample_acc -= pc.sample_interval
		obs.sample()
		if layers["audio"]:
			audio.sample()


func _process(dt: float) -> void:
	if eco == null:
		return
	var cam: Camera2D = eco.get_node_or_null("Camera")
	if cam:
		var vs = get_viewport_rect().size / cam.zoom
		obs.view_rect = Rect2(cam.get_screen_center_position() - vs * 0.5, vs)
		obs.view_valid = true
	audio.update_ambience(dt)
	trace_layer.queue_redraw()
	cue_layer.queue_redraw()


func counters() -> Dictionary:
	return {"icons": cues.icons.size(), "traces": eco.traces.total(), "voices": audio.voices(), "obs_records": obs.records.size(),
		"feed_entries": feed.entries.size(), "feed_merged": int(feed.counters.get("merged", 0)), "feed_dropped": int(feed.counters.get("dropped", 0))}
