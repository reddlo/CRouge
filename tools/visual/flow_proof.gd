extends SceneTree

const Land = preload("res://visual/land.gd")

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	var dims := args[3].split("x")
	var expected := Vector2i(int(dims[0]),int(dims[1]))
	root.size = expected
	var picture := Land.new()
	root.add_child(picture)
	picture.size = Vector2(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for key in args.slice(4):
		picture.picture = ImageTexture.create_from_image(Image.load_from_file("res://visual/assets/art/scenes/"+key+".png"))
		picture.material = null
		picture.queue_redraw()
		await RenderingServer.frame_post_draw
		var still = root.get_texture().get_image().get_data()
		picture.atmosphere(key,false)
		await RenderingServer.frame_post_draw
		assert(still==root.get_texture().get_image().get_data(),"motion off changed original")
		picture.set_flow(true,0)
		await RenderingServer.frame_post_draw
		assert(still==root.get_texture().get_image().get_data(),"flow off changed original")
		picture.set_flow(true,int(args[2]))
		var file := FileAccess.open(args[0].path_join(key+".raw"),FileAccess.WRITE)
		var rate = int(args[1])
		for i in 8*rate+1:
			picture.material.set_shader_parameter("proof_time",float(i)/rate)
			await RenderingServer.frame_post_draw
			var image = root.get_texture().get_image()
			assert(image.get_size()==expected,str(image.get_size()))
			image.convert(Image.FORMAT_RGB8)
			file.store_buffer(image.get_data())
		file.close()
		print("LOOP_PASS ",key)
	quit()
