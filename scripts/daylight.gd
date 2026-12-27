class_name Daylight
## Hora do dia. Cada hora e uma mudanca sobre a luz de base do lugar, entao vale para a cidade e para qualquer exterior.
## O sol tambem muda dentro dos predios que tem claraboia ou fresta.

const HOURS := {
	"dia": {"title": "Dia"},
	"tarde": {"title": "Tarde", "tint": Color("a8937a"), "ambient": 0.45, "energy": 0.8, "haze": Color("7d7466"), "air": 0.5,
		"sun": Color("dba05f"), "sun_energy": 1.5, "pitch": -15.0},
	"noite": {"title": "Noite", "tint": Color("3f585c"), "ambient": 0.75, "energy": 0.62, "haze": Color("16211f"), "air": 0.86,
		"sun": Color("8fa9b2"), "sun_energy": 0.2, "pitch": -48.0},
}


## Mistura a hora na luz do lugar. `base`: ambient, energy, air.
static func mix(hour: String, base: Dictionary) -> Dictionary:
	var h: Dictionary = HOURS[hour]
	if not h.has("tint"):
		return base
	var out := base.duplicate()
	out.ambient = (base.ambient as Color).lerp(h.tint, h.ambient)
	out.energy = base.energy * h.energy
	out.air = (base.air as Color).lerp(h.haze, h.air)
	return out


static func aim_sun(hour: String, sun: DirectionalLight3D) -> void:
	if not sun.has_meta("day"):
		sun.set_meta("day", [sun.light_color, sun.light_energy, sun.rotation_degrees.x])
	var day: Array = sun.get_meta("day")
	var h: Dictionary = HOURS[hour]
	sun.light_color = h.get("sun", day[0])
	sun.light_energy = day[1] * float(h.get("sun_energy", 1.0))
	sun.rotation_degrees.x = h.get("pitch", day[2])
