extends Node2D
## Interactive 2D Pixel Parallax Lab (6 Layers + 3 Production Fixes)
## Controls:
##   1 = Toggle Scroll Factors        2 = Toggle Foreground Frame
##   3 = Cycle Haze (Off/Gray/UV.y/Fixed Screen-UV)
##   4 = Toggle Texel-Snap Scroll     5 = Toggle Zoom Parallax
##   Space = Jump (watch Haze UV.y bug vs Screen-UV fix!)
##   Left/Right = Manual pan          Z/X = Zoom in/out

const NATIVE_W := 480
const NATIVE_H := 270
const SCALE_X := 4.0

var layer_sky: ColorRect
var layer_far: ColorRect
var layer_mid: ColorRect
var layer_ground: ColorRect
var layer_fg: ColorRect
var hero_sprite: Sprite2D
var hero_shadow: Polygon2D
var hud_label: Label

var mat_sky: ShaderMaterial
var mat_far: ShaderMaterial
var mat_mid: ShaderMaterial
var mat_ground: ShaderMaterial
var mat_fg: ShaderMaterial

var use_scroll_factors := true
var show_fg := true
var haze_mode := 3  # 0=Off, 1=Gray, 2=Bug UV.y, 3=Fixed Screen-UV Palette
var snap_scroll := true
var zoom_parallax := true

var cam_x := 0.0
var cam_y := 0.0
var cam_zoom := 1.0
var jump_y := 0.0
var jump_vy := 0.0
var elapsed := 0.0


func _load_tex(path: String) -> ImageTexture:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img)


func _make_layer(sh: Shader, tex: Texture2D, lut: Texture2D, scroll_f: float, vert_f: float, haze_amt: float, mist_amt: float, top_y: float) -> Array:
	var rect := ColorRect.new()
	rect.position = Vector2.ZERO
	rect.size = Vector2(1920, 1080)
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("layer_tex", tex)
	m.set_shader_parameter("sky_row_lut", lut)
	m.set_shader_parameter("native_res", Vector2(NATIVE_W, NATIVE_H))
	m.set_shader_parameter("tex_size", Vector2(tex.get_width(), tex.get_height()))
	m.set_shader_parameter("scroll_factor", scroll_f)
	m.set_shader_parameter("vertical_factor", vert_f)
	m.set_shader_parameter("haze_amount", haze_amt)
	m.set_shader_parameter("mist_amount", mist_amt)
	m.set_shader_parameter("art_top_y", top_y)
	m.set_shader_parameter("art_bot_y", 0.96)
	rect.material = m
	add_child(rect)
	return [rect, m]


func _ready() -> void:
	var sh := load("res://shaders/pixel_parallax_layer.gdshader") as Shader
	var lut := _load_tex("res://assets/sky_row_lut.png")
	var t_sky := _load_tex("res://assets/sky_960x270.png")
	var t_far := _load_tex("res://assets/far_peaks_960x270.png")
	var t_mid := _load_tex("res://assets/mid_aqueduct_960x270.png")
	var t_gnd := _load_tex("res://assets/ground_960x270.png")
	var t_fg := _load_tex("res://assets/foreground_960x270.png")
	var t_hero := _load_tex("res://assets/hero_4frames.png")

	var r0 := _make_layer(sh, t_sky, lut, 0.03, 0.02, 0.0, 0.0, 0.0)
	layer_sky = r0[0]; mat_sky = r0[1]
	var r1 := _make_layer(sh, t_far, lut, 0.14, 0.12, 0.62, 0.22, 0.39)
	layer_far = r1[0]; mat_far = r1[1]
	var r2 := _make_layer(sh, t_mid, lut, 0.38, 0.26, 0.32, 0.16, 0.43)
	layer_mid = r2[0]; mat_mid = r2[1]
	var r3 := _make_layer(sh, t_gnd, lut, 1.00, 1.00, 0.0, 0.0, 0.58)
	layer_ground = r3[0]; mat_ground = r3[1]

	hero_shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a: float = float(i) / 16.0 * TAU
		pts.append(Vector2(cos(a) * 44.0, sin(a) * 10.0))
	hero_shadow.polygon = pts
	hero_shadow.color = Color(0.08, 0.05, 0.14, 0.45)
	add_child(hero_shadow)

	hero_sprite = Sprite2D.new()
	hero_sprite.texture = t_hero
	hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero_sprite.hframes = 4
	hero_sprite.scale = Vector2(SCALE_X, SCALE_X)
	add_child(hero_sprite)

	var r4 := _make_layer(sh, t_fg, lut, 1.38, 1.25, 0.0, 0.0, 0.0)
	layer_fg = r4[0]; mat_fg = r4[1]

	var cl := CanvasLayer.new()
	add_child(cl)
	hud_label = Label.new()
	hud_label.position = Vector2(24, 20)
	hud_label.add_theme_font_size_override("font_size", 22)
	cl.add_child(hud_label)
	_refresh_hud()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: use_scroll_factors = not use_scroll_factors
		KEY_2: show_fg = not show_fg
		KEY_3: haze_mode = (haze_mode + 1) % 4
		KEY_4: snap_scroll = not snap_scroll
		KEY_5: zoom_parallax = not zoom_parallax
		KEY_SPACE:
			if jump_y <= 0.01:
				jump_vy = 230.0
	_refresh_hud()


