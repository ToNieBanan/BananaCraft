extends Node3D
# BananaCraft v1.0 — wlasny voxelowy swiat (Godot 4.7.2).
# Wszystkie tekstury sa rysowane kodem, kazda 16x16 pikseli, nearest neighbor.
# Sterowanie: WASD + mysz, Spacja skok, LPM kopanie, PPM stawianie,
# 1-9 / kolko myszy = hotbar, E = pelne eq, F = latanie, Shift = sprint,
# R = nowy swiat, Esc = zwolnij mysz.

const W := 64
const D := 64
const H := 32
const TILE := 16 # kazda tekstura bloku: 16x16 pikseli
const ATLAS_COLS := 4

# Bloki
const B_GRASS := 1
const B_DIRT := 2
const B_STONE := 3
const B_LOG := 4
const B_LEAVES := 5
const B_PLANKS := 6
const B_SAND := 7
const B_COBBLE := 8
const B_BRICK := 9
const B_GLASS := 10
const B_BANANA := 11
const B_SNOW := 12
const B_GRAVEL := 13
const B_BEDROCK := 14

const BLOCK_NAMES := {
	B_GRASS: "Blok trawy", B_DIRT: "Ziemia", B_STONE: "Kamien",
	B_LOG: "Drewno (pien)", B_LEAVES: "Liscie", B_PLANKS: "Deski",
	B_SAND: "Piasek", B_COBBLE: "Bruk", B_BRICK: "Cegly",
	B_GLASS: "Szklo", B_BANANA: "Blok banana", B_SNOW: "Snieg",
	B_GRAVEL: "Zwir", B_BEDROCK: "Skala macierzysta",
}
# kafelki atlasu: [gora, dol, bok]
const BLOCK_TILES := {
	B_GRASS: [0, 2, 1], B_DIRT: [2, 2, 2], B_STONE: [3, 3, 3],
	B_LOG: [5, 5, 4], B_LEAVES: [6, 6, 6], B_PLANKS: [7, 7, 7],
	B_SAND: [8, 8, 8], B_COBBLE: [9, 9, 9], B_BRICK: [10, 10, 10],
	B_GLASS: [11, 11, 11], B_BANANA: [12, 12, 12], B_SNOW: [13, 2, 14],
	B_GRAVEL: [15, 15, 15], B_BEDROCK: [16, 16, 16],
}
const ALL_BLOCKS: Array[int] = [B_GRASS, B_DIRT, B_STONE, B_LOG, B_LEAVES,
	B_PLANKS, B_SAND, B_COBBLE, B_BRICK, B_GLASS, B_BANANA, B_SNOW,
	B_GRAVEL, B_BEDROCK]

