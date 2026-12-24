extends SceneTree
## Print every state using the actual four runtime layouts, without opening a save.
const Land = preload("res://visual/land.gd")
const Media = preload("res://visual/media.gd")
const Portraits = preload("res://visual/portraits.gd")
const SIZES = [Vector2(120,150),Vector2(72,90),Vector2(44,54),Vector2(64,80)]

func _initialize():
	run.call_deferred()

func run():
	var args = OS.get_cmdline_user_args()
	var width = int(args[1])
	root.size = Vector2i(width,width*9/16)
	root.content_scale_size = Vector2i(1280,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var media = Media.new()
	root.add_child(media)
	var portraits = Portraits.new(media)
	var view = {"gone":[],"wound":{}}
	var count := 0
	var board
	for who in portraits.table.people:
		var person = portraits.table.people[who]
		for state in person.states:
			if count%12==0:
				board = ColorRect.new()
				board.size = Vector2(1280,720)
				board.color = Color("181715")
				root.add_child(board)
			var data = portraits.resolve(who,view,state)
			assert(data.key=="portrait_"+person.id+"_"+state)
			assert(data.image.get_size()==Vector2(768,960))
			assert(Rect2(0,0,768,960).encloses(data.crop) and data.crop.size.x*5==data.crop.size.y*4)
			var x = 14+(count%3)*422
			var y = 8+(count%12/3)*178
			var tag = Label.new()
			board.add_child(tag)
			tag.text = person.id+" / "+state
			tag.position = Vector2(x+131,y+107)
			for dims in SIZES:
				var face = Land.new()
				board.add_child(face)
				face.size = dims
				face.portrait = person.id
				face.position = Vector2(x,y)
				face.change_face(data,false)
				x += dims.x+12
			count += 1
			if count%12==0:
				await RenderingServer.frame_post_draw
				var image = root.get_texture().get_image()
				assert(image.get_width()==width)
				assert(image.save_png(args[0].path_join("faces_%d_%d.png" % [width,count/12]))==OK)
				board.queue_free()
	assert(count==36)
	# Cache misses simulate a partial delivery and an absent default.
	var prefix = media.BASE+"art/portraits/portrait_vani_"
	media.images[prefix+"hurt"] = null
	assert(portraits.resolve("瓦妮",view,"hurt").key=="portrait_vani_normal")
	media.images[prefix+"normal"] = null
	assert(portraits.resolve("瓦妮",view,"hurt").is_empty())
	print("FACES_PASS ",width," states=",count," sizes=",SIZES.size())
	quit()
