extends Node2D

const LEFT := 150.0
const RIGHT := 1130.0
const TOP := 140.0
const BOTTOM := 630.0
const R := 12.0
const POCKET_R := R * 1.7
const KINETIC_FRICTION := 360.0
const ROLLING_RESISTANCE := 34.0
const SIDE_SPIN_CURVE := 0.12
const RESTITUTION := 0.96
const RAIL_RESTITUTION := 0.82
const SUBSTEPS := 6
const MAX_SPEED := 1800.0
const STOP_SPEED := 5.0
const MAX_DRAG := 260.0

const COLORS := {
	1: Color("#ffd22b"), 2: Color("#1c6be8"), 3: Color("#eb2f2f"),
	4: Color("#7d38c4"), 5: Color("#ff7e1a"), 6: Color("#149e4b"),
	7: Color("#a81e32"), 8: Color("#14161b")
}

var balls: Array[Dictionary] = []
var pockets: Array[Vector2] = []
var cue_index := 0
var turn := 0
var groups: Array[int] = [-1, -1] # -1 abierta, 0 lisas, 1 rayadas
var moving := false
var charging := false
var charging_from_bar := false
var charge_start := Vector2.ZERO
var pointer := Vector2.ZERO
var power := 0.0
var first_hit := -1
var sunk: Array[int] = []
var cue_sunk := false
var rail_hit := false
var winner := -1
var message := ""
var status_label: Label
var restart_label: Label
var p1_name_label: Label
var p1_group_label: Label
var p2_name_label: Label
var p2_group_label: Label
var p1_panel: Panel
var p2_panel: Panel
var status_panel: Panel
var restart_panel: Panel
var aim_direction := Vector2.RIGHT
var fine_touch := false
var touch_count := 0
var primary_touch := -1
var ball_sprites: Array[Sprite2D] = []
var shadow_sprites: Array[Sprite2D] = []
var ball_textures: Array[Texture2D] = []
var sphere_rotations: Array[Basis] = []
var sphere_dirty: Array[bool] = []
var ball_materials: Array[ShaderMaterial] = []
var impact_pulse: Array[float] = []
var impact_flashes: Array[Dictionary] = []
var block_alerts: Array[Dictionary] = []
var sink_time: Array[float] = []
var sink_start: Array[Vector2] = []
var sink_target: Array[Vector2] = []
var sphere_shader: Shader
var table_shader: Shader
var table_sprite: Sprite2D
var pocket_sprites: Array[Sprite2D] = []
var cue_sprite: Sprite2D
var cue_shadow_sprite: Sprite2D
var shadow_texture: ImageTexture
var spark_texture: ImageTexture
var cue_texture: ImageTexture
var cue_shadow_texture: ImageTexture
var sink_particles: CPUParticles2D
var taco_anim := 0.0
var taco_anim_power := 0.0
var english := Vector2.ZERO
var _last_hud_power := -1


func _ready() -> void:
	z_index = 5
	set_process(false)
	_build_render_textures()
	pockets = [
		Vector2(LEFT, TOP), Vector2((LEFT + RIGHT) * 0.5, TOP), Vector2(RIGHT, TOP),
		Vector2(LEFT, BOTTOM), Vector2((LEFT + RIGHT) * 0.5, BOTTOM), Vector2(RIGHT, BOTTOM)
	]
	table_sprite = Sprite2D.new()
	table_sprite.texture = _make_table_texture()
	table_sprite.position = Vector2(640, 360)
	table_sprite.scale = Vector2(2.0, 2.0)
	table_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	table_sprite.z_index = -10
	table_sprite.z_as_relative = false
	var t_mat := ShaderMaterial.new()
	t_mat.shader = table_shader
	table_sprite.material = t_mat
	add_child(table_sprite)
	_create_pocket_sprites()
	_create_cue_sprites()
	_build_hud()
	new_game()
	_create_ball_sprites()
	_create_sink_particles()
	_update_hud()


func _build_hud() -> void:
	p1_panel = _make_panel(Rect2(24, 10, 320, 62), Color(0.055, 0.095, 0.125, 0.92), Color(0.32, 0.45, 0.52, 0.5), 14, 2)
	p2_panel = _make_panel(Rect2(936, 10, 320, 62), Color(0.055, 0.095, 0.125, 0.92), Color(0.32, 0.45, 0.52, 0.5), 14, 2)
	status_panel = _make_panel(Rect2(368, 16, 544, 50), Color(0.045, 0.078, 0.105, 0.88), Color(0.28, 0.40, 0.46, 0.45), 24, 1)
	restart_panel = _make_panel(Rect2(1036, 675, 220, 34), Color(0.075, 0.135, 0.175, 0.95), Color(0.36, 0.56, 0.62, 0.6), 12, 1)

	p1_name_label = _make_label(Rect2(88, 14, 240, 28), 18, HORIZONTAL_ALIGNMENT_LEFT, Color("#f7f8f5"))
	p1_name_label.text = "Jugador 1"
	p1_group_label = _make_label(Rect2(88, 40, 240, 24), 13, HORIZONTAL_ALIGNMENT_LEFT, Color("#9bd4e8"))
	p2_name_label = _make_label(Rect2(952, 14, 240, 28), 18, HORIZONTAL_ALIGNMENT_RIGHT, Color("#f7f8f5"))
	p2_name_label.text = "Jugador 2"
	p2_group_label = _make_label(Rect2(952, 40, 240, 24), 13, HORIZONTAL_ALIGNMENT_RIGHT, Color("#f4c08a"))

	status_label = _make_label(Rect2(382, 16, 516, 50), 15, HORIZONTAL_ALIGNMENT_CENTER, Color("#eef3ef"))
	restart_label = _make_label(Rect2(1036, 675, 220, 34), 14, HORIZONTAL_ALIGNMENT_CENTER, Color("#eaf5f2"))
	restart_label.text = "R · Reiniciar partida"


func _make_panel(rect: Rect2, bg: Color, border: Color, radius: int, border_w: int) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 2
	panel.z_as_relative = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.38)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	return panel


func _build_render_textures() -> void:
	ball_textures.resize(16)
	for number in range(16):
		ball_textures[number] = _make_ball_texture(number)

	var shadow := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	shadow.fill(Color.TRANSPARENT)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 32.0) / 25.0
			var dy := (float(y) - 34.0) / 14.0
			var d := dx * dx + dy * dy
			if d < 1.0:
				var soft := 0.24 * exp(-d * 2.6)
				var core := 0.22 * exp(-d * 7.5)
				shadow.set_pixel(x, y, Color(0.01, 0.018, 0.015, clampf(soft + core, 0.0, 0.45)))
	shadow.generate_mipmaps()
	shadow_texture = ImageTexture.create_from_image(shadow)

	var spark := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	spark.fill(Color.TRANSPARENT)
	for y in range(32):
		for x in range(32):
			var d := Vector2(float(x) - 15.5, float(y) - 15.5).length() / 15.0
			if d < 1.0:
				var a := pow(1.0 - d, 2.2)
				spark.set_pixel(x, y, Color(1.0, 0.98, 0.9, a))
	spark.generate_mipmaps()
	spark_texture = ImageTexture.create_from_image(spark)

	_make_cue_textures()

	sphere_shader = Shader.new()
	sphere_shader.code = """
shader_type canvas_item;
uniform mat3 sphere_rotation = mat3(1.0);
uniform float is_cue = 0.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r2 = dot(p, p);
	vec3 n = vec3(p.x, -p.y, sqrt(max(0.0, 1.0 - r2)));
	vec3 source_n = transpose(sphere_rotation) * n;
	vec2 source_uv = source_n.xy * 0.39 + vec2(0.5);
	vec4 base = texture(TEXTURE, source_uv);
	vec3 light_dir = normalize(vec3(-0.42, -0.48, 0.77));
	float diffuse = max(dot(n, light_dir), 0.0);
	float limb = mix(0.62, 1.0, pow(clamp(n.z, 0.0, 1.0), 0.42));
	float contact = 1.0 - smoothstep(0.35, 0.98, p.y) * 0.22;
	float spec_sharp = pow(max(dot(reflect(-light_dir, n), vec3(0.0, 0.0, 1.0)), 0.0), 54.0);
	float spec_soft = pow(max(dot(reflect(-light_dir, n), vec3(0.0, 0.0, 1.0)), 0.0), 12.0);
	float edge = 1.0 - smoothstep(0.93, 1.01, r2);
	vec3 lit = base.rgb * (0.44 + diffuse * 0.66) * limb * contact;
	lit += vec3(spec_sharp * 0.72 + spec_soft * (0.10 + is_cue * 0.08));
	lit += vec3(0.035, 0.028, 0.012) * is_cue * (0.6 + 0.4 * n.z);
	COLOR = vec4(lit, base.a * edge);
}
"""

	table_shader = Shader.new()
	table_shader.code = """
shader_type canvas_item;
void fragment() {
	vec4 col = texture(TEXTURE, UV);
	float in_felt = step(0.1171875, UV.x) * step(UV.x, 0.8828125) * step(0.1944444, UV.y) * step(UV.y, 0.875);
	vec2 px = UV * vec2(1280.0, 720.0);
	float n1 = fract(sin(dot(floor(px), vec2(12.9898, 78.233))) * 43758.5453);
	float weave = (sin(px.x * 1.57) * cos(px.y * 1.57)) * 0.008;
	col.rgb += ((n1 - 0.5) * 0.022 + weave) * in_felt;
	vec2 vig = (UV - vec2(0.5)) * vec2(1.45, 1.55);
	float v = clamp(dot(vig, vig) * 0.32, 0.0, 0.45);
	col.rgb *= (1.0 - v * (1.0 - in_felt * 0.72));
	COLOR = col;
}
"""


