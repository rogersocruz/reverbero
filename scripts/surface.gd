class_name Surface
## Detalhe de superficie nos moveis: trama e veio, sempre limpos. Os modelos nao tem UV, entao e triplanar.
## A escolha e pelo nome do material no .glb, nunca pelo modelo.

const DETAILS := {
	"tecido": ["detail_cloth", 1.6],
	"lencol": ["detail_sheet", 1.6],
	"madeira": ["detail_wood", 2.2],
}
## Media das texturas de detalhe (205/255 em sRGB) em luz linear: divide a cor para ela nao escurecer.
const MEAN := 0.61


static func apply(world: Node) -> void:
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null or not DETAILS.has(mat.resource_name) or mat.albedo_texture:
				continue
			var d: Array = DETAILS[mat.resource_name]
			var c := mat.albedo_color.srgb_to_linear()
			mat.albedo_color = Color(c.r / MEAN, c.g / MEAN, c.b / MEAN).linear_to_srgb()
			mat.albedo_texture = load("res://assets/textures/%s.png" % d[0])
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE * (d[1] as float)
			mat.uv1_triplanar_sharpness = 8.0
