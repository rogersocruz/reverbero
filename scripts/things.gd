class_name Things
## Catalogo do que se carrega: modelo, nome, etiquetas e valores de cada objeto novo. Quem decide o que ele FAZ sao as etiquetas (uses.gd).
## tools/build_things.gd espalha pela cidade; `make()` tambem serve para criar um durante o jogo.

const LIST := {
	# de comer: `bites` mordidas, `nourish` por mordida
	"pear": ["pera", ["edible"], {"bites": 4, "nourish": 0.1}],
	"orange": ["laranja", ["edible"], {"bites": 4, "nourish": 0.1}],
	"banana": ["banana", ["edible"], {"bites": 4, "nourish": 0.12}],
	"carrot": ["cenoura", ["edible"], {"bites": 4, "nourish": 0.08}],
	"grapes": ["cacho de uvas", ["edible"], {"bites": 6, "nourish": 0.05}],
	"cheese": ["queijo", ["edible"], {"bites": 4, "nourish": 0.15}],
	"cake_slice": ["fatia de bolo", ["edible"], {"bites": 4, "nourish": 0.16}],
	"biscuit": ["biscoito", ["edible"], {"bites": 2, "nourish": 0.08}],
	"egg": ["ovo cozido", ["edible"], {"bites": 2, "nourish": 0.18}],
	"sandwich": ["sanduíche", ["edible"], {"bites": 5, "nourish": 0.18}],
	"bun": ["pãozinho", ["edible"], {"bites": 3, "nourish": 0.12}],
	# de beber: ja vem cheio; `sips` goles
	"milk_bottle": ["garrafa de leite", ["holds_liquid"], {"full": true, "sips": 4, "nourish": 0.1}],
	"juice_box": ["caixinha de suco", ["holds_liquid"], {"full": true, "sips": 3, "nourish": 0.08}],
	"thermos": ["garrafa térmica", ["holds_liquid"], {"full": true, "sips": 5, "nourish": 0.04}],
	# de usar
	"binoculars": ["binóculo", ["zooms"], {}],
	"hand_bell": ["sino", ["rings", "metal"], {}],
	"whistle": ["apito", ["blows", "metal"], {}],
	"music_box": ["caixa de música", ["plays_music"], {}],
	"bandage": ["atadura", ["heals"], {"sips": 3}],
	"chalk": ["giz", ["marks"], {}],
	"soap": ["sabonete", ["cleans"], {}],
	"sponge": ["esponja", ["cleans"], {}],
	"candle": ["vela", ["emits_light"], {}],
	"newspaper": ["jornal", ["news"], {}],
	# arma de fogo: `sips` balas no tambor; a caixa, no bolso ou na mochila, recarrega
	"revolver": ["revólver", ["shoots", "metal"], {"sips": 6, "mass": 0.9}],
	# do que se depende (habit.gd): `sips` doses
	"cigarettes": ["maço de cigarros", ["smokes"], {"sips": 8, "mass": 0.03}],
	"lighter": ["isqueiro", ["lights", "metal"], {"mass": 0.05}],
	# liquidos que pegam fogo (fire.gd): `sips` = quantas vezes se derrama
	"gas_can": ["galão de gasolina", ["fuel", "handle", "metal"], {"full": true, "sips": 9, "mass": 3.2}],
	"alcohol": ["garrafa de álcool", ["fuel"], {"full": true, "sips": 5}],
	# corta mais fundo que a faca, e racha o que e de madeira
	"axe": ["machado", ["cuts", "chops", "metal"], {"mass": 1.9}],
	"powder": ["frasco de cocaína", ["snorts"], {"sips": 4, "mass": 0.03}],
	"liquor": ["garrafa de cachaça", ["holds_liquid", "alcohol"], {"full": true, "sips": 7, "nourish": 0.0}],
	"beer": ["garrafa de cerveja", ["holds_liquid", "alcohol"], {"full": true, "sips": 4, "nourish": 0.03}],
	"cartridges": ["caixa de cartuchos", ["ammo"], {"sips": 24, "mass": 0.4}],
}


static func make(id: String) -> Usable:
	return build(id, LIST[id])


## `e`: [nome, etiquetas, valores], para um modelo de assets/models.
static func build(id: String, e: Array) -> Usable:
	var u := Usable.new()
	u.name = id.to_pascal_case()
	u.item_name = e[0]
	u.tags = PackedStringArray(["portable"] + (e[1] as Array))
	for k: String in e[2]:
		u.set(k, e[2][k])
	u.add_child((load("res://assets/models/%s.glb" % id) as PackedScene).instantiate())
	var box := u.extent()
	u.reach_at = box.get_center()
	var c := CollisionShape3D.new()
	c.name = "Shape"
	var s := BoxShape3D.new()
	s.size = box.size.max(Vector3.ONE * 0.05)
	c.shape = s
	# o que e menor que a colisao fica apoiado na base dela
	c.position = Vector3(box.get_center().x, box.position.y + s.size.y / 2.0, box.get_center().z)
	u.add_child(c)
	if u.has_tag("emits_light") or u.has_tag("lights"):
		_flame(u, Vector3(0, box.end.y, 0))
	return u


## Luz ambar com a chama dentro: apagada, some tudo.
static func _flame(u: Usable, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = at + Vector3.UP * 0.02
	l.light_color = Color("e09a50")
	l.light_energy = 0.9
	l.omni_range = 4.0
	l.visible = false
	u.add_child(l)
	var m := MeshInstance3D.new()
	m.name = "Flame"
	var s := SphereMesh.new()
	s.radius = 0.007
	s.height = 0.034
	s.radial_segments = 8
	s.rings = 4
	var mat := StandardMaterial3D.new()
	mat.resource_name = "ambar"
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("d18f4a")
	s.material = mat
	m.mesh = s
	m.position.y = -0.006
	l.add_child(m)