func _make_cue_textures() -> void:
	const CW := 512
	const CH := 24
	var img := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
	var shd := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	shd.fill(Color.TRANSPARENT)
	var cy := 11.5
	for x in range(CW):
		var u := float(x) / float(CW - 1) # 0 = butt (left), 1 = tip (right)
		var half_w := lerpf(9.2, 3.6, u)
		for y in range(CH):
			var dy := float(y) - cy
			var ady := absf(dy)
			var shd_a := clampf((half_w + 2.5 - ady) * 0.45, 0.0, 0.34)
			if shd_a > 0.01:
				shd.set_pixel(x, y, Color(0.0, 0.0, 0.0, shd_a))
			if ady > half_w + 0.8:
				continue
			var edge_a := clampf((half_w + 0.5 - ady) * 1.6, 0.0, 1.0)
			var norm_y := dy / maxf(half_w, 0.1)
			var shade := clampf(0.74 - norm_y * 0.28 + exp(-pow((norm_y + 0.38) * 3.0, 2.0)) * 0.28, 0.28, 1.18)
			var c: Color
			if u > 0.984:
				c = Color("#2886df")
				edge_a *= 0.84
			elif u > 0.964:
				c = Color("#f6f4ec")
			elif u > 0.34:
				var wt := (u - 0.34) / 0.624
				var grain := sin(float(x) * 0.09 + dy * 0.45) * 0.025
				c = Color("#9b6232").lerp(Color("#f4dfb8"), wt)
				c = Color(c.r + grain, c.g + grain * 0.8, c.b + grain * 0.5)
			elif u > 0.32:
				c = Color("#f4c868")
			elif u > 0.295:
				c = Color("#1fa88e")
			elif u > 0.275:
				c = Color("#f4c868")
			elif u > 0.06:
				var bt := (u - 0.06) / 0.215
				c = Color("#1a100c").lerp(Color("#4c2615"), bt)
			else:
				c = Color("#e7d3a3") if u > 0.02 else Color("#1b1412")
			c = Color(clampf(c.r * shade, 0.0, 1.0), clampf(c.g * shade, 0.0, 1.0), clampf(c.b * shade, 0.0, 1.0), edge_a)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	shd.generate_mipmaps()
	cue_texture = ImageTexture.create_from_image(img)
	cue_shadow_texture = ImageTexture.create_from_image(shd)


func _create_cue_sprites() -> void:
	cue_shadow_sprite = Sprite2D.new()
	cue_shadow_sprite.texture = cue_shadow_texture
	cue_shadow_sprite.offset = Vector2(-256.0, 0.0)
	cue_shadow_sprite.scale = Vector2(0.5, 0.5)
	cue_shadow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cue_shadow_sprite.z_index = 1
	cue_shadow_sprite.z_as_relative = false
	cue_shadow_sprite.visible = false
	add_child(cue_shadow_sprite)

	cue_sprite = Sprite2D.new()
	cue_sprite.texture = cue_texture
	cue_sprite.offset = Vector2(-256.0, 0.0)
	cue_sprite.scale = Vector2(0.5, 0.5)
	cue_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cue_sprite.z_index = 2
	cue_sprite.z_as_relative = false
	cue_sprite.visible = false
	add_child(cue_sprite)