func _refresh_hud() -> void:
	var hnames := ["OFF", "GRAY FOG", "BUG UV.y", "FIXED SCREEN_UV PALETTE"]
	hud_label.text = "[1] Scroll:%s  [2] FG:%s  [3] Haze:%s  [4] Snap:%s  [5] ZoomParallax:%s  [Space] Jump  [Z/X] Zoom" % [
		"ON" if use_scroll_factors else "FLAT",
		"ON" if show_fg else "OFF",
		hnames[haze_mode],
		"ON" if snap_scroll else "FLOAT",
		"ON" if zoom_parallax else "OFF",
	]


func _process(delta: float) -> void:
	elapsed += delta
	var speed := 68.0
	if Input.is_key_pressed(KEY_LEFT):
		speed = -72.0
	elif Input.is_key_pressed(KEY_RIGHT):
		speed = 110.0
	cam_x += speed * delta

	if Input.is_key_pressed(KEY_Z):
		cam_zoom = clampf(cam_zoom + 0.55 * delta, 0.85, 1.55)
	elif Input.is_key_pressed(KEY_X):
		cam_zoom = clampf(cam_zoom - 0.55 * delta, 0.85, 1.55)

	if jump_y > 0.0 or jump_vy > 0.0:
		jump_y += jump_vy * delta
		jump_vy -= 560.0 * delta
		if jump_y < 0.0:
			jump_y = 0.0
			jump_vy = 0.0
	cam_y = -jump_y * 0.72

	var f_sky: float = 0.03 if use_scroll_factors else 1.0
	var f_far: float = 0.14 if use_scroll_factors else 1.0
	var f_mid: float = 0.38 if use_scroll_factors else 1.0
	var f_fg: float = 1.38 if use_scroll_factors else 1.0

	for pair in [
		[mat_sky, f_sky, 0.02, 0, 0.0, 0.0],
		[mat_far, f_far, 0.14, haze_mode, 0.62, 0.22],
		[mat_mid, f_mid, 0.30, haze_mode, 0.32, 0.16],
		[mat_ground, 1.00, 1.00, 0, 0.0, 0.0],
		[mat_fg, f_fg, 1.22, 0, 0.0, 0.0],
	]:
		var m: ShaderMaterial = pair[0]
		m.set_shader_parameter("cam_pos_px", Vector2(cam_x, cam_y))
		m.set_shader_parameter("scroll_factor", pair[1])
		m.set_shader_parameter("vertical_factor", pair[2])
		m.set_shader_parameter("cam_zoom", cam_zoom)
		m.set_shader_parameter("enable_zoom_parallax", zoom_parallax)
		m.set_shader_parameter("snap_texel_scroll", snap_scroll)
		m.set_shader_parameter("haze_mode", pair[3])
		m.set_shader_parameter("haze_amount", pair[4])
		m.set_shader_parameter("mist_amount", pair[5])

	layer_fg.visible = show_fg
	var base_gnd_y: float = 216.0 - cam_y
	var hero_vy: float = base_gnd_y - 24.0 - jump_y
	var z_scale: float = (1.0 + (cam_zoom - 1.0)) if zoom_parallax else 1.0
	hero_sprite.position = Vector2(roundf(((148.0 - 240.0) * z_scale + 240.0) * SCALE_X), roundf(((hero_vy - 135.0) * z_scale + 135.0) * SCALE_X))
	hero_sprite.scale = Vector2(SCALE_X * z_scale, SCALE_X * z_scale)
	hero_sprite.frame = 1 if jump_y > 4.0 else (int(elapsed * 10.0) % 4)
	hero_shadow.position = Vector2(hero_sprite.position.x, roundf(((base_gnd_y - 135.0) * z_scale + 135.0) * SCALE_X))
	var s_shr: float = clampf(1.0 - jump_y / 95.0, 0.35, 1.0) * z_scale
	hero_shadow.scale = Vector2(s_shr, s_shr)
