extends SceneTree

const Land = preload("res://visual/land.gd")

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	var picture := Land.new()
	root.add_child(picture)
	picture.size = Vector2(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for key in args.slice(2):
		picture.picture = ImageTexture.create_from_image(Image.load_from_file("res://visual/assets/art/scenes/"+key+".png"))
		picture.material = null
		picture.queue_redraw()
		await RenderingServer.frame_post_draw
		var still = root.get_texture().get_image().get_data()
		picture.atmosphere(key,false)
		await RenderingServer.frame_post_draw
		assert(still==root.get_texture().get_image().get_data(),"motion off changed original")
		picture.material.set_shader_parameter("moving",true)
		var file := FileAccess.open(args[0].path_join(key+".raw"),FileAccess.WRITE)
		var rate = int(args[1])
		for i in 8*rate+1:
			picture.material.set_shader_parameter("proof_time",float(i)/rate)
			await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			file.store_buffer(image.get_data())
		file.close()
		print("LOOP_PASS ",key)
	quit()