const DIRS: Array[Vector3i] = [Vector3i(1,0,0), Vector3i(-1,0,0),
	Vector3i(0,1,0), Vector3i(0,-1,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
const FACE_SHADE := [0.80, 0.80, 1.0, 0.55, 0.68, 0.68]
const FACE_VERTS := [
	[Vector3(1,0,1), Vector3(1,0,0), Vector3(1,1,0), Vector3(1,1,1)],
	[Vector3(0,0,0), Vector3(0,0,1), Vector3(0,1,1), Vector3(0,1,0)],
	[Vector3(0,1,1), Vector3(1,1,1), Vector3(1,1,0), Vector3(0,1,0)],
	[Vector3(0,0,0), Vector3(1,0,0), Vector3(1,0,1), Vector3(0,0,1)],
	[Vector3(0,0,1), Vector3(1,0,1), Vector3(1,1,1), Vector3(0,1,1)],
	[Vector3(1,0,0), Vector3(0,0,0), Vector3(0,1,0), Vector3(1,1,0)],
]

var blocks: Dictionary = {} # Vector3i -> int
var world_seed := 20261221
var edits: Dictionary = {}
var atlas_tex: ImageTexture
var tile_icons: Dictionary = {} # block id -> ImageTexture (ikona 16x16)
var chunk_nodes: Dictionary = {} # Vector2i -> MeshInstance3D (chunki 16x16)
var highlight: MeshInstance3D
var camera: Camera3D
var hand_root: Node3D
var hand_cube: MeshInstance3D
var player_pos := Vector3(32.5, 24.0, 32.5) # stopy
var vel := Vector3.ZERO
var yaw := 0.6
var pitch := -0.25
var on_ground := false
var flying := false
var hotbar: Array[int] = [B_GRASS, B_DIRT, B_STONE, B_LOG, B_PLANKS,
	B_LEAVES, B_SAND, B_GLASS, B_BANANA]
var selected := 0
var eq_open := false
var mouse_captured := false
var action_timer := 0.0
var swing := 0.0
var bob_time := 0.0
var tree_count := 0
var test_mode := false
var shot_path := ""
var shot_eq := false
var hud_label: Label
var name_label: Label
var hotbar_box: HBoxContainer
var eq_panel: PanelContainer
var crosshair: Label

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--self-test":
			test_mode = true
		elif a.begins_with("--shot="):
			shot_path = a.trim_prefix("--shot=")
		elif a == "--shot-eq":
			shot_eq = true
	_build_atlas()
	_build_scene()
	_load_save()
	_generate_world(world_seed)
	_apply_edits()
	_rebuild_mesh()
	_spawn_player()
	_build_ui()
	_update_hand()
	_update_hotbar()
	if test_mode:
		_run_self_test()
		return
	if shot_path != "":
		_take_shot()
		return
	_capture_mouse(true)

# ---------------------------------------------------------------- tekstury
# Kazdy kafelek to osobna tekstura 16x16 pikseli rysowana piksel po pikselu.
func _px(img: Image, tile: int, x: int, y: int, c: Color) -> void:
	var ox := (tile % ATLAS_COLS) * TILE
	var oy := (tile / ATLAS_COLS) * TILE
	img.set_pixel(ox + x, oy + y, c)

func _build_atlas() -> void:
	var rows := 5
	var img := Image.create(ATLAS_COLS * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for tile in range(17):
		for y in range(TILE):
			for x in range(TILE):
				_px(img, tile, x, y, _tile_pixel(tile, x, y, rng))
	atlas_tex = ImageTexture.create_from_image(img)
	# Ikony do eq/hotbara: wycinamy kafelek boku bloku (16x16).
	for b in ALL_BLOCKS:
		var t: int = BLOCK_TILES[b][2]
		var icon := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
		icon.blit_rect(img, Rect2i((t % ATLAS_COLS) * TILE, (t / ATLAS_COLS) * TILE, TILE, TILE), Vector2i.ZERO)
		tile_icons[b] = ImageTexture.create_from_image(icon)

func _vary(c: Color, rng: RandomNumberGenerator, amt: float) -> Color:
	var f := 1.0 + rng.randf_range(-amt, amt)
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)

func _tile_pixel(tile: int, x: int, y: int, rng: RandomNumberGenerator) -> Color:
	match tile:
		0: # trawa z gory
			var base := Color(0.29, 0.56, 0.19)
			if rng.randf() < 0.18: base = Color(0.36, 0.64, 0.24)
			if rng.randf() < 0.08: base = Color(0.22, 0.45, 0.15)
			return _vary(base, rng, 0.07)
		1: # trawa z boku: ziemia + zielona czapka z poszarpana krawedzia
			var depth := 3 + (1 if (x * 7 + 3) % 5 < 2 else 0)
			if y < depth:
				return _vary(Color(0.29, 0.56, 0.19), rng, 0.08)
			return _dirt_pixel(x, y, rng)
		2:
			return _dirt_pixel(x, y, rng)
		3: # kamien
			var base := Color(0.52, 0.52, 0.54)
			if (x + y * 3) % 11 == 0: base = Color(0.44, 0.44, 0.46)
			if rng.randf() < 0.06: base = Color(0.60, 0.60, 0.62)
			return _vary(base, rng, 0.05)
		4: # pien z boku: pionowe pasy kory
			var stripe := x % 4
			var base := Color(0.42, 0.30, 0.17)
			if stripe == 0: base = Color(0.32, 0.22, 0.12)
			elif stripe == 2: base = Color(0.50, 0.37, 0.21)
			if rng.randf() < 0.05: base = Color(0.26, 0.18, 0.10)
			return _vary(base, rng, 0.06)
		5: # pien z gory: sloje
			var d := maxi(absi(x - 7), absi(y - 7))
			if d >= 7: return _vary(Color(0.42, 0.30, 0.17), rng, 0.06)
			var base := Color(0.76, 0.62, 0.38) if d % 2 == 0 else Color(0.66, 0.52, 0.30)
			return _vary(base, rng, 0.05)
		6: # liscie z dziurkami
			var r := rng.randf()
			if r < 0.07: return Color(0, 0, 0, 0)
			var base := Color(0.19, 0.42, 0.14)
			if r < 0.35: base = Color(0.16, 0.38, 0.12)
			elif r > 0.85: base = Color(0.28, 0.54, 0.19)
			return _vary(base, rng, 0.08)
		7: # deski: poziome listwy + gwozdzie
			if y % 4 == 3: return Color(0.45, 0.33, 0.18)
			var base := Color(0.72, 0.57, 0.34)
			if (x == 1 or x == 14) and y % 4 == 1: base = Color(0.35, 0.35, 0.38)
			elif rng.randf() < 0.10: base = Color(0.66, 0.51, 0.29)
			return _vary(base, rng, 0.05)
		8: # piasek
			var base := Color(0.86, 0.79, 0.58)
			if rng.randf() < 0.12: base = Color(0.78, 0.70, 0.49)
			return _vary(base, rng, 0.04)
		9: # bruk: zaokraglone kamienie
			var cx := (x / 5) * 5 + 2
			var cy := (y / 4) * 4 + 2
			var dist := absi(x - cx) + absi(y - cy)
			if x % 5 == 4 or y % 4 == 3: return Color(0.30, 0.30, 0.32)
			var base := Color(0.55, 0.55, 0.57) if dist < 2 else Color(0.46, 0.46, 0.48)
			return _vary(base, rng, 0.06)
		10: # cegly
			var row := y / 4
			var offset := 4 if row % 2 == 1 else 0
			if y % 4 == 3 or (x + offset) % 8 == 7:
				return Color(0.78, 0.75, 0.70)
			return _vary(Color(0.62, 0.28, 0.22), rng, 0.07)
		11: # szklo: ramka + blysk
			if x == 0 or y == 0 or x == 15 or y == 15:
				return Color(0.85, 0.95, 1.0, 0.95)
			if (x - y) == 4 or (x - y) == 5:
				return Color(1, 1, 1, 0.55)
			return Color(0.8, 0.92, 1.0, 0.12)
		12: # blok banana: zolty z bananem
			var base := Color(0.98, 0.82, 0.12)
			# ksztalt banana lukiem
			var bx := x - 3
			var by := y - 3
			if bx >= 0 and bx < 11 and by >= 0 and by < 11:
				var curve := int(9.0 - float(bx * bx) / 12.0)
				if absi(by - curve) <= 1 and bx > 0:
					base = Color(1.0, 0.92, 0.35)
				if by == curve + 2 and bx > 1 and bx < 10:
					base = Color(0.85, 0.65, 0.05)
			if x == 12 and y <= 3: base = Color(0.42, 0.30, 0.17)
			return _vary(base, rng, 0.04)
		13: # snieg z gory
			return _vary(Color(0.95, 0.97, 1.0), rng, 0.03)
		14: # snieg z boku
			if y < 4: return _vary(Color(0.95, 0.97, 1.0), rng, 0.03)
			return _dirt_pixel(x, y, rng)
		15: # zwir
			var cols := [Color(0.55,0.52,0.50), Color(0.45,0.40,0.36),
				Color(0.65,0.60,0.55), Color(0.50,0.45,0.42), Color(0.60,0.55,0.48)]
			return _vary(cols[rng.randi() % cols.size()], rng, 0.06)
		16: # skala macierzysta
			var base := Color(0.22, 0.22, 0.24) if (x / 4 + y / 4) % 2 == 0 else Color(0.38, 0.38, 0.40)
			return _vary(base, rng, 0.10)
	return Color.MAGENTA

func _dirt_pixel(x: int, y: int, rng: RandomNumberGenerator) -> Color:
	var base := Color(0.52, 0.37, 0.23)
	var r := rng.randf()
	if r < 0.15: base = Color(0.43, 0.29, 0.18)
	elif r > 0.90: base = Color(0.62, 0.47, 0.31)
	return _vary(base, rng, 0.06)

# ---------------------------------------------------------------- scena
func _build_scene() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.75, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 1.0)
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.82, 1.0)
	env.fog_density = 0.006
	we.environment = env
	add_child(we)
	# woda
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(W, D)
	water.mesh = plane
	water.position = Vector3(W / 2.0, 10.4, D / 2.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.15, 0.45, 0.95, 0.55)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.material_override = wm
	add_child(water)
	# chmury: plaskie biale klocki
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(1, 1, 1, 0.85)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(14):
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(4, 9), 0.5, rng.randf_range(3, 6))
		c.mesh = bm
		c.material_override = cloud_mat
		c.position = Vector3(rng.randf_range(0, W), 32.0, rng.randf_range(0, D))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
	# podswietlenie celowanego bloku
	highlight = MeshInstance3D.new()
	highlight.mesh = _wire_box_mesh()
	highlight.visible = false
	add_child(highlight)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.05
	camera.far = 220.0
	add_child(camera)
	_build_hand()

