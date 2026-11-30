class_name EcologyTelemetry
extends RefCounted
## Bounded ecology event log, counters and 5 s snapshots (spec 13.1).
## Live play keeps a ring buffer; headless tests can stream every line to a file.

var eco
var ring_size: int = 1000
var events: Array = []          # ring buffer of dictionaries
var next_event_id: int = 1
var counters: Dictionary = {}
var snapshots: Array = []       # bounded list of per-5s snapshots (tests read these)
var max_snapshots: int = 1000
var stream: FileAccess = null
## Presentation adapters subscribe here (Experience Addendum 1.1). They receive the
## committed event after it is logged and must never write back into the simulation.
signal emitted(e: Dictionary)
var snap_stream: FileAccess = null


func _init(p_eco, p_ring: int) -> void:
	eco = p_eco
	ring_size = p_ring


func count(key: String, n: int = 1) -> void:
	counters[key] = int(counters.get(key, 0)) + n


func get_count(key: String) -> int:
	return int(counters.get(key, 0))


## Record an event; returns its id so later events can cite it as their cause.
## High-rate presentation transitions (kind "activity") are streamed, counted and
## delivered to subscribers but kept out of the 1,000-event ring so the ring keeps its
## previous coverage of ecological history.
const OFF_RING := ["activity"]


func event(kind: String, data: Dictionary = {}, cause: int = 0) -> int:
	var id = next_event_id
	next_event_id += 1
	var e = {"ev": id, "t": snappedf(eco.sim_time, 0.01), "kind": kind, "cause_ev": cause}
	e.merge(data, true)
	if not OFF_RING.has(kind):
		events.append(e)
		if events.size() > ring_size:
			events.pop_front()
	count("ev_" + kind)
	if stream:
		stream.store_line(JSON.stringify(e))
	emitted.emit(e)
	return id


func snapshot(row: Dictionary) -> void:
	snapshots.append(row)
	if snapshots.size() > max_snapshots:
		snapshots.pop_front()
	if snap_stream:
		snap_stream.store_line(JSON.stringify(row))


func last_events(n: int) -> Array:
	return events.slice(maxi(0, events.size() - n))


func close() -> void:
	if stream:
		stream.close()
		stream = null
	if snap_stream:
		snap_stream.close()
		snap_stream = null
