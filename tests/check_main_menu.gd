extends SceneTree
func _init():
    var path = "res://scenes/main_menu.tscn"
    print("exists:", ResourceLoader.exists(path))
    print("file access:", FileAccess.file_exists(path))
    var res = load(path)
    print("load result:", res)
    if res:
        var inst = res.instantiate()
        print("instantiate ok:", inst)
    else:
        print("load failed")
    # also try game
    var g = load("res://scenes/game.tscn")
    print("game load:", g)
    quit(0)