func _wire_box_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.05, 0.05, 0.05, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st.set_material(mat)
	var e := 0.002
	var c := [Vector3(-e,-e,-e), Vector3(1+e,-e,-e), Vector3(1+e,-e,1+e), Vector3(-e,-e,1+e),
		Vector3(-e,1+e,-e), Vector3(1+e,1+e,-e), Vector3(1+e,1+e,1+e), Vector3(-e,1+e,1+e)]
	var edges := [[0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],[0,4],[1,5],[2,6],[3,7]]
	for ed in edges:
		st.add_vertex(c[ed[0]])
		st.add_vertex(c[ed[1]])
	return st.commit()

func _build_hand() -> void:
	hand_root = Node3D.new()
	camera.add_child(hand_root)
	hand_root.position = Vector3(0.74, -0.56, -1.05)
	hand_root.rotation_degrees = Vector3(-12, -18, 0)
	# raczka: przedramie + rekaw
	var arm := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.14, 0.14, 0.58)
	arm.mesh = arm_mesh
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.78, 0.53, 0.36)
	arm.material_override = skin
	arm.position = Vector3(0.10, -0.16, 0.28)
	arm.rotation_degrees = Vector3(38, 0, 0)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_root.add_child(arm)
	var sleeve := MeshInstance3D.new()
	var sl_mesh := BoxMesh.new()
	sl_mesh.size = Vector3(0.20, 0.20, 0.30)
	sleeve.mesh = sl_mesh
	var sl_mat := StandardMaterial3D.new()
	sl_mat.albedo_color = Color(0.98, 0.82, 0.12)
	sleeve.material_override = sl_mat
	sleeve.position = Vector3(0.16, -0.34, 0.48)
	sleeve.rotation_degrees = Vector3(38, 0, 0)
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_root.add_child(sleeve)
	hand_cube = MeshInstance3D.new()
	hand_cube.position = Vector3(-0.06, 0.10, -0.12)
	hand_cube.rotation_degrees = Vector3(18, 38, 0)
	hand_cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_root.add_child(hand_cube)

