class_name Terreno
extends Node3D
## Relevo, lago e consultas de altura. A malha e a fisica usam a mesma grade.

const TAM := 512
const PASSO := 2
const N := TAM / PASSO + 1
const MEIO := TAM / 2.0
const NIVEL_AGUA := -1.1
const LAGO := Vector2(62, -38)
const RAIO_LAGO := 44.0

var alturas := PackedFloat32Array()
var ruido := FastNoiseLite.new()
var manchas := FastNoiseLite.new()
var mat_agua: ShaderMaterial
var mat_chao := ShaderMaterial.new()
var corpo_chao: StaticBody3D
var blocos: Array[MeshInstance3D] = []


func gerar(semente: int) -> void:
	ruido.seed = semente
	ruido.frequency = 0.0065
	ruido.fractal_octaves = 5
	manchas.seed = semente + 7
	manchas.frequency = 0.035
	manchas.fractal_octaves = 3
	alturas.resize(N * N)
	for j in N:
		for i in N:
			alturas[j * N + i] = _bruta(i * PASSO - MEIO, j * PASSO - MEIO)
	_malhas()
	_fisica()
	_agua()


func _bruta(x: float, z: float) -> float:
	var h := (ruido.get_noise_2d(x, z) + 0.22) * 22.0
	h = maxf(h, 0.2 + h * 0.12)
	h = lerpf(0.4 + ruido.get_noise_2d(x * 3.0, z * 3.0) * 0.8, h, smoothstep(12.0, 55.0, Vector2(x, z).length()))
	var d := Vector2(x, z).distance_to(LAGO) + ruido.get_noise_2d(x * 4.0 + 900.0, z * 4.0) * 22.0
	h = lerpf(-5.5, h, smoothstep(RAIO_LAGO * 0.35, RAIO_LAGO * 1.25, d))
	var borda := smoothstep(195.0, 256.0, maxf(absf(x), absf(z)))
	return h + borda * borda * 34.0


func altura(x: float, z: float) -> float:
	var fx := clampf((x + MEIO) / PASSO, 0.0, N - 1.001)
	var fz := clampf((z + MEIO) / PASSO, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var a := alturas[j * N + i]
	var b := alturas[j * N + i + 1]
	var c := alturas[(j + 1) * N + i]
	var d := alturas[(j + 1) * N + i + 1]
	if fx + fz <= 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


func normal(x: float, z: float) -> Vector3:
	return Vector3(altura(x - 1.5, z) - altura(x + 1.5, z), 3.0, altura(x, z - 1.5) - altura(x, z + 1.5)).normalized()


## r = grama/musgo, g = lama, b = rocha
func mascara(x: float, z: float) -> Color:
	var h := altura(x, z)
	var incl := 1.0 - normal(x, z).y
	var clareira := 1.0 - smoothstep(10.0, 26.0, Vector2(x, z).length())
	var margem := 1.0 - smoothstep(0.3, 1.8, h - NIVEL_AGUA)
	var g := clampf(0.42 + manchas.get_noise_2d(x, z) * 1.5 + clareira * 0.5 - margem, 0.0, 1.0)
	return Color(g, margem, smoothstep(0.13, 0.3, incl))


func _malhas() -> void:
	var mat := mat_chao
	mat.shader = load("res://shaders/terreno.gdshader")
	for p in [["folhas", "chao_folhas"], ["folhas_n", "chao_folhas_n"], ["grama", "chao_grama"], ["lama", "chao_lama"], ["rocha", "rocha"], ["foto_neve", "neve"]]:
		mat.set_shader_parameter(p[0], load("res://assets/tex/%s.jpg" % p[1]))
	mat.set_shader_parameter("ruido", textura_ruido(0.02))
	var q := 32
	for cz in range(0, N - 1, q):
		for cx in range(0, N - 1, q):
			var m := Malha.new()
			for j in q + 1:
				for i in q + 1:
					var x := (cx + i) * PASSO - MEIO
					var z := (cz + j) * PASSO - MEIO
					m.ponto(Vector3(x, alturas[(cz + j) * N + cx + i], z), normal(x, z), Vector2.ZERO, mascara(x, z))
			for j in q:
				for i in q:
					var a := j * (q + 1) + i
					m.tri(a, a + 1, a + q + 1)
					m.tri(a + 1, a + q + 2, a + q + 1)
			var mi := MeshInstance3D.new()
			mi.mesh = m.pronta(mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			blocos.append(mi)


## Recorta as bocas das cavernas. So os blocos tocados usam o shader com `discard`,
## que e caro porque impede a placa de pular pixels escondidos.
func abrir_bocas(bocas: PackedVector4Array) -> void:
	var mat: ShaderMaterial = mat_chao.duplicate()
	mat.shader = Shader.new()
	mat.shader.code = mat_chao.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define BOCA")
	mat.set_shader_parameter("qtd_bocas", bocas.size())
	for b in bocas:
		for s in range(0, 15, 2):
			var p := Vector3(b.x + cos(b.w) * s, 0, b.z + sin(b.w) * s)
			for mi in blocos:
				var cx := mi.get_aabb().grow(2.5)
				if p.x > cx.position.x and p.x < cx.end.x and p.z > cx.position.z and p.z < cx.end.z:
					mi.material_override = mat
	var quatro := bocas.duplicate()
	quatro.resize(4)
	mat.set_shader_parameter("bocas", quatro)


func _fisica() -> void:
	# HeightMapShape3D usa 1 m por amostra; interpola na mesma triangulacao da malha
	var f := HeightMapShape3D.new()
	f.map_width = TAM + 1
	f.map_depth = TAM + 1
	var d := PackedFloat32Array()
	d.resize((TAM + 1) * (TAM + 1))
	for j in TAM + 1:
		for i in TAM + 1:
			d[j * (TAM + 1) + i] = altura(i - MEIO, j - MEIO)
	f.map_data = d
	var c := CollisionShape3D.new()
	c.shape = f
	var corpo := StaticBody3D.new()
	corpo.name = "Chao"
	corpo_chao = corpo
	corpo.add_child(c)
	add_child(corpo)


func _agua() -> void:
	mat_agua = ShaderMaterial.new()
	mat_agua.shader = load("res://shaders/agua.gdshader")
	mat_agua.set_shader_parameter("ondas", textura_ruido(0.03, true))
	var p := PlaneMesh.new()
	p.size = Vector2(190, 190)
	p.material = mat_agua
	var mi := MeshInstance3D.new()
	mi.mesh = p
	mi.position = Vector3(LAGO.x, NIVEL_AGUA, LAGO.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func textura_ruido(freq: float, como_normal := false) -> ImageTexture:
	var r := FastNoiseLite.new()
	r.frequency = freq
	r.fractal_octaves = 5
	var img := r.get_seamless_image(256, 256)
	if como_normal:
		img.convert(Image.FORMAT_RGBA8)
		img.bump_map_to_normal_map(6.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
