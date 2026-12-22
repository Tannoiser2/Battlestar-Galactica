extends Node
## Fotografa dall'alto i modelli e crea assets/img/*.png (pedine e navi madri della vista 2D).
func _ready() -> void:
	for x in [["cesello","L",1.9],["maglio","L",1.9],["trivella","L",1.9],["eco","C",1.6],["canone","C",1.75],["requiem","C",1.75],["cantiere","L",16.0],["guglia","C",16.0],["roccia0","L",1.4],["roccia1","L",1.4],["roccia2","L",1.4]]:
		var v := SubViewport.new()
		var px := 1024 if x[2] > 10 else 192
		v.size = Vector2i(px, px)
		v.transparent_bg = true
		v.own_world_3d = true
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(v)
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		e.environment.background_mode = Environment.BG_COLOR
		e.environment.background_color = Color(0, 0, 0, 0)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.environment.ambient_light_color = Color("b0c4cc")
		e.environment.ambient_light_energy = 0.7
		v.add_child(e)
		var l := DirectionalLight3D.new()
		l.rotation_degrees = Vector3(-50, -40, 0)
		l.light_energy = 1.1
		v.add_child(l)
		v.add_child(Materiali.modello(x[0], x[1], x[0].begins_with("roccia")))
		var c := Camera3D.new()
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.size = x[2]
		c.position.y = 20
		c.rotation_degrees.x = -90
		v.add_child(c)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		v.get_texture().get_image().save_png("res://assets/img/%s.png" % x[0])
		v.queue_free()
	print("pedine fatte")
	get_tree().quit()