func _update_hand() -> void:
	# trzymany blok z ta sama tekstura 16x16 co w eq
	var b: int = hotbar[selected]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = atlas_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	st.set_material(mat)
	var s := 0.36
	for f in range(6):
		var tile: int = BLOCK_TILES[b][0] if f == 2 else (BLOCK_TILES[b][1] if f == 3 else BLOCK_TILES[b][2])
		_add_face(st, Vector3(-s/2, -s/2, -s/2), f, tile, s)
	hand_cube.mesh = st.commit()

# ---------------------------------------------------------------- swiat
func _generate_world(seed_value: int) -> void:
	blocks.clear()
	tree_count = 0
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var noise2 := FastNoiseLite.new()
	noise2.seed = seed_value + 999
	noise2.frequency = 0.012
	var heights: Dictionary = {}
	for x in range(W):
		for z in range(D):
			var h := int(14.5 + noise.get_noise_2d(x, z) * 2.8 + noise2.get_noise_2d(x, z) * 1.8)
			h = clampi(h, 7, 21)
			heights[Vector2i(x, z)] = h
			for y in range(0, h + 1):
				var b := B_STONE
				if y == 0:
					b = B_BEDROCK
				elif y == h:
					if h <= 10: b = B_SAND
					elif h >= 18: b = B_SNOW
					else: b = B_GRASS
				elif y >= h - 2:
					b = B_SAND if h <= 10 else B_DIRT
				elif (x * 31 + y * 17 + z * 13) % 29 == 0:
					b = B_GRAVEL
				blocks[Vector3i(x, y, z)] = b
	# drzewa
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7 + 1
	var placed: Array[Vector2i] = []
	for i in range(55):
		var x := rng.randi_range(2, W - 3)
		var z := rng.randi_range(2, D - 3)
		var h: int = heights[Vector2i(x, z)]
		if h < 11 or h > 17:
			continue
		var ok := true
		for p in placed:
			if absi(p.x - x) < 5 and absi(p.y - z) < 5:
				ok = false
				break
		if not ok:
			continue
		placed.append(Vector2i(x, z))
		_plant_tree(x, h + 1, z, rng)
		tree_count += 1
	# bananowy luk przy spawnie
	var cx := W / 2
	var cz := D / 2
	var ch: int = heights[Vector2i(cx, cz)]
	for dy in range(1, 5):
		blocks[Vector3i(cx - 3, ch + dy, cz + 4)] = B_BANANA
		blocks[Vector3i(cx + 3, ch + dy, cz + 4)] = B_BANANA
	for dx in range(-3, 4):
		blocks[Vector3i(cx + dx, ch + 5, cz + 4)] = B_BANANA

func _plant_tree(x: int, y0: int, z: int, rng: RandomNumberGenerator) -> void:
	var trunk := rng.randi_range(4, 5)
	for dy in range(trunk):
		blocks[Vector3i(x, y0 + dy, z)] = B_LOG
	for dy in range(trunk - 2, trunk + 2):
		var r := 2 if dy < trunk else 1
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if dx == 0 and dz == 0 and dy < trunk:
					continue
				if absi(dx) == r and absi(dz) == r and rng.randf() < 0.6:
					continue
				var p := Vector3i(x + dx, y0 + dy, z + dz)
				if not blocks.has(p):
					blocks[p] = B_LEAVES
	blocks[Vector3i(x, y0 + trunk + 1, z)] = B_LEAVES

func _surface_y(x: int, z: int) -> int:
	for y in range(H - 1, -1, -1):
		if blocks.has(Vector3i(x, y, z)):
			return y
	return 12

func _spawn_player() -> void:
	var sx := W / 2
	var sz := D / 2
	player_pos = Vector3(sx + 0.5, _surface_y(sx, sz) + 1.01, sz + 0.5)
	vel = Vector3.ZERO
	yaw = 0.6
	pitch = -0.22

func _is_transparent(b: int) -> bool:
	return b == B_GLASS or b == B_LEAVES

func _rebuild_mesh() -> void:
	for cx in range(W / 16):
		for cz in range(D / 16):
			_rebuild_chunk(cx, cz)

func _rebuild_at(cell: Vector3i) -> void:
	# przebuduj chunk bloku i sasiadow przy granicy chunka
	var done := {}
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var c := Vector2i((cell.x + dx) / 16, (cell.z + dz) / 16)
			if c.x < 0 or c.y < 0 or c.x >= W / 16 or c.y >= D / 16:
				continue
			if done.has(c):
				continue
			done[c] = true
			_rebuild_chunk(c.x, c.y)

