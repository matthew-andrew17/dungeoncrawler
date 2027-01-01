class_name NightLight
extends Node2D
## A city at night in the rain (BiomeDefinition.gaslight): the whole scene is dimmed to a cold blue and every gas lamp,
## lit window and fire brings its own colours back, warm. Looks only: how far contestants and enemies see is still
## LightMap's, from the same lamps. One texel of light a cell, worked out once; two quads draw it (one multiplies what is
## under it, one adds haze, rain and the drops on the ground), both under the fog.

const AMBIENT := Color(0.34, 0.38, 0.56)
## What a lamp gives at its foot, added to the ambient light.
const GAS := Color(0.80, 0.50, 0.17)
const LAMP_REACH := 1.25
const WINDOW_REACH := 4.6
## A lit landmark (the town clock): how far its dials shine.
const TOWER_REACH := 6.0
## Inside a house: light enough to read by, dim enough not to show through its roof.
const INDOORS := 0.45
## A contestant's own lantern: enough to see who you are.
const LANTERN := Color(0.42, 0.38, 0.32)
const LANTERN_REACH := 150.0
const MAX_PLAYERS := 4
const HEIGHT_SCALE := 192.0
const BOUNDS_MARGIN := 256.0

const HEAD := """
shader_type canvas_item;
render_mode %s;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform vec2 origin;
uniform vec2 inv_col0;
uniform vec2 inv_col1;
uniform vec2 tex_size;
uniform vec3 ambient;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

vec2 to_cell(vec2 p) {
	vec2 d = p - origin;
	return inv_col0 * d.x + inv_col1 * d.y;
}

bool in_grid(vec2 c) {
	return c.x >= 0.0 && c.y >= 0.0 && c.x < tex_size.x && c.y < tex_size.y;
}
"""
const SHADE := """
uniform vec4 lanterns[4];
uniform vec3 lantern;
uniform float max_height;
// The town clock: the front of its foot, and 1 if there is one. Its own shape, so the street behind it stays dark.
uniform vec3 tower;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(floor(p), 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.x + i.y * 4]) + 0.5) / 16.0;
}

void fragment() {
	vec2 at = to_cell(local_pos);
	vec2 here = floor(at + 0.5);
	// The tallest thing that could cover this pixel (height_tex.g): nothing at all for most of the street.
	float reach = in_grid(here) ? texture(height_tex, (here + 0.5) / tex_size).g * 192.0 : max_height;
	for (float h = reach; h > 0.0; h -= 2.0) {
		vec2 c = to_cell(local_pos + vec2(0.0, h));
		vec2 ci = floor(c + 0.5);
		if (in_grid(ci) && h <= texture(height_tex, (ci + 0.5) / tex_size).r * 192.0 + 4.0) {
			at = c;
			break;
		}
	}
	vec3 light = ambient + texture(light_tex, (at + 0.5) / tex_size).rgb;
	for (int i = 0; i < 4; i++) {
		if (lanterns[i].w > 0.0) {
			float d = length((local_pos - lanterns[i].xy) * vec2(1.0, 2.0)) / lanterns[i].w;
			light += lantern * pow(max(0.0, 1.0 - d), 1.5);
		}
	}
	float off = abs(local_pos.x - tower.x);
	float up = tower.y - local_pos.y - off * 0.5;
	float half_wide = up < 31.0 ? 48.0 : up < 149.0 ? 29.0 : 28.0 - (up - 149.0) * 0.9;
	if (tower.z > 0.5 && off < half_wide && up > 0.0) {
		light = max(light, vec3(1.0, 0.86, 0.68));
	}
	light = min(light, vec3(1.0));
	// Stepped and dithered, so a pool of light is pixel art too.
	light = floor(light * 20.0 + bayer4(local_pos)) / 20.0;
	COLOR = vec4(light, 1.0);
}
"""
const AIR := """
uniform float clock = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 cell = to_cell(local_pos);
	vec4 here = in_grid(floor(cell + 0.5)) ? texture(light_tex, (cell + 0.5) / tex_size) : vec4(0.0);
	vec3 lit = ambient + here.rgb;
	vec3 add = here.rgb * 0.10;
	bool ground = in_grid(floor(cell + 0.5)) && texture(height_tex, (floor(cell + 0.5) + 0.5) / tex_size).g < 0.01;
	// The setts are wet: broken, level dashes of lamplight that shift as the water runs.
	if (ground) {
		vec2 dash = floor((local_pos + vec2(floor(local_pos.y) * 5.0, 0.0)) / vec2(7.0, 2.0));
		float wet = hash21(floor(cell * 0.45) + 3.0) * 0.5 + 0.25;
		float glint = hash21(dash) + 0.10 * sin(clock * 1.7 + hash21(dash.yx) * 6.3);
		if (glint > 1.06 - wet * 0.22) {
			add += here.rgb * vec3(0.30, 0.27, 0.40) * here.a;
		}
	}
	// Rain in two depths: short slanting strokes in columns, each falling at its own time.
	for (int k = 0; k < 2; k++) {
		float f = float(k);
		vec2 p = floor(local_pos) + vec2(floor(local_pos.y * 0.25) + f * 7.0, 0.0);
		float col = floor(p.x / (7.0 + f * 4.0));
		float in_col = mod(p.x, 7.0 + f * 4.0);
		float seed = hash21(vec2(col, 3.0 + f));
		float fall = p.y - floor(clock * (300.0 + 90.0 * seed + f * 110.0)) + seed * 400.0;
		float drop = floor(fall / 96.0);
		float along = fall - drop * 96.0;
		if (in_col == floor(hash21(vec2(col, drop)) * 6.0) && along < 7.0 + f * 4.0 && hash21(vec2(drop, col + 9.0)) < 0.55) {
			add += lit * vec3(0.24, 0.27, 0.34) * (0.35 + 0.65 * along / 11.0) * here.a;
		}
	}
	// Where a drop lands: a ring one pixel thick that opens and is gone.
	vec2 spot = floor(local_pos / vec2(26.0, 14.0));
	float beat = clock * 1.6 + hash21(spot) * 9.0;
	vec2 middle = (vec2(hash21(spot + floor(beat)), hash21(spot.yx + floor(beat) * 1.7)) * 0.6 + 0.2) * vec2(26.0, 14.0);
	vec2 off = floor(local_pos) - floor(spot * vec2(26.0, 14.0) + middle);
	float r = fract(beat) * 9.0;
	float ring = abs(length(off * vec2(1.0, 2.0)) - r);
	if (r < 5.0 && ring < 0.8 && ground) {
		add += lit * vec3(0.26, 0.28, 0.32) * (1.0 - r / 5.0) * here.a;
	}
	COLOR = vec4(add, 1.0);
}
"""