func _make_ball_texture(number: int) -> ImageTexture:
	const DIGITS_4X7: Array[String] = [
		"0110100110011001100110010110", # 0
		"0010011000100010001000100111", # 1
		"0110100100010010010010001111", # 2
		"0110100100010110000110010110", # 3
		"0010011010101010111100100010", # 4
		"1111100011100001000110010110", # 5
		"0110100010001110100110010110", # 6
		"1111000100100010010001000100", # 7
		"0110100110010110100110010110", # 8
		"0110100110010111000100010110"  # 9
	]
	const SZ := 96
	const CENTER := 47.5
	const BALL_PX_R := 37.5
	var image := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var base: Color = Color("#f7f1de") if number == 0 else (COLORS[number] if COLORS.has(number) else COLORS[number - 8])
	var text := str(number)
	var digit_count := text.length()
	var total_w := digit_count * 8 + (digit_count - 1) * 2
	var start_x := int(roundf(CENTER - float(total_w) * 0.5))
	var start_y := int(roundf(CENTER - 7.0))
	for y in range(SZ):
		for x in range(SZ):
			var dx := float(x) - CENTER
			var dy := float(y) - CENTER
			var nx := dx / BALL_PX_R
			var ny := dy / BALL_PX_R
			var d2 := nx * nx + ny * ny
			if d2 > 1.04:
				continue
			var edge_alpha := clampf((1.02 - sqrt(d2)) * 22.0, 0.0, 1.0)
			var stripe_blend := clampf((absf(ny) - 0.50) * 18.0, 0.0, 1.0) if number > 8 else 1.0
			var color: Color = Color("#f7f3e4").lerp(base, stripe_blend)
			color.a = edge_alpha
			if number > 0:
				var badge_d := sqrt(dx * dx + dy * dy)
				if badge_d < 15.2:
					var badge_mix := clampf((15.2 - badge_d) * 1.4, 0.0, 1.0)
					var badge_col := Color("#fffef7")
					if badge_d > 13.8:
						badge_col = badge_col.lerp(Color("#1a1c20"), clampf((badge_d - 13.8) * 0.65, 0.0, 1.0))
					var lx := x - start_x
					var ly := y - start_y
					if lx >= 0 and lx < total_w and ly >= 0 and ly < 14:
						var cell_x := lx % 10
						if cell_x < 8:
							var digit_idx := int(lx / 10)
							var col := int(cell_x / 2)
							var row := int(ly / 2)
							var glyph := DIGITS_4X7[int(text.substr(digit_idx, 1))]
							if glyph.substr(row * 4 + col, 1) == "1":
								badge_col = Color("#13161b")
					color = color.lerp(badge_col, badge_mix)
					color.a = edge_alpha
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _make_table_texture() -> ImageTexture:
	const W := 640
	const H := 360
	var image := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var mid_x := (LEFT + RIGHT) * 0.5
	var mid_y := (TOP + BOTTOM) * 0.5
	var outer_half := Vector2((RIGHT - LEFT) * 0.5 + 46.0, (BOTTOM - TOP) * 0.5 + 44.0)
	var outer_rad := 24.0
	var foot_spot := Vector2(LEFT + (RIGHT - LEFT) * 0.75, mid_y)
	var head_x := LEFT + (RIGHT - LEFT) * 0.25
	for py in range(H):
		var y := float(py * 2 + 1)
		for px in range(W):
			var x := float(px * 2 + 1)
			var p := Vector2(x, y)
			var room_d := Vector2((x - 640.0) / 760.0, (y - 360.0) / 430.0).length()
			var color := Color("#162733").lerp(Color("#060b10"), clampf(room_d, 0.0, 1.0) * 0.85)

			var rel := (p - Vector2(mid_x, mid_y)).abs() - (outer_half - Vector2(outer_rad, outer_rad))
			var outer_sdf := Vector2(maxf(rel.x, 0.0), maxf(rel.y, 0.0)).length() + minf(maxf(rel.x, rel.y), 0.0) - outer_rad
			if outer_sdf < 10.0:
				var drop_sh := clampf((10.0 - outer_sdf) / 10.0, 0.0, 1.0)
				color = color.lerp(Color("#030608"), drop_sh * 0.55)
			if outer_sdf <= 0.0:
				var vertical_rail := (x < LEFT - 12.0 or x > RIGHT + 12.0) and (y > TOP + 14.0 and y < BOTTOM - 14.0)
				var grain_coord := (x + sin(y * 0.04) * 5.0) if vertical_rail else (y + sin(x * 0.03) * 6.0)
				var grain := sin(grain_coord * 0.14) * 0.028 + sin(grain_coord * 0.37) * 0.012
				var wood := Color(0.29 + grain, 0.15 + grain * 0.65, 0.075 + grain * 0.4)
				var bevel_tl := clampf((1.0 - (x - (LEFT - 46.0)) / 14.0) * 0.5 + (1.0 - (y - (TOP - 44.0)) / 14.0) * 0.5, 0.0, 1.0)
				if outer_sdf > -5.5:
					var rim_t := (outer_sdf + 5.5) / 5.5
					wood = wood.lerp(Color("#d49b63") if (x + y < 1280.0) else Color("#180b05"), rim_t * 0.48)
				else:
					var gloss := exp(-pow((outer_sdf + 16.0) / 6.0, 2.0)) * 0.14
					wood = wood.lerp(Color("#e8b982"), gloss + bevel_tl * 0.06)
				color = wood

				var corner_dx := maxf(absf(x - mid_x) - (outer_half.x - 42.0), 0.0)
				var corner_dy := maxf(absf(y - mid_y) - (outer_half.y - 42.0), 0.0)
				if corner_dx > 0.0 and corner_dy > 0.0:
					var metal_t := clampf((corner_dx + corner_dy) / 52.0, 0.0, 1.0)
					var shine := clampf(0.5 + 0.5 * sin((x - y) * 0.05), 0.0, 1.0)
					var metal := Color("#8a662b").lerp(Color("#f4dc96"), shine * 0.72 + (1.0 - metal_t) * 0.2)
					if corner_dx + corner_dy < 4.5:
						metal = Color("#241509")
					color = metal

				var inner_edge := minf(minf(absf(x - (LEFT - 12.0)), absf(x - (RIGHT + 12.0))), minf(absf(y - (TOP - 12.0)), absf(y - (BOTTOM + 12.0))))
				if inner_edge < 3.5 and x >= LEFT - 15.0 and x <= RIGHT + 15.0 and y >= TOP - 15.0 and y <= BOTTOM + 15.0:
					color = Color("#1e1008").lerp(Color("#b6814b"), inner_edge / 3.5 * 0.6)

				if x >= LEFT and x <= RIGHT and y >= TOP and y <= BOTTOM:
					var radial := Vector2((x - mid_x) / ((RIGHT - LEFT) * 0.55), (y - mid_y) / ((BOTTOM - TOP) * 0.55)).length()
					var felt := Color("#168b74").lerp(Color("#0a4a41"), clampf(radial, 0.0, 1.0) * 0.85)
					var ao := minf(minf(x - LEFT, RIGHT - x), minf(y - TOP, BOTTOM - y))
					if ao < 16.0:
						var shadow_s := 1.0 - ao / 16.0
						var tl_bias := 1.15 if (x - LEFT < 16.0 or y - TOP < 16.0) else 0.75
						felt = felt.lerp(Color("#031c18"), clampf(shadow_s * 0.42 * tl_bias, 0.0, 0.55))
					if absf(x - head_x) < 1.1 and y > TOP + 4.0 and y < BOTTOM - 4.0:
						felt = felt.lerp(Color("#9ad6c8"), 0.24)
					if p.distance_to(foot_spot) < 3.6 or p.distance_to(Vector2(mid_x, mid_y)) < 3.2:
						felt = felt.lerp(Color("#9ad6c8"), 0.30)
					color = felt

				var jaw_pad := -2.0
				var is_top_rail := y >= TOP - 12.0 and y < TOP and absf(x - mid_x) > POCKET_R + jaw_pad + (TOP - y) * 0.65 and x > LEFT + POCKET_R + jaw_pad + (TOP - y) * 0.65 and x < RIGHT - POCKET_R - jaw_pad - (TOP - y) * 0.65
				var is_bot_rail := y > BOTTOM and y <= BOTTOM + 12.0 and absf(x - mid_x) > POCKET_R + jaw_pad + (y - BOTTOM) * 0.65 and x > LEFT + POCKET_R + jaw_pad + (y - BOTTOM) * 0.65 and x < RIGHT - POCKET_R - jaw_pad - (y - BOTTOM) * 0.65
				var is_left_rail := x >= LEFT - 12.0 and x < LEFT and y > TOP + POCKET_R + jaw_pad + (LEFT - x) * 0.65 and y < BOTTOM - POCKET_R - jaw_pad - (LEFT - x) * 0.65
				var is_right_rail := x > RIGHT and x <= RIGHT + 12.0 and y > TOP + POCKET_R + jaw_pad + (x - RIGHT) * 0.65 and y < BOTTOM - POCKET_R - jaw_pad - (x - RIGHT) * 0.65
				if is_top_rail or is_bot_rail or is_left_rail or is_right_rail:
					var depth := 0.0
					if is_top_rail:
						depth = (y - (TOP - 12.0)) / 12.0
						color = Color("#126d5b").lerp(Color("#22a186"), depth)
						if depth > 0.8:
							color = color.lerp(Color("#062a23"), (depth - 0.8) * 2.5)
					elif is_bot_rail:
						depth = (BOTTOM + 12.0 - y) / 12.0
						color = Color("#083930").lerp(Color("#157d68"), depth)
						if depth > 0.8:
							color = color.lerp(Color("#4ec7ab"), (depth - 0.8) * 1.6)
					elif is_left_rail:
						depth = (x - (LEFT - 12.0)) / 12.0
						color = Color("#126d5b").lerp(Color("#20997f"), depth)
						if depth > 0.8:
							color = color.lerp(Color("#062a23"), (depth - 0.8) * 2.5)
					else:
						depth = (RIGHT + 12.0 - x) / 12.0
						color = Color("#083930").lerp(Color("#157d68"), depth)
						if depth > 0.8:
							color = color.lerp(Color("#4ec7ab"), (depth - 0.8) * 1.6)

			var diamond_d := 99.0
			if absf(y - (TOP - 25.0)) < 7.0 or absf(y - (BOTTOM + 25.0)) < 7.0:
				var ry := TOP - 25.0 if y < TOP else BOTTOM + 25.0
				for i in range(1, 8):
					if i != 4:
						var rx := lerpf(LEFT, RIGHT, float(i) / 8.0)
						diamond_d = minf(diamond_d, absf(x - rx) + absf(y - ry))
			if absf(x - (LEFT - 25.0)) < 7.0 or absf(x - (RIGHT + 25.0)) < 7.0:
				var rx := LEFT - 25.0 if x < LEFT else RIGHT + 25.0
				for i in range(1, 4):
					var ry := lerpf(TOP, BOTTOM, float(i) / 4.0)
					diamond_d = minf(diamond_d, absf(x - rx) + absf(y - ry))
			if diamond_d < 5.6:
				if diamond_d > 4.3:
					color = Color("#24140a")
				else:
					var pearl_t := clampf((x - y) * 0.04, -1.0, 1.0) * 0.5 + 0.5
					color = Color("#b8d7d6").lerp(Color("#fffef8"), pearl_t)

			for pocket in pockets:
				var dx := x - pocket.x
				var dy := y - pocket.y
				if absf(dx) < POCKET_R + 2.0 and absf(dy) < POCKET_R + 2.0 and Vector2(dx, dy).length() < POCKET_R + 1.0:
					color = Color("#030506")

			image.set_pixel(px, py, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _create_pocket_sprites() -> void:
	for i in range(pockets.size()):
		var sprite := Sprite2D.new()
		sprite.texture = _make_pocket_texture(i)
		sprite.position = pockets[i]
		sprite.scale = Vector2(0.5, 0.5)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.z_index = -5
		sprite.z_as_relative = false
		add_child(sprite)
		pocket_sprites.append(sprite)


func _make_pocket_texture(index: int) -> ImageTexture:
	const SZ := 120
	const CENTER := 59.5
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var is_side := (index == 1 or index == 4)
	var sx := 0.0
	if index == 0 or index == 3:
		sx = 1.0
	elif index == 2 or index == 5:
		sx = -1.0
	var sy := 1.0 if index < 3 else -1.0
	var rim_r := POCKET_R - 0.6
	var liner_w := 3.6
	for py in range(SZ):
		var wy := (float(py) - CENTER) * 0.5
		for px in range(SZ):
			var wx := (float(px) - CENTER) * 0.5
			var d := Vector2(wx, wy).length()
			if d > rim_r + 7.0:
				continue
			var on_felt_open: bool
			var rail_mask := 0.0
			if is_side:
				on_felt_open = sy * wy > 0.5
				rail_mask = clampf((1.5 - sy * wy) / 3.5, 0.0, 1.0)
			else:
				on_felt_open = (sx * wx > 1.0 and sy * wy > 1.0)
				rail_mask = clampf((2.0 - minf(sx * wx, sy * wy)) / 3.5, 0.0, 1.0)

			var col := Color.TRANSPARENT
			if d < rim_r:
				var t := d / rim_r
				var wall_dir := Vector2(wx, wy).normalized()
				var concave_light := clampf(wall_dir.dot(Vector2(0.7, 0.71)) * 0.5 + 0.5, 0.0, 1.0)
				var deep_d := Vector2(wx + 1.2, wy + 1.2).length() / (rim_r * 0.72)
				var pit := Color("#010203").lerp(Color("#080c0f"), clampf(deep_d * deep_d, 0.0, 1.0) * 0.55)
				if t > 0.68:
					var wall_t := (t - 0.68) / 0.32
					var inner_wall := Color("#030506").lerp(Color("#251b15"), concave_light * 0.78)
					if t > 0.88:
						inner_wall = inner_wall.lerp(Color("#3a2417"), (t - 0.88) / 0.12 * 0.55 * concave_light)
					pit = pit.lerp(inner_wall, wall_t * 0.92)
				col = Color(pit.r, pit.g, pit.b, 1.0)
				if on_felt_open and d > rim_r - 1.2:
					col = Color("#031914").lerp(col, clampf((rim_r - d) * 1.4, 0.0, 1.0))
			elif on_felt_open and d < rim_r + 5.0:
				var bevel_t := 1.0 - (d - rim_r) / 5.0
				col = Color(0.01, 0.06, 0.05, bevel_t * bevel_t * 0.52)

			if rail_mask > 0.01 and d >= rim_r - 0.8 and d < rim_r + liner_w:
				var out_t := (d - rim_r) / liner_w
				var dir := Vector2(wx, wy).normalized()
				var rim_light := clampf(dir.dot(Vector2(0.7, 0.71)) * 0.5 + 0.5, 0.0, 1.0)
				var recess := Color("#120906").lerp(Color("#382317"), out_t * (0.35 + 0.65 * rim_light))
				if out_t > 0.72:
					recess = recess.lerp(Color("#7a5c38"), (out_t - 0.72) / 0.28 * 0.38 * rim_light)
				var alpha := clampf((1.0 - out_t) * 3.5, 0.0, 1.0) * clampf((d - (rim_r - 0.8)) * 2.2, 0.0, 1.0) * rail_mask
				col = col.lerp(Color(recess.r, recess.g, recess.b, 1.0), alpha)

			if col.a > 0.005:
				img.set_pixel(px, py, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_ball_sprites() -> void:
	for i in range(balls.size()):
		var shadow := Sprite2D.new()
		shadow.texture = shadow_texture
		shadow.scale = Vector2(0.68, 0.52)
		shadow.z_index = -1
		shadow.z_as_relative = false
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(shadow)
		shadow_sprites.append(shadow)
	for i in range(balls.size()):
		var sprite := Sprite2D.new()
		sprite.texture = ball_textures[int(balls[i]["n"])]
		sprite.scale = Vector2(R / 37.5, R / 37.5)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.z_index = 0
		sprite.z_as_relative = false
		var material := ShaderMaterial.new()
		material.shader = sphere_shader
		material.set_shader_parameter("is_cue", 1.0 if int(balls[i]["n"]) == 0 else 0.0)
		sprite.material = material
		add_child(sprite)
		ball_sprites.append(sprite)
		ball_materials.append(material)
	_sync_ball_sprites()


func _create_sink_particles() -> void:
	sink_particles = CPUParticles2D.new()
	sink_particles.amount = 10
	sink_particles.lifetime = 0.30
	sink_particles.one_shot = true
	sink_particles.explosiveness = 1.0
	sink_particles.emitting = false
	sink_particles.texture = spark_texture
	sink_particles.z_index = 3
	sink_particles.z_as_relative = false
	sink_particles.direction = Vector2(0, -1)
	sink_particles.spread = 180.0
	sink_particles.initial_velocity_min = 26.0
	sink_particles.initial_velocity_max = 84.0
	sink_particles.gravity = Vector2(0, 42)
	sink_particles.scale_amount_min = 0.22
	sink_particles.scale_amount_max = 0.48
	var grad := Gradient.new()
	grad.set_color(0, Color("#fff5cc"))
	grad.set_color(1, Color(0.55, 0.95, 0.78, 0.0))
	sink_particles.color_ramp = grad
	add_child(sink_particles)


func _sync_ball_sprites() -> void:
	if ball_sprites.size() != balls.size():
		return
	for i in range(balls.size()):
		var live: bool = balls[i]["live"]
		var pos: Vector2 = balls[i]["p"]
		var should_show: bool = live or sink_time[i] > 0.0
		if ball_sprites[i].visible != should_show:
			ball_sprites[i].visible = should_show
		if shadow_sprites[i].visible != live:
			shadow_sprites[i].visible = live
		var texture: Texture2D = ball_textures[int(balls[i]["n"])]
		if ball_sprites[i].texture != texture:
			ball_sprites[i].texture = texture
			ball_materials[i].set_shader_parameter("is_cue", 1.0 if int(balls[i]["n"]) == 0 else 0.0)
		if live:
			if ball_sprites[i].position != pos:
				ball_sprites[i].position = pos
			if ball_sprites[i].modulate != Color.WHITE:
				ball_sprites[i].modulate = Color.WHITE
		if sphere_dirty[i]:
			ball_materials[i].set_shader_parameter("sphere_rotation", sphere_rotations[i])
			sphere_dirty[i] = false
		var pulse := 1.0 + 0.14 * clampf(impact_pulse[i] / 0.1, 0.0, 1.0)
		if live:
			var desired_scale := Vector2(R / 37.5, R / 37.5) * pulse
			if ball_sprites[i].scale != desired_scale:
				ball_sprites[i].scale = desired_scale
			var shadow_pos := pos + Vector2(3.0, 5.0)
			if shadow_sprites[i].position != shadow_pos:
				shadow_sprites[i].position = shadow_pos


func _make_label(rect: Rect2, size: int, alignment: HorizontalAlignment, color: Color = Color("#f3f4ed")) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 3
	label.z_as_relative = false
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.05, 0.88))
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(label)
	return label