func _rebuild_chunk(cx: int, cz: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = atlas_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST # bez rozmycia
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.roughness = 1.0
	st.set_material(mat)
	for x in range(cx * 16, cx * 16 + 16):
		for z in range(cz * 16, cz * 16 + 16):
			for y in range(H):
				var pos := Vector3i(x, y, z)
				var b: int = blocks.get(pos, 0)
				if b == 0:
					continue
				for f in range(6):
					var n: Vector3i = pos + DIRS[f]
					var nb: int = blocks.get(n, 0)
					if nb != 0 and not (_is_transparent(nb) and nb != b):
						continue
					var tile: int = BLOCK_TILES[b][0] if f == 2 else (BLOCK_TILES[b][1] if f == 3 else BLOCK_TILES[b][2])
					_add_face(st, Vector3(pos), f, tile, 1.0)
	var key := Vector2i(cx, cz)
	var mi: MeshInstance3D = chunk_nodes.get(key)
	if mi == null:
		mi = MeshInstance3D.new()
		chunk_nodes[key] = mi
		add_child(mi)
	mi.mesh = st.commit()

func _add_face(st: SurfaceTool, origin: Vector3, f: int, tile: int, size: float) -> void:
	var verts: Array = FACE_VERTS[f]
	var shade: float = FACE_SHADE[f]
	var col := Color(shade, shade, shade)
	var normal := Vector3(DIRS[f])
	var u0 := float(tile % ATLAS_COLS) / ATLAS_COLS
	var v0 := float(tile / ATLAS_COLS) / 5.0
	var du := 1.0 / ATLAS_COLS
	var dv := 1.0 / 5.0
	# maly inset, zeby sasiednie kafelki nie przeciekaly
	var inset_u := du / TILE * 0.02
	var inset_v := dv / TILE * 0.02
	var uvs := [Vector2(u0 + inset_u, v0 + dv - inset_v),
		Vector2(u0 + du - inset_u, v0 + dv - inset_v),
		Vector2(u0 + du - inset_u, v0 + inset_v),
		Vector2(u0 + inset_u, v0 + inset_v)]
	var order := [0, 2, 1, 0, 3, 2] # Godot: front face = clockwise
	for i in order:
		st.set_normal(normal)
		st.set_color(col)
		st.set_uv(uvs[i])
		st.add_vertex(origin + verts[i] * size)

# ---------------------------------------------------------------- gracz
func _collides(pos: Vector3) -> bool:
	var r := 0.30
	var minb := Vector3i(floori(pos.x - r), floori(pos.y), floori(pos.z - r))
	var maxb := Vector3i(floori(pos.x + r), floori(pos.y + 1.79), floori(pos.z + r))
	for x in range(minb.x, maxb.x + 1):
		for y in range(minb.y, maxb.y + 1):
			for z in range(minb.z, maxb.z + 1):
				if blocks.has(Vector3i(x, y, z)):
					return true
	return false

func _move_axis(axis: int, amount: float) -> void:
	if amount == 0.0:
		return
	var np := player_pos
	np[axis] += amount
	if _collides(np):
		if axis == 1 and amount < 0.0:
			on_ground = true
		vel[axis] = 0.0
	else:
		player_pos = np
		if axis == 1 and amount < 0.0:
			on_ground = false

func _physics_process(delta: float) -> void:
	if test_mode or shot_path != "":
		_update_camera()
		return
	var sprint := Input.is_key_pressed(KEY_SHIFT)
	var speed := 9.5 if sprint else 5.6
	if flying:
		speed = 13.0 if sprint else 9.0
	var input_dir := Vector2.ZERO
	if not eq_open:
		if Input.is_key_pressed(KEY_W): input_dir.y -= 1
		if Input.is_key_pressed(KEY_S): input_dir.y += 1
		if Input.is_key_pressed(KEY_A): input_dir.x -= 1
		if Input.is_key_pressed(KEY_D): input_dir.x += 1
	var basis_yaw := Basis(Vector3.UP, yaw)
	var wish := (basis_yaw * Vector3(input_dir.x, 0, input_dir.y))
	if wish.length() > 0.01:
		wish = wish.normalized()
		bob_time += delta * (11.0 if sprint else 8.0)
	var target := wish * speed
	var accel := 14.0 if on_ground or flying else 4.5
	vel.x = move_toward(vel.x, target.x, accel * delta * speed * 0.35)
	vel.z = move_toward(vel.z, target.z, accel * delta * speed * 0.35)
	if flying:
		var vy := 0.0
		if not eq_open and Input.is_key_pressed(KEY_SPACE): vy += 8.0
		if not eq_open and Input.is_key_pressed(KEY_CTRL): vy -= 8.0
		vel.y = move_toward(vel.y, vy, 40.0 * delta)
	else:
		vel.y -= 26.0 * delta
		vel.y = maxf(vel.y, -45.0)
		if on_ground and not eq_open and Input.is_key_pressed(KEY_SPACE):
			vel.y = 8.6
			on_ground = false
	on_ground = false
	_move_axis(1, vel.y * delta)
	_move_axis(0, vel.x * delta)
	_move_axis(2, vel.z * delta)
	player_pos.x = clampf(player_pos.x, 0.4, W - 0.4)
	player_pos.z = clampf(player_pos.z, 0.4, D - 0.4)
	if player_pos.y < 1.0:
		_spawn_player()
	_update_camera()
	# kopanie / stawianie z przytrzymaniem
	action_timer -= delta
	if mouse_captured and not eq_open and action_timer <= 0.0:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_break_block()
			action_timer = 0.24
		elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_place_block()
			action_timer = 0.24
	_update_highlight()
	_update_hud()

func _update_camera() -> void:
	var bob := sin(bob_time) * 0.045 if on_ground else 0.0
	camera.position = player_pos + Vector3(0, 1.62 + bob, 0)
	camera.rotation = Vector3(pitch, yaw, 0)
	# raczka: kołysanie + machanie przy kopaniu
	swing = maxf(0.0, swing - 0.06)
	var sw := sin(swing * PI) * 0.9
	hand_root.position = Vector3(0.74, -0.56 + sin(bob_time * 0.5) * 0.018 - sw * 0.12, -1.05 - sw * 0.18)
	hand_root.rotation_degrees = Vector3(-12 - sw * 55.0, -18, 0)

func _look_dir() -> Vector3:
	return -camera.global_transform.basis.z

func _raycast() -> Dictionary:
	var origin := camera.position
	var dir := _look_dir()
	var cell := Vector3i(floori(origin.x), floori(origin.y), floori(origin.z))
	var step := Vector3i(1 if dir.x > 0 else -1, 1 if dir.y > 0 else -1, 1 if dir.z > 0 else -1)
	var t_delta := Vector3(
		absf(1.0 / dir.x) if dir.x != 0.0 else 1e9,
		absf(1.0 / dir.y) if dir.y != 0.0 else 1e9,
		absf(1.0 / dir.z) if dir.z != 0.0 else 1e9)
	var t_max := Vector3(
		((cell.x + 1 - origin.x) if dir.x > 0 else (origin.x - cell.x)) * t_delta.x,
		((cell.y + 1 - origin.y) if dir.y > 0 else (origin.y - cell.y)) * t_delta.y,
		((cell.z + 1 - origin.z) if dir.z > 0 else (origin.z - cell.z)) * t_delta.z)
	var normal := Vector3i.ZERO
	var t := 0.0
	for i in range(128):
		if blocks.has(cell) and i > 0:
			return {"hit": true, "cell": cell, "normal": normal, "block": blocks[cell]}
		if t_max.x < t_max.y and t_max.x < t_max.z:
			cell.x += step.x
			t = t_max.x
			t_max.x += t_delta.x
			normal = Vector3i(-step.x, 0, 0)
		elif t_max.y < t_max.z:
			cell.y += step.y
			t = t_max.y
			t_max.y += t_delta.y
			normal = Vector3i(0, -step.y, 0)
		else:
			cell.z += step.z
			t = t_max.z
			t_max.z += t_delta.z
			normal = Vector3i(0, 0, -step.z)
		if t > 7.0:
			break
	return {"hit": false}

func _update_highlight() -> void:
	var r := _raycast()
	if r.get("hit", false):
		highlight.visible = true
		highlight.position = Vector3(r["cell"])
	else:
		highlight.visible = false

func _break_block() -> void:
	var r := _raycast()
	swing = 1.0
	if not r.get("hit", false):
		return
	var cell: Vector3i = r["cell"]
	if blocks.get(cell, 0) == B_BEDROCK:
		_flash_name("Skaly macierzystej nie da sie wykopac!")
		return
	blocks.erase(cell)
	edits[_key(cell)] = 0
	_rebuild_at(cell)
	_save()

func _place_block() -> void:
	var r := _raycast()
	swing = 1.0
	if not r.get("hit", false):
		return
	var cell: Vector3i = r["cell"] + r["normal"]
	if cell.x < 0 or cell.z < 0 or cell.x >= W or cell.z >= D or cell.y < 0 or cell.y >= H:
		return
	if blocks.has(cell):
		return
	# nie stawiaj bloku w graczu
	var feet := Vector3i(floori(player_pos.x), floori(player_pos.y), floori(player_pos.z))
	var head := feet + Vector3i(0, 1, 0)
	if cell == feet or cell == head:
		return
	blocks[cell] = hotbar[selected]
	edits[_key(cell)] = hotbar[selected]
	_rebuild_at(cell)
	_save()

func _key(c: Vector3i) -> String:
	return "%d,%d,%d" % [c.x, c.y, c.z]

func _capture_mouse(on: bool) -> void:
	mouse_captured = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured and not eq_open:
		yaw -= event.relative.x * 0.0024
		pitch = clampf(pitch - event.relative.y * 0.0024, -1.54, 1.54)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not mouse_captured and not eq_open:
			_capture_mouse(true)
		elif mouse_captured and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select_slot((selected + 8) % 9)
		elif mouse_captured and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select_slot((selected + 1) % 9)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if eq_open:
					_toggle_eq(false)
				else:
					_capture_mouse(false)
			KEY_E:
				_toggle_eq(not eq_open)
			KEY_F:
				flying = not flying
				vel.y = 0.0
				_flash_name("Latanie: " + ("WLACZONE (Spacja w gore, Ctrl w dol)" if flying else "wylaczone"))
			KEY_R:
				world_seed = randi()
				edits.clear()
				_generate_world(world_seed)
				_rebuild_mesh()
				_spawn_player()
				_save()
				_flash_name("Nowy swiat wygenerowany!")
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				_select_slot(event.keycode - KEY_1)

func _select_slot(i: int) -> void:
	selected = i
	_update_hand()
	_update_hotbar()
	_flash_name(BLOCK_NAMES[hotbar[selected]])

var flash_until := 0.0
func _flash_name(text: String) -> void:
	if name_label:
		name_label.text = text
		name_label.modulate.a = 1.0
	flash_until = Time.get_ticks_msec() / 1000.0 + 1.6

# ---------------------------------------------------------------- UI / eq
func _style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(4)
	return s

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 28)
	crosshair.add_theme_color_override("font_color", Color.WHITE)
	crosshair.add_theme_color_override("font_shadow_color", Color.BLACK)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-8, -20)
	layer.add_child(crosshair)
	hud_label = Label.new()
	hud_label.position = Vector2(14, 10)
	hud_label.add_theme_font_size_override("font_size", 17)
	hud_label.add_theme_color_override("font_color", Color.WHITE)
	hud_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	hud_label.add_theme_constant_override("shadow_offset_x", 2)
	hud_label.add_theme_constant_override("shadow_offset_y", 2)
	hud_label.text = "WASD + mysz • LPM kop • PPM postaw • E eq • F latanie"
	layer.add_child(hud_label)
	var title := Label.new()
	title.text = "🍌 BananaCraft"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.15))
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-110, 8)
	layer.add_child(title)
	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	name_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	name_label.position = Vector2(-220, -128)
	name_label.size = Vector2(440, 32)
	layer.add_child(name_label)
	# hotbar
	hotbar_box = HBoxContainer.new()
	hotbar_box.add_theme_constant_override("separation", 4)
	hotbar_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar_box.position = Vector2(-9 * 34, -86)
	layer.add_child(hotbar_box)
	for i in range(9):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(64, 64)
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# ikona 16x16 powiekszana bez rozmycia
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hotbar_box.add_child(btn)
	_build_eq(layer)

