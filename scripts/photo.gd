class_name Photo
extends Usable
## Foto instantanea: um papel com o que a camera viu. Nasce de Photo.shoot(), chamado por quem tem a etiqueta "takes_photos".

const PIXELS := 240
const SHEET := Vector3(0.088, 0.0014, 0.107)
const PICTURE := 0.078
const DEVELOP_SECONDS := 9.0
const FOV := 46.0
var picture: Texture2D
var develop := 0.0
var _mat := ShaderMaterial.new()


## Fotografa o que os olhos do jogador veem. O corpo dele so aparece em espelhos; e la o rosto sai riscado, como sempre.
static func shoot(player: Player) -> Photo:
	var world := Events.world as City
	var vp := SubViewport.new()
	vp.size = Vector2i(PIXELS, PIXELS)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.add_child(vp)
	var eye := Camera3D.new()
	eye.fov = FOV
	eye.near = 0.05
	eye.far = player.cam.far
	eye.cull_mask = 1
	vp.add_child(eye)
	eye.global_transform = player.cam.global_transform
	eye.current = true
	var marks := Scribble.new()
	marks.player = player
	marks.eye = eye
	marks.mirror = world.find_child("Mirror")
	marks.view_rect = Rect2(0, 0, PIXELS, PIXELS)
	marks.game_size = Vector2(PIXELS, PIXELS)
	marks.clip_contents = true
	vp.add_child(marks)
	# por um instante o proprio corpo so existe para os espelhos; o clarao cobre isso
	var mine: Array[VisualInstance3D] = []
	for m: VisualInstance3D in player.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D and m.layers & 1:
			mine.append(m)
			m.layers = 2
	for i in 3: # o espelho e o rabisco precisam de um quadro para se ajeitar
		await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	for m in mine:
		if is_instance_valid(m):
			m.layers = 1
	vp.queue_free()
	var p := Photo.new()
	p.picture = ImageTexture.create_from_image(image)
	return p


func _init() -> void:
	item_name = "foto"
	tags = PackedStringArray(["portable", "paper"])
	reach_at = Vector3.ZERO
	rootless = true


func _ready() -> void:
	super()
	var sheet := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = SHEET
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("b9beb8")
	white.roughness = 0.6
	box.material = white
	sheet.mesh = box
	sheet.position.y = SHEET.y / 2.0
	add_child(sheet)
	var shown := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(PICTURE, PICTURE)
	quad.orientation = PlaneMesh.FACE_Y
	_mat.shader = load("res://shaders/photo.gdshader")
	_mat.set_shader_parameter("picture", picture)
	quad.material = _mat
	shown.mesh = quad
	# a borda de baixo e a mais larga
	shown.position = Vector3(0, SHEET.y + 0.0008, -(SHEET.z - PICTURE) / 2.0 + 0.005)
	add_child(shown)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.12, 0.03, 0.14)
	shape.shape = b
	shape.position.y = 0.015
	add_child(shape)


func _process(delta: float) -> void:
	develop = minf(1.0, develop + delta / DEVELOP_SECONDS)
	_mat.set_shader_parameter("develop", develop)
	if develop >= 1.0:
		set_process(false)