func new_game() -> void:
	balls.clear()
	turn = 0
	groups = [-1, -1]
	moving = false
	charging = false
	charging_from_bar = false
	power = 0.0
	english = Vector2.ZERO
	winner = -1
	message = "Jugador 1 rompe · apunta y mantén para tirar"
	first_hit = -1
	sunk.clear()
	cue_sunk = false
	rail_hit = false
	taco_anim = 0.0
	taco_anim_power = 0.0
	set_process(false)

	var cue := _new_ball(0, Vector2(LEFT + (RIGHT - LEFT) * 0.25, (TOP + BOTTOM) * 0.5))
	balls.append(cue)
	var order := _rack_order()
	var spacing := R * 2.03
	var apex := Vector2(LEFT + (RIGHT - LEFT) * 0.75, (TOP + BOTTOM) * 0.5)
	var index := 0
	for row in range(5):
		for col in range(row + 1):
			var pos := apex + Vector2(row * spacing * 0.8660254, (col - row * 0.5) * spacing)
			balls.append(_new_ball(order[index], pos))
			index += 1
	aim_direction = Vector2.RIGHT
	pointer = balls[cue_index]["p"] + aim_direction * 140.0
	sphere_rotations.resize(balls.size())
	sphere_rotations.fill(Basis.IDENTITY)
	sphere_dirty.resize(balls.size())
	sphere_dirty.fill(true)
	impact_pulse.resize(balls.size())
	impact_pulse.fill(0.0)
	sink_time.resize(balls.size())
	sink_time.fill(0.0)
	sink_start.resize(balls.size())
	sink_start.fill(Vector2.ZERO)
	sink_target.resize(balls.size())
	sink_target.fill(Vector2.ZERO)
	impact_flashes.clear()
	block_alerts.clear()
	_sync_ball_sprites()
	_update_hud()
	queue_redraw()


func _new_ball(number: int, pos: Vector2) -> Dictionary:
	return {"n": number, "p": pos, "v": Vector2.ZERO, "w": Vector3.ZERO, "live": true}