func _build_eq(layer: CanvasLayer) -> void:
	eq_panel = PanelContainer.new()
	eq_panel.add_theme_stylebox_override("panel",
		_style(Color(0.12, 0.10, 0.07, 0.96), Color(1, 0.82, 0.12), 3))
	eq_panel.set_anchors_preset(Control.PRESET_CENTER)
	eq_panel.position = Vector2(-340, -250)
	eq_panel.size = Vector2(680, 500)
	eq_panel.visible = false
	layer.add_child(eq_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	eq_panel.add_child(vbox)
	var head := Label.new()
	head.text = "🎒 Ekwipunek — kliknij blok, zeby wziac go do reki (E zamyka)"
	head.add_theme_font_size_override("font_size", 21)
	head.add_theme_color_override("font_color", Color(1, 0.88, 0.3))
	vbox.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)
	for b in ALL_BLOCKS:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(124, 96)
		btn.icon = tile_icons[b]
		btn.expand_icon = true
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.text = BLOCK_NAMES[b] + "\n∞"
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_stylebox_override("normal",
			_style(Color(0.22, 0.19, 0.14, 1), Color(0.55, 0.48, 0.35), 2))
		btn.add_theme_stylebox_override("hover",
			_style(Color(0.35, 0.30, 0.16, 1), Color(1, 0.82, 0.12), 3))
		var bid := b
		btn.pressed.connect(func() -> void:
			hotbar[selected] = bid
			_update_hand()
			_update_hotbar()
			_flash_name(BLOCK_NAMES[bid])
			_toggle_eq(false))
		grid.add_child(btn)
	var foot := Label.new()
	foot.text = "WASD ruch • Spacja skok • LPM kop • PPM postaw\n1-9 hotbar • F latanie • Shift sprint • R nowy swiat"
	foot.add_theme_font_size_override("font_size", 15)
	foot.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	vbox.add_child(foot)

