class_name PresentationSettings
extends RefCounted
## Player-facing presentation settings (Addendum sec 11). Persist across runs in
## user://settings.cfg; observations never persist.

const PATH := "user://settings.cfg"
enum Cues { IMPORTANT, ALL, OFF }
enum Feed { BRIEF, EXPANDED, OFF }

static var cues: int = Cues.IMPORTANT
static var feed: int = Feed.BRIEF
static var hover_tips: bool = false
static var vol_wildlife: float = -1.0     # -1 = use PresentationConfig default
static var vol_ambience: float = -1.0
static var muted: bool = false
static var _loaded: bool = false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var c = ConfigFile.new()
	if c.load(PATH) != OK:
		return
	cues = int(c.get_value("presentation", "cues", cues))
	feed = int(c.get_value("presentation", "feed", feed))
	hover_tips = bool(c.get_value("presentation", "hover_tips", hover_tips))
	vol_wildlife = float(c.get_value("audio", "wildlife", vol_wildlife))
	vol_ambience = float(c.get_value("audio", "ambience", vol_ambience))
	muted = bool(c.get_value("audio", "muted", muted))


static func save() -> void:
	var c = ConfigFile.new()
	c.set_value("presentation", "cues", cues)
	c.set_value("presentation", "feed", feed)
	c.set_value("presentation", "hover_tips", hover_tips)
	c.set_value("audio", "wildlife", vol_wildlife)
	c.set_value("audio", "ambience", vol_ambience)
	c.set_value("audio", "muted", muted)
	c.save(PATH)


static func cue_name() -> String:
	return ["Important", "All", "Off"][cues]


static func feed_name() -> String:
	return ["Brief", "Expanded", "Off"][feed]