func _rack_order() -> Array[int]:
	var solids: Array[int] = [2, 3, 4, 5, 6, 7]
	var stripes: Array[int] = [9, 10, 11, 12, 13, 14, 15]
	solids.shuffle()
	stripes.shuffle()
	var order: Array[int] = [1, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var solid_corner: int = solids.pop_back()
	var stripe_corner: int = stripes.pop_back()
	order[10] = solid_corner
	order[14] = stripe_corner
	var remaining: Array[int] = []
	remaining.append_array(solids)
	remaining.append_array(stripes)
	remaining.shuffle()
	var slots: Array[int] = [1, 2, 3, 5, 6, 7, 8, 9, 11, 12, 13]
	for i in range(slots.size()):
		order[slots[i]] = remaining[i]
	return order


func _update_hud() -> void:
	if status_label == null or p1_group_label == null or p2_group_label == null:
		return
	var g1 := "Grupo: %s" % _group_name(groups[0]).capitalize()
	var g2 := "Grupo: %s" % _group_name(groups[1]).capitalize()
	if p1_group_label.text != g1:
		p1_group_label.text = g1
	if p2_group_label.text != g2:
		p2_group_label.text = g2
	for p in range(2):
		var panel: Panel = p1_panel if p == 0 else p2_panel
		if panel != null:
			var sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
			var active := (turn == p and winner < 0)
			sb.border_color = Color("#ffd166") if active else Color(0.28, 0.40, 0.46, 0.42)
			sb.bg_color = Color(0.08, 0.14, 0.18, 0.96) if active else Color(0.045, 0.08, 0.105, 0.88)
	var status := ""
	if winner >= 0:
		status = "¡Jugador %d gana! · R o Reiniciar para otra partida" % (winner + 1)
	elif moving:
		status = "Bolas en movimiento…"
	elif charging:
		status = "%s · fuerza %d%%" % [_turn_name(), int(power * 100.0)]
	elif message != "":
		status = message
	else:
		status = "%s · apunta y arrastra para tirar" % _turn_name()
	if status_label.text != status:
		status_label.text = status


func _process(delta: float) -> void:
	var animate := false
	var need_redraw := false
	if taco_anim > 0.0:
		taco_anim = maxf(0.0, taco_anim - delta)
		need_redraw = true
		animate = true
	var changed_balls := false
	for i in range(impact_pulse.size()):
		if impact_pulse[i] > 0.0:
			impact_pulse[i] = maxf(0.0, impact_pulse[i] - delta)
			changed_balls = true
	for idx in range(impact_flashes.size() - 1, -1, -1):
		impact_flashes[idx]["t"] = float(impact_flashes[idx]["t"]) - delta
		if float(impact_flashes[idx]["t"]) <= 0.0:
			impact_flashes.remove_at(idx)
		need_redraw = true
		animate = true
	for idx in range(block_alerts.size() - 1, -1, -1):
		block_alerts[idx]["t"] = float(block_alerts[idx]["t"]) - delta
		if float(block_alerts[idx]["t"]) <= 0.0:
			block_alerts.remove_at(idx)
		need_redraw = true
		animate = true
	for i in range(sink_time.size()):
		if sink_time[i] <= 0.0:
			continue
		sink_time[i] = maxf(0.0, sink_time[i] - delta)
		var t := 1.0 - sink_time[i] / 0.18
		var ease_t := t * t
		ball_sprites[i].position = sink_start[i].lerp(sink_target[i], t)
		ball_sprites[i].scale = Vector2(R / 37.5, R / 37.5) * (1.0 - ease_t * 0.80)
		ball_sprites[i].modulate = Color(1.0 - ease_t * 0.82, 1.0 - ease_t * 0.82, 1.0 - ease_t * 0.82, 1.0 - ease_t * 0.95)
		if sink_time[i] <= 0.0:
			ball_sprites[i].visible = false
		animate = true
	if changed_balls:
		_sync_ball_sprites()
	if need_redraw:
		queue_redraw()
	if not animate:
		set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		new_game()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_cancel_shot()
		return

	if event is InputEventMouseMotion:
		_update_pointer(get_global_mouse_position(), Input.is_key_pressed(KEY_SHIFT) or fine_touch)
		if charging:
			_update_charge()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_cancel_shot()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_update_pointer(get_global_mouse_position(), Input.is_key_pressed(KEY_SHIFT) or fine_touch)
		if event.pressed:
			_pointer_down(pointer)
		else:
			if charging:
				_update_charge()
			_pointer_up()
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if touch_count == 0:
				primary_touch = event.index
				_update_pointer(event.position, false)
				_pointer_down(pointer)
			else:
				fine_touch = true
				_update_pointer(event.position, true)
			touch_count += 1
		else:
			if event.index == primary_touch:
				_pointer_up()
				primary_touch = -1
			touch_count = maxi(0, touch_count - 1)
			fine_touch = touch_count > 0
		return

	if event is InputEventScreenDrag:
		if event.index == primary_touch:
			_update_pointer(event.position, Input.is_key_pressed(KEY_SHIFT) or fine_touch)
			if charging:
				_update_charge()
		elif fine_touch:
			_update_pointer(event.position, true)


func _update_pointer(pos: Vector2, fine: bool) -> void:
	var cue_pos: Vector2 = balls[cue_index]["p"] if cue_index < balls.size() else Vector2.ZERO
	var new_ray := pos - cue_pos
	var in_ui := (pos.x >= RIGHT + 48.0 and pos.x <= RIGHT + 84.0 and pos.y >= TOP + 38.0 and pos.y <= BOTTOM - 38.0) \
		or pos.distance_to(Vector2(1210, 620)) < 25.0
	if not charging and not in_ui and new_ray.length_squared() > 1.0:
		var turn_delta := wrapf(new_ray.angle() - aim_direction.angle(), -PI, PI)
		var sensitivity := 0.2 if new_ray.length() < 72.0 else 1.0
		if fine:
			sensitivity *= 0.2
		aim_direction = aim_direction.rotated(turn_delta * sensitivity).normalized()
	var changed := pointer.distance_to(pos) > 0.2
	pointer = pos
	if charging and charging_from_bar:
		_update_charge()
	if changed:
		queue_redraw()


func _update_charge() -> void:
	var pull := 0.0
	if charging_from_bar:
		pull = 1.0 - clampf((pointer.y - (TOP + 46.0)) / (BOTTOM - TOP - 92.0), 0.0, 1.0)
	else:
		pull = maxf(0.0, -(pointer - charge_start).dot(aim_direction))
	var raw := clampf((pull - 9.0) / MAX_DRAG, 0.0, 1.0)
	power = raw * raw * (3.0 - 2.0 * raw)
	var percent := int(power * 100.0)
	if percent != _last_hud_power:
		_last_hud_power = percent
		_update_hud()
	queue_redraw()


func _pointer_down(pos: Vector2) -> void:
	if pos.x > 1000.0 and pos.y > 650.0:
		new_game()
		return
	if winner >= 0:
		new_game()
		return
	if moving:
		return
	if not cue_sunk and pos.distance_to(Vector2(1210, 620)) < 22.0:
		english = (pos - Vector2(1210, 620)) / 15.0
		if english.length() > 1.0:
			english = english.normalized()
		queue_redraw()
		return
	if not cue_sunk and pos.x >= RIGHT + 48.0 and pos.x <= RIGHT + 84.0 and pos.y >= TOP + 38.0 and pos.y <= BOTTOM - 38.0:
		charging = true
		charging_from_bar = true
		charge_start = pos
		pointer = pos
		taco_anim = 0.0
		_update_charge()
		_update_hud()
		queue_redraw()
		return
	if cue_sunk:
		_place_cue(pos)
		return
	charging = true
	charging_from_bar = false
	charge_start = pos
	pointer = pos
	power = 0.0
	taco_anim = 0.0
	_update_hud()
	queue_redraw()


func _pointer_up() -> void:
	if not charging:
		return
	_update_charge()
	charging = false
	if moving or cue_sunk:
		charging_from_bar = false
		return
	if (not charging_from_bar and pointer.distance_to(charge_start) < 12.0) or power < 0.005:
		power = 0.0
		charging_from_bar = false
		_update_hud()
		queue_redraw()
		return
	var cue: Dictionary = balls[cue_index]
	var shot_speed: float = MAX_SPEED * power
	cue["v"] = aim_direction * shot_speed
	var roll_axis := Vector2(-aim_direction.y, aim_direction.x)
	var roll_rate: float = shot_speed / R * (1.0 - english.y * 0.8)
	cue["w"] = Vector3(roll_axis.x * roll_rate, roll_axis.y * roll_rate, english.x * shot_speed / R * 0.45)
	moving = true
	first_hit = -1
	sunk.clear()
	cue_sunk = false
	rail_hit = false
	taco_anim_power = power
	taco_anim = 0.14
	set_process(true)
	power = 0.0
	charging_from_bar = false
	message = ""
	_update_hud()
	queue_redraw()


func _cancel_shot() -> void:
	if not charging:
		return
	charging = false
	charging_from_bar = false
	power = 0.0
	taco_anim = 0.0
	_update_hud()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not moving:
		return
	var step := minf(delta, 1.0 / 30.0) / float(SUBSTEPS)
	for _sub in range(SUBSTEPS):
		_physics_step(step)
	_sync_ball_sprites()
	if _all_stopped():
		moving = false
		_resolve_turn()
		_sync_ball_sprites()
		_update_hud()
		queue_redraw()


func _physics_step(dt: float) -> void:
	for i in range(balls.size()):
		if not balls[i]["live"]:
			continue
		var vel: Vector2 = balls[i]["v"]
		var angular: Vector3 = balls[i]["w"]
		var speed := vel.length()
		if speed < STOP_SPEED:
			balls[i]["v"] = Vector2.ZERO
			balls[i]["w"] = Vector3.ZERO
			continue
		balls[i]["p"] += vel * dt
		if absf(angular.z) > 0.01:
			vel += Vector2(-vel.y, vel.x).normalized() * angular.z * R * SIDE_SPIN_CURVE * dt
		var roll_velocity := Vector2(angular.y * R, -angular.x * R)
		var slip := vel - roll_velocity
		if slip.length_squared() > 1.0:
			var slip_length := slip.length()
			var friction_step := minf(KINETIC_FRICTION * dt, slip_length / 3.5)
			var slip_dir := slip / slip_length
			vel -= slip_dir * friction_step
			angular.x -= slip_dir.y * friction_step * 2.5 / R
			angular.y += slip_dir.x * friction_step * 2.5 / R
			var remaining_slip := vel - Vector2(angular.y * R, -angular.x * R)
			if slip.dot(remaining_slip) <= 0.0 or remaining_slip.length_squared() < 1.0:
				angular.x = -vel.y / R
				angular.y = vel.x / R
		else:
			var next_speed := maxf(0.0, speed - ROLLING_RESISTANCE * dt)
			vel = Vector2.ZERO if next_speed < STOP_SPEED else vel * (next_speed / speed)
			angular.x = -vel.y / R
			angular.y = vel.x / R
		angular.z *= exp(-0.45 * dt)
		balls[i]["v"] = vel
		balls[i]["w"] = angular
		var angular_speed := angular.length()
		if angular_speed > 0.001:
			sphere_rotations[i] = Basis(angular / angular_speed, angular_speed * dt) * sphere_rotations[i]
			sphere_dirty[i] = true

	for i in range(balls.size()):
		if not balls[i]["live"]:
			continue
		for pocket in pockets:
			if balls[i]["p"].distance_to(pocket) < POCKET_R:
				_sink(i, pocket)
				break

	for i in range(balls.size()):
		if not balls[i]["live"]:
			continue
		for j in range(i + 1, balls.size()):
			if balls[j]["live"] and (
				(balls[i]["v"] as Vector2).length_squared() > 0.0
				or (balls[j]["v"] as Vector2).length_squared() > 0.0
			):
				_collide(i, j)

	for i in range(balls.size()):
		if balls[i]["live"] and (balls[i]["v"] as Vector2).length_squared() > 0.0:
			_bounce_walls(i)


func _collide(i: int, j: int) -> void:
	var delta: Vector2 = balls[j]["p"] - balls[i]["p"]
	var distance := delta.length()
	var diameter := R * 2.0
	if distance >= diameter:
		return
	var normal := Vector2.RIGHT if distance < 0.001 else delta / distance
	var overlap := diameter - distance
	balls[i]["p"] -= normal * overlap * 0.5
	balls[j]["p"] += normal * overlap * 0.5
	var relative: Vector2 = balls[i]["v"] - balls[j]["v"]
	var along := relative.dot(normal)
	if along <= 0.0:
		return
	var impulse := (1.0 + RESTITUTION) * along * 0.5
	balls[i]["v"] -= normal * impulse
	balls[j]["v"] += normal * impulse
	var tangent := normal.orthogonal()
	var spin_i: Vector3 = balls[i]["w"]
	var spin_j: Vector3 = balls[j]["w"]
	var tangent_speed := relative.dot(tangent) + (spin_i.z + spin_j.z) * R
	var tangent_impulse := clampf(tangent_speed / 7.0, -impulse * 0.06, impulse * 0.06)
	balls[i]["v"] -= tangent * tangent_impulse
	balls[j]["v"] += tangent * tangent_impulse
	spin_i.z -= tangent_impulse * 2.5 / R
	spin_j.z -= tangent_impulse * 2.5 / R
	balls[i]["w"] = spin_i
	balls[j]["w"] = spin_j
	impact_pulse[i] = 0.1
	impact_pulse[j] = 0.1
	impact_flashes.append({"pos": (balls[i]["p"] + balls[j]["p"]) * 0.5, "t": 0.11, "dur": 0.11, "strength": clampf(along / 900.0, 0.35, 1.0)})
	set_process(true)
	if i == cue_index and first_hit < 0:
		first_hit = j
		if _is_illegal_target(int(balls[j]["n"])):
			block_alerts.append({"ball": j, "pos": balls[j]["p"], "t": 0.95, "dur": 0.95})
	elif j == cue_index and first_hit < 0:
		first_hit = i
		if _is_illegal_target(int(balls[i]["n"])):
			block_alerts.append({"ball": i, "pos": balls[i]["p"], "t": 0.95, "dur": 0.95})


func _bounce_walls(i: int) -> void:
	var p: Vector2 = balls[i]["p"]
	var v: Vector2 = balls[i]["v"]
	var w: Vector3 = balls[i]["w"]
	var bounced := false
	if p.x < LEFT + R:
		p.x = LEFT + R
		if v.x < 0.0:
			v.x = -v.x * RAIL_RESTITUTION
			v.y *= 0.965
			bounced = true
	elif p.x > RIGHT - R:
		p.x = RIGHT - R
		if v.x > 0.0:
			v.x = -v.x * RAIL_RESTITUTION
			v.y *= 0.965
			bounced = true
	if p.y < TOP + R:
		p.y = TOP + R
		if v.y < 0.0:
			v.y = -v.y * RAIL_RESTITUTION
			v.x *= 0.965
			bounced = true
	elif p.y > BOTTOM - R:
		p.y = BOTTOM - R
		if v.y > 0.0:
			v.y = -v.y * RAIL_RESTITUTION
			v.x *= 0.965
			bounced = true
	if bounced:
		w.z *= 0.82
	balls[i]["p"] = p
	balls[i]["v"] = v
	balls[i]["w"] = w
	if bounced and first_hit >= 0:
		rail_hit = true


func _sink(i: int, pocket: Vector2) -> void:
	balls[i]["live"] = false
	balls[i]["v"] = Vector2.ZERO
	balls[i]["w"] = Vector3.ZERO
	if ball_sprites.size() == balls.size():
		sink_time[i] = 0.18
		sink_start[i] = balls[i]["p"]
		sink_target[i] = pocket
		ball_sprites[i].position = sink_start[i]
		ball_sprites[i].visible = true
		shadow_sprites[i].visible = false
		set_process(true)
	if sink_particles != null:
		sink_particles.position = pocket
		sink_particles.emitting = false
		sink_particles.restart()
		sink_particles.emitting = true
	var number: int = balls[i]["n"]
	if i == cue_index:
		cue_sunk = true
	else:
		sunk.append(number)
	queue_redraw()


func _all_stopped() -> bool:
	for ball in balls:
		if ball["live"] and (ball["v"] as Vector2).length_squared() > 0.0:
			return false
	return true


func _resolve_turn() -> void:
	var own_potted := false
	var eight_potted := sunk.has(8)
	var group_before: int = groups[turn]
	for number in sunk:
		if number == 8:
			continue
		if group_before == -1:
			groups[turn] = 0 if number < 8 else 1
			groups[1 - turn] = 1 - groups[turn]
			group_before = groups[turn]
		if _group(number) == groups[turn]:
			own_potted = true

	if eight_potted:
		if not cue_sunk and group_before != -1 and _remaining(turn) == 0:
			winner = turn
		else:
			winner = 1 - turn
		message = ""
		return

	if cue_sunk:
		turn = 1 - turn
		cue_sunk = true
		message = "Falta: coloca la blanca en una zona libre"
	elif first_hit < 0:
		turn = 1 - turn
		message = "Falta: no hubo contacto · coloca la blanca"
		cue_sunk = true
	elif own_potted:
		message = "%s continúa" % _turn_name()
	else:
		turn = 1 - turn
		message = ""


func _remaining(player: int) -> int:
	var count := 0
	for i in range(balls.size()):
		if i == cue_index or not balls[i]["live"] or balls[i]["n"] == 8:
			continue
		if _group(balls[i]["n"]) == groups[player]:
			count += 1
	return count


func _place_cue(pos: Vector2) -> void:
	if pos.x < LEFT + R or pos.x > RIGHT - R or pos.y < TOP + R or pos.y > BOTTOM - R:
		return
	for pocket in pockets:
		if pos.distance_to(pocket) < POCKET_R + 3.0:
			return
	for i in range(balls.size()):
		if i != cue_index and balls[i]["live"] and pos.distance_to(balls[i]["p"]) < R * 2.0 + 2.0:
			return
	balls[cue_index]["p"] = pos
	balls[cue_index]["live"] = true
	balls[cue_index]["v"] = Vector2.ZERO
	balls[cue_index]["w"] = Vector3.ZERO
	sink_time[cue_index] = 0.0
	cue_sunk = false
	message = ""
	_sync_ball_sprites()
	_update_hud()
	queue_redraw()


func _group(number: int) -> int:
	return 0 if number < 8 else 1


func _group_name(group: int) -> String:
	if group == 0:
		return "lisas"
	if group == 1:
		return "rayadas"
	return "abierta"


func _turn_name() -> String:
	return "Jugador %d" % (turn + 1)


func _is_illegal_target(number: int) -> bool:
	if number <= 0:
		return false
	if groups[turn] == -1:
		return number == 8
	if _remaining(turn) > 0:
		return _group(number) != groups[turn] or number == 8
	return number != 8


func _draw_block_icon(center: Vector2, radius: float, alpha: float = 1.0) -> void:
	draw_circle(center + Vector2(0, 1.5), radius + 1.5, Color(0.0, 0.0, 0.0, 0.45 * alpha))
	draw_circle(center, radius, Color(0.86, 0.12, 0.14, 0.30 * alpha))
	var d := (radius - 1.5) * 0.7071
	draw_line(center - Vector2(d, d), center + Vector2(d, d), Color(0.05, 0.01, 0.01, 0.75 * alpha), 4.2, true)
	draw_arc(center, radius, 0.0, TAU, 28, Color(0.05, 0.01, 0.01, 0.75 * alpha), 4.0, true)
	draw_arc(center, radius, 0.0, TAU, 28, Color(1.0, 0.24, 0.24, 0.96 * alpha), 2.5, true)
	draw_line(center - Vector2(d, d), center + Vector2(d, d), Color(1.0, 0.24, 0.24, 0.96 * alpha), 2.5, true)


func _draw() -> void:
	_draw_avatars()
	_draw_ball_trays()
	_draw_effect_selector()
	_draw_power_bar()
	var show_cue := false
	var blocked_ball := -1
	if not moving and winner < 0 and cue_index < balls.size() and balls[cue_index]["live"]:
		var cue_pos: Vector2 = balls[cue_index]["p"]
		var aim := aim_direction
		var guide := _aim_endpoint(cue_pos, aim)
		var end: Vector2 = guide["point"]
		_draw_faded_aim(cue_pos + aim * R, end)
		if int(guide["ball"]) >= 0:
			var target_idx := int(guide["ball"])
			var target: Vector2 = balls[target_idx]["p"]
			var illegal := _is_illegal_target(int(balls[target_idx]["n"]))
			var normal := (target - end).normalized()
			if illegal:
				blocked_ball = target_idx
				draw_circle(end, R, Color(1.0, 0.22, 0.22, 0.16))
				draw_arc(end, R, 0.0, TAU, 28, Color(1.0, 0.30, 0.30, 0.90), 1.6, true)
				_draw_faded_line(target + normal * R, target + normal * 38.0, Color(1.0, 0.28, 0.28, 0.55), 1.5, 5)
				_draw_block_icon(target, R + 2.5, 0.98)
			else:
				draw_circle(end, R, Color(1.0, 1.0, 1.0, 0.15))
				draw_arc(end, R, 0.0, TAU, 28, Color("#ffffff", 0.88), 1.4, true)
				var target_tip := target + normal * 58.0
				_draw_faded_line(target + normal * R, target_tip, Color("#ffe39a", 0.92), 1.8, 6)
				draw_line(target_tip, target_tip - normal.rotated(0.55) * 9.0, Color("#ffe39a", 0.72), 1.4, true)
				draw_line(target_tip, target_tip - normal.rotated(-0.55) * 9.0, Color("#ffe39a", 0.72), 1.4, true)
			var tangent := aim - normal * aim.dot(normal)
			if tangent.length_squared() > 0.01:
				_draw_faded_line(end, end + tangent.normalized() * 38.0, Color("#bdeaff", 0.72), 1.2, 5)
		elif bool(guide["wall"]):
			_draw_faded_line(end, end + aim.bounce(guide["normal"]) * 120.0, Color(1, 1, 1, 0.34), 1.0, 6)
		for i in range(balls.size()):
			if i != cue_index and i != blocked_ball and balls[i]["live"] and pointer.distance_to(balls[i]["p"]) <= R + 5.0 and _is_illegal_target(int(balls[i]["n"])):
				_draw_block_icon(balls[i]["p"], R + 2.5, 0.98)
		if charging or taco_anim > 0.0:
			show_cue = true
			var pull := power if charging else taco_anim_power * clampf(taco_anim / 0.14, 0.0, 1.0)
			var tip := cue_pos - aim * (R + 12.0 + pull * 52.0)
			if cue_sprite != null and cue_shadow_sprite != null:
				var ang := aim.angle()
				cue_sprite.position = tip
				cue_sprite.rotation = ang
				cue_shadow_sprite.position = tip + Vector2(4.0, 7.0)
				cue_shadow_sprite.rotation = ang
	if cue_sprite != null and cue_shadow_sprite != null:
		if cue_sprite.visible != show_cue:
			cue_sprite.visible = show_cue
			cue_shadow_sprite.visible = show_cue
	for alert in block_alerts:
		var bt := clampf(float(alert["t"]) / float(alert["dur"]), 0.0, 1.0)
		var b_idx := int(alert["ball"])
		var bpos: Vector2 = balls[b_idx]["p"] if (b_idx >= 0 and b_idx < balls.size() and balls[b_idx]["live"]) else Vector2(alert["pos"])
		var pulse := 1.0 + sin((1.0 - bt) * PI * 4.0) * 0.1
		_draw_block_icon(bpos, (R + 3.0) * pulse, clampf(bt * 1.6, 0.0, 1.0))
	for flash in impact_flashes:
		var ft := clampf(float(flash["t"]) / float(flash["dur"]), 0.0, 1.0)
		var fpos: Vector2 = flash["pos"]
		var fs := float(flash["strength"])
		var fr := lerpf(16.0, 5.0, ft) * fs
		if spark_texture != null:
			draw_texture_rect(spark_texture, Rect2(fpos - Vector2(fr, fr), Vector2(fr * 2.0, fr * 2.0)), false, Color(1.0, 0.96, 0.78, ft * 0.85))
		draw_arc(fpos, lerpf(14.0, 3.0, ft) * fs, 0.0, TAU, 16, Color(1.0, 0.96, 0.82, ft * 0.65), 1.5, true)
	if cue_sunk and not moving:
		draw_arc(pointer, R, 0.0, TAU, 28, Color("#83f5c1", 0.9), 1.8, true)


func _draw_faded_aim(from: Vector2, to: Vector2) -> void:
	_draw_faded_line(from, to, Color(1.0, 1.0, 1.0, 0.72), 1.4, 20)


func _draw_faded_line(from: Vector2, to: Vector2, base_color: Color, width: float, steps: int) -> void:
	var distance := from.distance_to(to)
	if distance < 1.0:
		return
	var direction := (to - from) / distance
	for i in range(steps):
		var a := distance * float(i) / float(steps)
		var b := distance * float(i + 1) / float(steps)
		var alpha := base_color.a * (1.0 - float(i) / float(steps))
		draw_line(from + direction * a, from + direction * b, Color(base_color.r, base_color.g, base_color.b, alpha), width, true)


func _draw_effect_selector() -> void:
	var center := Vector2(1210, 620)
	draw_circle(center + Vector2(1, 3), 23.0, Color(0, 0, 0, 0.45))
	draw_circle(center, 20.0, Color("#f2efe3"))
	draw_circle(center + Vector2(-4, -5), 9.0, Color(1, 1, 1, 0.45))
	draw_arc(center, 20.0, 0.0, TAU, 32, Color("#e8c374"), 2.0, true)
	draw_line(center + Vector2(-13, 0), center + Vector2(13, 0), Color("#7d8e86", 0.55), 1.0, true)
	draw_line(center + Vector2(0, -13), center + Vector2(0, 13), Color("#7d8e86", 0.55), 1.0, true)
	draw_circle(center + english * 14.0, 4.2, Color("#e03c3c"))
	draw_arc(center + english * 14.0, 4.2, 0.0, TAU, 16, Color("#fff8f0"), 1.0, true)


func _draw_avatars() -> void:
	var centers := [Vector2(56, 41), Vector2(1224, 41)]
	for player in range(2):
		var center: Vector2 = centers[player]
		var active := (turn == player and winner < 0)
		var accent := Color("#3ab9e8") if player == 0 else Color("#ef8c46")
		if active:
			draw_circle(center, 24.0, Color(1.0, 0.82, 0.35, 0.20))
		draw_circle(center, 19.0, Color("#0a1216"))
		draw_circle(center, 16.5, accent)
		draw_circle(center + Vector2(0, 7), 8.0, Color("#18323e") if player == 0 else Color("#4d2513"))
		draw_circle(center + Vector2(0, -4), 5.0, Color("#ffe8c6"))
		draw_arc(center, 19.0, 0.0, TAU, 28, Color("#ffd166") if active else Color("#4c646d"), 2.4 if active else 1.6, true)
		var g := groups[player]
		if g == 0 or g == 1:
			var icon_pos := Vector2(174, 52) if player == 0 else Vector2(1088, 52)
			var sample := 2 if g == 0 else 10
			draw_texture_rect(ball_textures[sample], Rect2(icon_pos - Vector2(8, 8), Vector2(16, 16)), false)


func _draw_ball_trays() -> void:
	var tray_rects := [Rect2(248.0, 675.0, 262.0, 34.0), Rect2(770.0, 675.0, 262.0, 34.0)]
	for side in range(2):
		var r: Rect2 = tray_rects[side]
		_draw_capsule_rect(r, Color("#091116"), Color(0.24, 0.36, 0.42, 0.45))
		var origin_x := r.position.x + 16.0
		var drawn := 0
		for i in range(balls.size()):
			var number: int = balls[i]["n"]
			if number == 0 or number == 8 or balls[i]["live"] or _group(number) != groups[side]:
				continue
			var bx := origin_x + drawn * 31.0
			var by := r.position.y + 6.0
			draw_circle(Vector2(bx + 12.0, by + 13.0), 10.5, Color(0, 0, 0, 0.42))
			draw_texture_rect(ball_textures[number], Rect2(bx, by, 22.0, 22.0), false)
			drawn += 1


func _draw_capsule_rect(rect: Rect2, fill: Color, border: Color) -> void:
	var rad := minf(rect.size.x, rect.size.y) * 0.5
	draw_rect(Rect2(rect.position.x + rad, rect.position.y, rect.size.x - rad * 2.0, rect.size.y), fill)
	draw_circle(Vector2(rect.position.x + rad, rect.position.y + rad), rad, fill)
	draw_circle(Vector2(rect.end.x - rad, rect.position.y + rad), rad, fill)
	draw_line(Vector2(rect.position.x + rad, rect.position.y), Vector2(rect.end.x - rad, rect.position.y), border, 1.4, true)
	draw_line(Vector2(rect.position.x + rad, rect.end.y), Vector2(rect.end.x - rad, rect.end.y), border, 1.4, true)
	draw_arc(Vector2(rect.position.x + rad, rect.position.y + rad), rad, PI * 0.5, PI * 1.5, 16, border, 1.4, true)
	draw_arc(Vector2(rect.end.x - rad, rect.position.y + rad), rad, -PI * 0.5, PI * 0.5, 16, border, 1.4, true)


func _draw_vertical_capsule(rect: Rect2, fill: Color) -> void:
	var rad := rect.size.x * 0.5
	if rect.size.y <= rad * 2.0:
		draw_circle(rect.get_center(), rect.size.y * 0.5, fill)
		return
	draw_rect(Rect2(rect.position.x, rect.position.y + rad, rect.size.x, rect.size.y - rad * 2.0), fill)
	draw_circle(Vector2(rect.position.x + rad, rect.position.y + rad), rad, fill)
	draw_circle(Vector2(rect.position.x + rad, rect.end.y - rad), rad, fill)


func _aim_endpoint(origin: Vector2, direction: Vector2) -> Dictionary:
	var best := 2000.0
	var hit_ball := -1
	var hit_wall := false
	var wall_normal := Vector2.ZERO
	for i in range(balls.size()):
		if i == cue_index or not balls[i]["live"]:
			continue
		var offset: Vector2 = balls[i]["p"] - origin
		var along := offset.dot(direction)
		if along <= 0.0:
			continue
		var side_sq := offset.length_squared() - along * along
		if side_sq > (R * 2.0) ** 2:
			continue
		var distance := along - sqrt((R * 2.0) ** 2 - side_sq)
		if distance < best:
			best = distance
			hit_ball = i
			hit_wall = false
	if direction.x < -0.001:
		var t_left: float = (LEFT + R - origin.x) / direction.x
		if t_left > 0.0 and t_left < best and origin.y + direction.y * t_left >= TOP + R and origin.y + direction.y * t_left <= BOTTOM - R:
			best = t_left
			hit_ball = -1
			hit_wall = true
			wall_normal = Vector2.RIGHT
	elif direction.x > 0.001:
		var t_right: float = (RIGHT - R - origin.x) / direction.x
		if t_right > 0.0 and t_right < best and origin.y + direction.y * t_right >= TOP + R and origin.y + direction.y * t_right <= BOTTOM - R:
			best = t_right
			hit_ball = -1
			hit_wall = true
			wall_normal = Vector2.LEFT
	if direction.y < -0.001:
		var t_top: float = (TOP + R - origin.y) / direction.y
		if t_top > 0.0 and t_top < best and origin.x + direction.x * t_top >= LEFT + R and origin.x + direction.x * t_top <= RIGHT - R:
			best = t_top
			hit_ball = -1
			hit_wall = true
			wall_normal = Vector2.DOWN
	elif direction.y > 0.001:
		var t_bottom: float = (BOTTOM - R - origin.y) / direction.y
		if t_bottom > 0.0 and t_bottom < best and origin.x + direction.x * t_bottom >= LEFT + R and origin.x + direction.x * t_bottom <= RIGHT - R:
			best = t_bottom
			hit_ball = -1
			hit_wall = true
			wall_normal = Vector2.UP
	return {"point": origin + direction * best, "ball": hit_ball, "wall": hit_wall, "normal": wall_normal}


func _draw_power_bar() -> void:
	var bar := Rect2(RIGHT + 56.0, TOP + 46.0, 18.0, BOTTOM - TOP - 92.0)
	var outer := bar.grow(3.5)
	if charging and power > 0.02:
		_draw_vertical_capsule(outer.grow(4.0), Color(1.0, 0.85, 0.35, 0.16 * power))
	_draw_vertical_capsule(outer, Color("#0a1216"))
	_draw_vertical_capsule(bar, Color("#142228"))
	var amount := power if charging else 0.0
	var inner := bar.grow(-2.0)
	var fill_top := inner.end.y - inner.size.y * amount
	var rad := inner.size.x * 0.5
	const STEPS := 28
	for i in range(STEPS):
		var y0 := inner.position.y + inner.size.y * float(i) / float(STEPS)
		var y1 := inner.position.y + inner.size.y * float(i + 1) / float(STEPS)
		var t := 1.0 - float(i) / float(STEPS - 1)
		var color := Color("#2de074").lerp(Color("#f7df3e"), clampf(t * 2.0, 0.0, 1.0))
		if t > 0.5:
			color = Color("#f7df3e").lerp(Color("#f0443c"), (t - 0.5) * 2.0)
		var active := (y1 >= fill_top and charging and amount > 0.005)
		var seg_col := color if active else Color(color, 0.22)
		var seg_rect := Rect2(inner.position.x, y0, inner.size.x, y1 - y0 + 0.8)
		if i == 0:
			draw_circle(Vector2(inner.position.x + rad, inner.position.y + rad), rad, seg_col)
			seg_rect.position.y += rad * 0.65
			seg_rect.size.y = maxf(1.0, seg_rect.size.y - rad * 0.65)
		elif i == STEPS - 1:
			draw_circle(Vector2(inner.position.x + rad, inner.end.y - rad), rad, seg_col)
			seg_rect.size.y = maxf(1.0, seg_rect.size.y - rad * 0.65)
		draw_rect(seg_rect, seg_col)
	_draw_vertical_capsule(Rect2(inner.position.x + 2.0, inner.position.y + 4.0, 3.0, inner.size.y - 8.0), Color(1, 1, 1, 0.22 if charging else 0.10))
	var orad := outer.size.x * 0.5
	var bcol := Color("#ffd166") if charging else Color(0.32, 0.45, 0.50, 0.65)
	draw_line(Vector2(outer.position.x, outer.position.y + orad), Vector2(outer.position.x, outer.end.y - orad), bcol, 1.4, true)
	draw_line(Vector2(outer.end.x, outer.position.y + orad), Vector2(outer.end.x, outer.end.y - orad), bcol, 1.4, true)
	draw_arc(Vector2(outer.position.x + orad, outer.position.y + orad), orad, PI, TAU, 16, bcol, 1.4, true)
	draw_arc(Vector2(outer.position.x + orad, outer.end.y - orad), orad, 0.0, PI, 16, bcol, 1.4, true)


func _draw_dashes(from: Vector2, to: Vector2, color: Color) -> void:
	var length := from.distance_to(to)
	if length < 1.0:
		return
	var direction := (to - from) / length
	var distance := 0.0
	while distance < length:
		var stop := minf(distance + 10.0, length)
		draw_line(from + direction * distance, from + direction * stop, color, 1.5, true)
		distance += 17.0
