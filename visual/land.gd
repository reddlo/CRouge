extends Control

var scene_id := ""
var portrait := ""
var picture: Texture2D
var accent := Color("de9654")

func polygon(coords: Array, ink: Color):
	draw_colored_polygon(PackedVector2Array(coords), ink)

# 眼睛在原图中的归一化位置。小卡保留约七成画幅，眼线位于裁切后 36%。
const EYES = {"kid":Vector2(.395,.36),"monk":Vector2(.375,.285),
	"vani":Vector2(.39,.334),"you":Vector2(.38,.324)}

func _draw():
	if picture:
		var ratio := maxf(size.x / picture.get_width(), size.y / picture.get_height())
		var crop := size / ratio
		var origin := (picture.get_size()-crop)/2
		if portrait!="":
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if portrait in EYES:
				crop *= .68 if size.x<=64 else .80
				origin = (picture.get_size()*EYES[portrait]-crop*Vector2(.46,.36)).clamp(Vector2.ZERO,picture.get_size()-crop)
		draw_texture_rect_region(picture,Rect2(Vector2.ZERO,size),Rect2(origin,crop))
		return
	if portrait != "":
		draw_set_transform(Vector2.ZERO, 0, size / 64)
		var hair := Color("2a201c")
		draw_circle(Vector2(32,32),31,accent.darkened(.58))
		var young := portrait == "kid"
		draw_circle(Vector2(32,32), 16 if young else 19, hair)
		draw_circle(Vector2(34,33), 13 if young else 15, Color("cd9569"))
		if portrait == "monk":
			draw_arc(Vector2(32,31),16,PI,TAU,18,Color("bfb09d"),5)
			polygon([Vector2(20,37),Vector2(46,40),Vector2(33,54)],Color("dccfb8"))
		else:
			polygon([Vector2(14,34),Vector2(19,15),Vector2(38,11),Vector2(51,24),Vector2(36,21)],hair)
		if portrait == "vani":
			draw_circle(Vector2(19,14),9,hair)
		draw_line(Vector2(35,31),Vector2(42,30),hair,2)
		polygon([Vector2(8,53),Vector2(25,43),Vector2(55,52),Vector2(43,60),Vector2(22,60)],accent)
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

static var air_shader: Shader

func atmosphere(key: String, enabled: bool):
	var modes = {"scene_campfire":1,"scene_inn":2,"scene_ferry":3,"scene_end_shore":4,"scene_road":5,"scene_slope":5,"title_bg":5}
	if not modes.has(key):
		return
	if not air_shader:
		air_shader = Shader.new()
		air_shader.code = """
shader_type canvas_item;
uniform bool moving;
uniform int mode;
void fragment(){
	if(moving){
		vec2 p=UV;
		float t=TIME;
		vec3 c=COLOR.rgb;
		if(mode<=2){
			vec2 light=mode==1?vec2(.303,.70):vec2(.26,.625);
			vec2 q=(p-light)*vec2(1.78,1.);
			float pulse=.054*sin(4.5*t)+.036*sin(7.7*t)+.018*sin(12.3*t);
			c*=1.+pulse*exp(-22.*dot(q,q))*vec3(1.,.83,.56);
		}else if(mode<=4){
			float glint=sin(p.y*440.+sin(44.*p.x+t)+1.8*t)*sin(p.x*89.-t);
			float mask=smoothstep(.55,.85,p.y)*smoothstep(.20,.52,c.g);
			if(mode==3){mask*=1.-smoothstep(.18,.245,p.x);}
			else{mask*=smoothstep(.26,.4,p.x);}
			c+=vec3(.045,.037,.023)*mask*glint;
		}else{
			float haze=sin(p.x*10.+p.y*8.-.16*t)*sin(p.y*27.+.22*t);
			c+=vec3(.009,.009,.008)*haze*(1.-smoothstep(.0,.27,abs(p.y-.43)));
		}
		COLOR.rgb=c;
	}
}"""
	material = ShaderMaterial.new()
	material.shader = air_shader
	material.set_shader_parameter("mode",modes[key])
	material.set_shader_parameter("moving",enabled)
