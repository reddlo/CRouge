extends SceneTree


func _initialize() -> void:
    var count: int = 0
    var paths: PackedStringArray = FileAccess.get_file_as_string("res://paths.txt").split("\n", false)
    for path: String in paths:
        var texture: Texture2D = load(path) as Texture2D
        var image: Image = texture.get_image() if texture else null
        if image == null or not image.has_mipmaps() or image.get_mipmap_count() < 1:
            push_error("没有多级贴图 " + path)
            quit(1)
            return
        count += 1
    print("MIP_OK=", count)
    quit(0)