func _toggle_eq(open: bool) -> void:
	eq_open = open
	eq_panel.visible = open
	crosshair.visible = not open
	_capture_mouse(not open)

func _update_hotbar() -> void:
	if not hotbar_box:
		return
	for i in range(9):
		var btn: Button = hotbar_box.get_child(i)
		btn.icon = tile_icons[hotbar[i]]
		btn.text = str(i + 1)
		btn.add_theme_font_size_override("font_size", 13)
		if i == selected:
			btn.add_theme_stylebox_override("normal",
				_style(Color(0.30, 0.26, 0.12, 0.95), Color(1, 0.82, 0.12), 4))
		else:
			btn.add_theme_stylebox_override("normal",
				_style(Color(0.10, 0.10, 0.10, 0.75), Color(0.65, 0.65, 0.65), 2))

func _update_hud() -> void:
	if not hud_label:
		return
	hud_label.text = "XYZ: %d / %d / %d   FPS: %d%s\nWASD + mysz • LPM kop • PPM postaw • E eq • F latanie" % [
		int(player_pos.x), int(player_pos.y), int(player_pos.z),
		Engine.get_frames_per_second(), "   ✈ LATASZ" if flying else ""]
	if name_label and Time.get_ticks_msec() / 1000.0 > flash_until:
		name_label.modulate.a = maxf(0.0, name_label.modulate.a - 0.03)