var _bounds := Rect2()
var _shade: ShaderMaterial
var _air: ShaderMaterial
var _clock := 0.0
## What was worked out in setup, kept for a lamp that is lit later (add_light).
var _light := PackedFloat32Array()
var _dry := {}
var _picture: Image
var _light_tex: ImageTexture


func setup(map: ArenaMap, lights: LightMap, plan: FloorPlan, terraces: Array, towers: Array[Vector2i] = []) -> NightLight:
	name = "NightLight"
	z_index = 4
	var w := map.layout.width
	var h := map.layout.height
	var light := _light
	light.resize(w * h)
	for lamp: Dictionary in lights.lamps + lights.glows:
		_shine(light, w, h, Vector2(lamp.cell), float(lamp.radius) * LAMP_REACH, 1.0)
	var tall := PackedFloat32Array()
	tall.resize(w * h)
	for y in h:
		for x in w:
			tall[y * w + x] = map.wall_height(Vector2i(x, y))
	for t: Terrace in terraces:
		for front in t.lights:
			_shine(light, w, h, front.cell, WINDOW_REACH, front.warm)
		for y in range(t.block.position.y, t.block.end.y):
			for x in range(t.block.position.x, t.block.end.x):
				tall[y * w + x] = t.height_over(Vector2i(x, y))
	for c in towers:
		_shine(light, w, h, Vector2(c), TOWER_REACH, 0.9)
	var dry := _dry
	for b: Dictionary in plan.buildings:
		for y in range(b.rect.position.y, b.rect.end.y):
			for x in range(b.rect.position.x, b.rect.end.x):
				dry[Vector2i(x, y)] = true
	var picture := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	_picture = picture
	var heights := Image.create_empty(w, h, false, Image.FORMAT_RG8)
	var reach := _reach(tall, w, h)
	for y in h:
		for x in w:
			var v := light[y * w + x]
			var c := Color(GAS.r * v, GAS.g * v, GAS.b * v, 1.0)
			if dry.has(Vector2i(x, y)):
				c = Color(GAS.r * INDOORS, GAS.g * INDOORS, GAS.b * INDOORS, 0.0)
			picture.set_pixel(x, y, c)
			heights.set_pixel(x, y, Color(tall[y * w + x] / HEIGHT_SCALE, reach[y * w + x] / HEIGHT_SCALE, 0.0))
	var origin := map.cell_to_world(Vector2i.ZERO)
	var ax := map.cell_to_world(Vector2i(1, 0)) - origin
	var ay := map.cell_to_world(Vector2i(0, 1)) - origin
	_bounds = Rect2(origin, Vector2.ZERO)
	for corner: Vector2i in [Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		_bounds = _bounds.expand(map.cell_to_world(corner))
	_bounds = _bounds.grow(BOUNDS_MARGIN)
	var inv := Transform2D(ax, ay, Vector2.ZERO).affine_inverse()
	var light_tex := ImageTexture.create_from_image(picture)
	_light_tex = light_tex
	_light = light
	add_to_group("night_light")
	var height_tex := ImageTexture.create_from_image(heights)
	_shade = _layer(HEAD % "blend_mul" + SHADE)
	_air = _layer(HEAD % "blend_add" + AIR)
	for mat: ShaderMaterial in [_shade, _air]:
		mat.set_shader_parameter("light_tex", light_tex)
		mat.set_shader_parameter("height_tex", height_tex)
		mat.set_shader_parameter("origin", origin)
		mat.set_shader_parameter("inv_col0", inv.x)
		mat.set_shader_parameter("inv_col1", inv.y)
		mat.set_shader_parameter("tex_size", Vector2(w, h))
		mat.set_shader_parameter("ambient", Vector3(AMBIENT.r, AMBIENT.g, AMBIENT.b))
	_shade.set_shader_parameter("lantern", Vector3(LANTERN.r, LANTERN.g, LANTERN.b))
	var foot := map.cell_to_world(towers[0]) + Vector2(0, 24) if not towers.is_empty() else Vector2.ZERO
	_shade.set_shader_parameter("tower", Vector3(foot.x, foot.y, 1.0 if not towers.is_empty() else 0.0))
	_shade.set_shader_parameter("max_height", ArenaTiles.WALL_HEIGHT)
	return self


## A lamp lit while the floor is in play (LampRow). `radius` in cells, as LightMap counts it.
func add_light(cell: Vector2i, radius: float) -> void:
	var w := _picture.get_width()
	var h := _picture.get_height()
	var reach := ceili(radius * LAMP_REACH)
	_shine(_light, w, h, Vector2(cell), radius * LAMP_REACH, 1.0)
	for y in range(maxi(0, cell.y - reach), mini(h, cell.y + reach + 1)):
		for x in range(maxi(0, cell.x - reach), mini(w, cell.x + reach + 1)):
			if not _dry.has(Vector2i(x, y)):
				var v := _light[y * w + x]
				_picture.set_pixel(x, y, Color(GAS.r * v, GAS.g * v, GAS.b * v, 1.0))
	_light_tex.update(_picture)


func _layer(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var quad := Node2D.new()
	quad.material = mat
	quad.draw.connect(func() -> void: quad.draw_rect(_bounds, Color.WHITE))
	add_child(quad)
	return mat


static func _shine(light: PackedFloat32Array, w: int, h: int, at: Vector2, reach: float, warm: float) -> void:
	for y in range(maxi(0, floori(at.y - reach)), mini(h, ceili(at.y + reach) + 1)):
		for x in range(maxi(0, floori(at.x - reach)), mini(w, ceili(at.x + reach) + 1)):
			var t := 1.0 - Vector2(x, y).distance_to(at) / reach
			if t > 0.0:
				var s := t * t * (3.0 - 2.0 * t) * warm
				# Two lamps never burn brighter than one: light adds up towards white, not past it into yellow.
				light[y * w + x] = 1.0 - (1.0 - light[y * w + x]) * (1.0 - s)


## The tallest thing whose picture could reach over each cell from further down the screen (0: only the ground shows).
static func _reach(tall: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(w * h)
	for y in h:
		for x in w:
			var up := tall[y * w + x]
			if up <= 0.0:
				continue
			# Straight up the screen is one cell back along both axes for every 16 px.
			for k in ceili(up / ArenaTiles.TILE_SIZE.y) + 1:
				for side: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
					var cx := x - k - side.x
					var cy := y - k - side.y
					if cx >= 0 and cy >= 0:
						out[cy * w + cx] = maxf(out[cy * w + cx], up)
	return out


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, 600.0)
	_air.set_shader_parameter("clock", _clock)
	var spots := PackedVector4Array()
	for p in PlayerRegistry.get_players():
		if spots.size() < MAX_PLAYERS:
			var at := (p as Node2D).global_position
			spots.append(Vector4(at.x, at.y, 0.0, LANTERN_REACH))
	while spots.size() < MAX_PLAYERS:
		spots.append(Vector4.ZERO)
	_shade.set_shader_parameter("lanterns", spots)
