extends Control

var scene_id := ""
var portrait := ""
var picture: Texture2D
var current := {}
var previous := {}
var blend := 1.0
var fade: Tween

func polygon(coords: Array, ink: Color):
	draw_colored_polygon(PackedVector2Array(coords), ink)

# 眼睛在原图中的归一化位置。小卡保留约七成画幅，眼线位于裁切后 36%。
const EYES = {"kid":Vector2(.395,.36),"monk":Vector2(.375,.285),
	"vani":Vector2(.39,.334),"you":Vector2(.38,.324)}

func change_face(next: Dictionary, motion: bool):
	if current==next and (motion or not previous):
		return
	if fade and fade.is_valid():
		fade.kill()
	previous = current if motion and current!=next and next else {}
	current = next
	picture = current.get("image")
	visible = picture!=null
	blend = 1.0
	if previous:
		blend = 0.0
		fade = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fade.tween_method(blend_face,0.0,1.0,.25)
	queue_redraw()

func blend_face(value: float):
	blend = value
	if value>=1:
		previous = {}
	queue_redraw()

func draw_face(data,alpha):
	var image = data.image
	var region = Rect2(Vector2.ZERO,image.get_size())
	if size.x<120:
		if data.crop.has_area():
			region = data.crop
		elif data.id in EYES:
			var crop = size * minf(image.get_width()/size.x,image.get_height()/size.y)
			crop *= .68 if size.x<=64 else .80
			var origin = (image.get_size()*EYES[data.id]-crop*Vector2(.46,.36)).clamp(Vector2.ZERO,image.get_size()-crop)
			region = Rect2(origin,crop)
	draw_texture_rect_region(image,Rect2(Vector2.ZERO,size),region,Color(1,1,1,alpha))

func _draw():
	if portrait!="":
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if previous:
			draw_face(previous,1)
		if current:
			draw_face(current,blend)
		return
	if picture:
		var ratio := maxf(size.x / picture.get_width(), size.y / picture.get_height())
		var crop := size / ratio
		draw_texture_rect_region(picture,Rect2(Vector2.ZERO,size),Rect2((picture.get_size()-crop)/2,crop))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = scene_id.hash()
	draw_set_transform(Vector2.ZERO,0,size / Vector2(800,720))
	var night := scene_id in ["title_bg","scene_campfire","scene_campfire_rock","scene_backroom"]
	var sky := Color("273744") if night else Color("b88566")
	var glow := Color("a66143") if night else Color("efd49c")
	for y in 360:
		draw_rect(Rect2(0,y,800,1), sky.lerp(glow,y/360.0))
	draw_circle(Vector2(506,235),63,Color("f8da99"))
	for i in 4:
		var pts := [Vector2(0,720)]
		for x in range(0,841,20):
			pts.append(Vector2(x,254+i*52+sin(x*.012+i)*46+rng.randf_range(-12,12)))
		pts.append(Vector2(840,720))
		polygon(pts,glow.lerp(Color("19232a"),.38+i*.19))
	var water := scene_id in ["scene_ferry","scene_soup","scene_end_shore"]
	if water:
		draw_rect(Rect2(0,433,800,287),Color("465657"))
		for i in 450:
			draw_rect(Rect2(rng.randf_range(0,800),rng.randf_range(435,720),rng.randf_range(2,65),2),Color("ebbf7033"))
	else:
		polygon([Vector2(412,445),Vector2(460,445),Vector2(650,720),Vector2(117,720)],Color("664d40"))
	if scene_id in ["scene_inn","scene_backroom"]:
		draw_rect(Rect2(56,304,300,193),Color("352928"))
		polygon([Vector2(0,320),Vector2(185,180),Vector2(413,320)],Color("211f24"))
		for x in [89,157,280]:
			draw_rect(Rect2(x,350,42,65),glow)
	for i in 4:
		var x := 224+i*96
		var y := [356,391,368,428][i] as int
		var coat := Color(["432c26","1c1d20","483e34","27212a"][i])
		draw_circle(Vector2(x,y),20,coat)
		polygon([Vector2(x-24,y+17),Vector2(x+19,y+11),Vector2(x+48,558),Vector2(x-42,550)],coat)
		draw_line(Vector2(x-18,y+94),Vector2(x-21,593),coat,14)
		draw_line(Vector2(x+14,y+94),Vector2(x+27,596),coat,14)
	if night:
		for i in 40:
			draw_circle(Vector2(374,562),170-i*4,Color("ff832007"))
		for i in 12:
			var x := rng.randf_range(337,404)
			polygon([Vector2(x-21,575),Vector2(x+16,rng.randf_range(470,551)),Vector2(x+19,575)],glow.lerp(Color("ffdc76"),i/12.0))
		for i in 48:
			draw_circle(Vector2(rng.randf_range(310,440),rng.randf_range(285,553)),rng.randf_range(.5,2),Color("f6ba66"))
	for i in 15000:
		draw_rect(Rect2(rng.randf_range(0,800),rng.randf_range(0,720),2,1),Color("ffedbf0b"))


static var tone_shader: Shader

func set_condition(gray: float, brightness: float, wound := false):
	if not tone_shader:
		tone_shader = Shader.new()
		tone_shader.code = """
shader_type canvas_item;
uniform float gray;
uniform float light;
uniform bool wound;
uniform float impact;
void fragment(){
	float value = dot(COLOR.rgb,vec3(.299,.587,.114));
	COLOR.rgb=mix(COLOR.rgb,vec3(value),gray)*light;
	COLOR.rgb=mix(COLOR.rgb,vec3(.784,.271,.176),impact);
	if(wound){
		float corner=1.-smoothstep(0.,.35,length(UV-vec2(0.,1.)));
		COLOR.rgb=mix(COLOR.rgb,vec3(.784,.271,.176),corner*.35);
	}
}"""
	if not material:
		material = ShaderMaterial.new()
		material.shader = tone_shader
	material.set_shader_parameter("gray",gray)
	material.set_shader_parameter("light",brightness)
	material.set_shader_parameter("wound",wound and picture!=null)

static var paint: Shader
static var fields := {}

static func warm_field(key: String):
	if fields.has(key):
		return
	var path := "res://visual/flow/"+key+".png"
	if FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image:
			fields[key] = ImageTexture.create_from_image(image)

const FLOW = [0.0,.53,1.0,1.37]

func atmosphere(key: String, enabled: bool, level := 2):
	warm_field(key)
	if not fields.has(key):
		return
	if not paint:
		paint = Shader.new()
		paint.code = FileAccess.get_file_as_string("res://visual/paint.gdshader")
	material = ShaderMaterial.new()
	material.shader = paint
	material.set_shader_parameter("field",fields[key])
	set_flow(enabled,level)

func set_flow(enabled: bool,level: int):
	material.set_shader_parameter("moving",enabled and level>0)
	material.set_shader_parameter("strength",FLOW[level])