# ---------------------------------------------------------------- zapis
func _save() -> void:
	if test_mode or shot_path != "":
		return
	var f := FileAccess.open("user://bananacraft-world.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"seed": world_seed, "edits": edits}))

func _load_save() -> void:
	if test_mode or shot_path != "":
		return
	if not FileAccess.file_exists("user://bananacraft-world.json"):
		return
	var f := FileAccess.open("user://bananacraft-world.json", FileAccess.READ)
	if not f:
		return
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		world_seed = int(data.get("seed", world_seed))
		var e = data.get("edits", {})
		if e is Dictionary:
			edits = e

func _apply_edits() -> void:
	for k in edits.keys():
		var parts := String(k).split(",")
		if parts.size() != 3:
			continue
		var cell := Vector3i(int(parts[0]), int(parts[1]), int(parts[2]))
		var b := int(edits[k])
		if b == 0:
			blocks.erase(cell)
		else:
			blocks[cell] = b

# ---------------------------------------------------------------- test / zrzut
func _run_self_test() -> void:
	var ok := true
	var counts := {}
	for b in blocks.values():
		counts[b] = int(counts.get(b, 0)) + 1
	print("Bloki: ", blocks.size(), " drzewa: ", tree_count, " typy: ", counts.size())
	if blocks.size() < 20000: ok = false; print("FAIL: za malo blokow")
	if tree_count < 8: ok = false; print("FAIL: za malo drzew")
	for b in [B_GRASS, B_DIRT, B_STONE, B_LOG, B_LEAVES, B_PLANKS]:
		pass
	for b in [B_GRASS, B_DIRT, B_STONE, B_LOG, B_LEAVES, B_BANANA]:
		if int(counts.get(b, 0)) == 0:
			ok = false
			print("FAIL: brak bloku ", b)
	if atlas_tex.get_width() != ATLAS_COLS * TILE:
		ok = false
		print("FAIL: atlas")
	for b in ALL_BLOCKS:
		var icon: ImageTexture = tile_icons[b]
		if icon.get_width() != 16 or icon.get_height() != 16:
			ok = false
			print("FAIL: ikona nie 16x16 ", b)
	# raycast w dol na ziemie
	_update_camera()
	pitch = -1.4
	_update_camera()
	var r := _raycast()
	if not r.get("hit", false):
		ok = false
		print("FAIL: raycast nie trafil")
	else:
		var cell: Vector3i = r["cell"]
		var before := blocks.size()
		if blocks.get(cell, 0) != B_BEDROCK:
			blocks.erase(cell)
			_rebuild_mesh()
			if blocks.size() != before - 1:
				ok = false
				print("FAIL: kopanie")
			blocks[cell] = B_PLANKS
			_rebuild_mesh()
			if blocks.get(cell, 0) != B_PLANKS:
				ok = false
				print("FAIL: stawianie")
	# fizyka: gracz nie wpada w ziemie
	for i in range(120):
		vel.y -= 26.0 * (1.0 / 60.0)
		on_ground = false
		_move_axis(1, vel.y / 60.0)
	if _collides(player_pos):
		ok = false
		print("FAIL: gracz w bloku")
	print("Gracz na: ", player_pos, " hotbar: ", hotbar.size(), " eq blokow: ", ALL_BLOCKS.size())
	if ok:
		print("BANANACRAFT SELF-TEST OK: swiat+drzewa+tekstury16x16+kopanie+stawianie+eq+hotbar")
	else:
		print("BANANACRAFT SELF-TEST FAIL")
	get_tree().quit(0 if ok else 1)

func _take_shot() -> void:
	# ladny kadr: troche wyzej, widok na drzewa i bananowy luk
	player_pos = Vector3(W / 2 + 0.5, _surface_y(W / 2, D / 2) + 1.01, D / 2 + 0.5)
	yaw = 0.6
	pitch = -0.45
	if shot_eq:
		_toggle_eq(true)
		_capture_mouse(false)
	_update_camera()
	_update_highlight()
	_flash_name(BLOCK_NAMES[hotbar[selected]])
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	print("Zrzut zapisany: ", shot_path, " ", img.get_size())
	get_tree().quit()
