class_name Plantas
## Modelos de arvores e plantas, montados com fotos reais de casca, galhos e folhas.


static func casca(nome: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s.jpg" % nome)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/tex/%s_n.jpg" % nome)
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	return m


static func folha(foto: String, vento: float, some_em := 0.0, tom := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/folhagem.gdshader")
	m.set_shader_parameter("foto", load("res://assets/tex/%s.png" % foto))
	m.set_shader_parameter("vento", vento)
	m.set_shader_parameter("some_em", some_em)
	m.set_shader_parameter("tom", tom)
	return m


## Galho plano de 2 segmentos que cai com o peso. A normal aponta para fora da copa (luz macia).
static func _galho(m: Malha, ini: Vector3, dir: Vector3, comp: float, larg: float, queda: float, giro: float, centro: Vector3, tom: float) -> void:
	var lado := dir.cross(Vector3.UP).normalized().rotated(dir, giro)
	var antes := []
	for k in 3:
		var f := k / 2.0
		var p := ini + dir * comp * f + Vector3.DOWN * queda * f * f
		var nor := ((p - centro).normalized() + Vector3.UP * 0.55).normalized()
		var c := Color(1, 1, 1) * tom * lerpf(0.55, 1.1, f)
		c.a = f * 0.8 + 0.1
		var a := m.ponto(p - lado * larg * 0.5, nor, Vector2(f, 0), c)
		var b := m.ponto(p + lado * larg * 0.5, nor, Vector2(f, 1), c)
		if k > 0:
			m.tri(antes[0], antes[1], a)
			m.tri(antes[1], b, a)
		antes = [a, b]


static func conifera(semente: int, alt: float, mat_casca: Material, mat_folha: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var t := Malha.new()
	var pts := []
	var raios := []
	var torto := Vector3(r.randf_range(-0.4, 0.4), 0, r.randf_range(-0.4, 0.4))
	for k in 8:
		var f := k / 7.0
		pts.append(Vector3(0, -0.4 + f * (alt + 0.2), 0) + torto * sin(f * 3.0) * 0.6)
		raios.append(alt * 0.0165 * pow(1.0 - f, 0.8) + 0.02 + (0.16 if k == 0 else 0.0))
	t.tubo(pts, raios, 9, 2.0, 0.85)
	var g := Malha.new()
	var ini := alt * r.randf_range(0.26, 0.36)
	var y := ini
	while y < alt - 0.3:
		var f := (y - ini) / (alt - ini)
		var comp := lerpf(alt * 0.19, 0.6, pow(f, 0.85)) * (0.55 + 0.45 * smoothstep(0.0, 0.18, f))
		var qtd := 6 if f < 0.75 else 4
		var fase := r.randf() * TAU
		for i in qtd:
			var a := fase + TAU * i / qtd + r.randf_range(-0.25, 0.25)
			var d := Vector3(cos(a), lerpf(-0.12, 0.55, f), sin(a)).normalized()
			var c := comp * r.randf_range(0.75, 1.12)
			var base := Vector3(0, y + r.randf_range(-0.25, 0.25), 0) + torto * sin(y / alt * 3.0) * 0.6
			_galho(g, base, d, c, c * 0.62, c * 0.22, r.randf_range(-0.5, 0.5), Vector3(0, y - 1.5, 0), lerpf(0.72, 1.0, f))
		y += lerpf(0.62, 0.36, f)
	# ponteiro
	for i in 3:
		_galho(g, Vector3(0, alt - 1.0, 0), Vector3.UP, 1.3, 0.6, 0.0, i * 1.05, Vector3(0, alt - 2, 0), 1.0)
	return g.pronta(mat_folha, t.pronta(mat_casca))


static func folhosa(semente: int, alt: float, mat_casca: Material, mat_folha: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var t := Malha.new()
	var g := Malha.new()
	var topo := alt * 0.62
	var pts := []
	var raios := []
	var curva := Vector3(r.randf_range(-0.7, 0.7), 0, r.randf_range(-0.7, 0.7))
	for k in 7:
		var f := k / 6.0
		pts.append(Vector3(0, -0.4 + f * (topo + 0.4), 0) + curva * f * f)
		raios.append(alt * 0.019 * (1.0 - f * 0.68) + (0.18 if k == 0 else 0.0))
	t.tubo(pts, raios, 9, 2.0, 0.85)
	var copa := Vector3(0, alt * 0.66, 0) + curva * 0.8
	var qtd := 9
	for i in qtd:
		var f := lerpf(0.5, 1.0, i / float(qtd - 1))
		var b: Vector3 = Vector3(0, -0.4 + f * (topo + 0.4), 0) + curva * f * f
		var a := i * 2.4 + r.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), lerpf(0.45, 1.5, (f - 0.5) * 2.0), sin(a)).normalized()
		var comp := alt * r.randf_range(0.24, 0.34)
		var meio := b + d * comp * 0.5 + Vector3(r.randf_range(-0.3, 0.3), 0.25, r.randf_range(-0.3, 0.3))
		var fim := b + d * comp + Vector3.UP * 0.5
		t.tubo([b, meio, fim], [alt * 0.008, alt * 0.005, 0.02], 5, 1.0, 0.5)
		for k in 17:
			var q := r.randf_range(0.3, 1.0)
			var p: Vector3 = b.lerp(meio, q * 2.0) if q < 0.5 else meio.lerp(fim, q * 2.0 - 1.0)
			var gd := (d * 0.5 + Vector3(r.randf_range(-1, 1), r.randf_range(-0.35, 0.8), r.randf_range(-1, 1))).normalized()
			var c := r.randf_range(1.5, 2.5) * alt / 13.0
			var fora := clampf((p + gd * c).distance_to(copa) / (alt * 0.36), 0.0, 1.0)
			_galho(g, p, gd, c, c * 0.62, c * 0.2, r.randf_range(-1.2, 1.2), copa - Vector3(0, 2, 0), lerpf(0.55, 1.0, fora))
	return g.pronta(mat_folha, t.pronta(mat_casca))


static func arbusto(semente: int, mat: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var g := Malha.new()
	for i in 13:
		var a := i * 2.4
		var d := Vector3(cos(a), r.randf_range(0.35, 1.7), sin(a)).normalized()
		var c := r.randf_range(0.7, 1.15)
		_galho(g, Vector3(0, -0.05, 0), d, c, c * 0.65, c * 0.25, r.randf_range(-0.8, 0.8), Vector3(0, -0.5, 0), 0.85)
	return g.pronta(mat)


static func samambaia(semente: int, mat: Material) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var g := Malha.new()
	for i in 9:
		var a := TAU * i / 9.0 + r.randf_range(-0.25, 0.25)
		var fora := Vector3(cos(a), 0, sin(a))
		var lado := fora.cross(Vector3.UP)
		var comp := r.randf_range(0.6, 0.95)
		var ab := r.randf_range(0.75, 1.0)
		var antes := []
		for k in 4:
			var f := k / 3.0
			var p := fora * comp * f * ab + Vector3.UP * comp * (f * 1.05 - f * f * 0.85)
			var c := Color(1, 1, 1) * lerpf(0.5, 1.05, f)
			c.a = f * f * 0.6
			var nor := (Vector3.UP + fora * 0.4).normalized()
			var e := m_larg(f)
			var x := g.ponto(p - lado * e, nor, Vector2(0, 1.0 - f), c)
			var y := g.ponto(p + lado * e, nor, Vector2(1, 1.0 - f), c)
			if k > 0:
				g.tri(antes[0], antes[1], x)
				g.tri(antes[1], y, x)
			antes = [x, y]
	return g.pronta(mat)


static func m_larg(f: float) -> float:
	return lerpf(0.12, 0.09, f)


static func capim(mat: Material) -> ArrayMesh:
	var g := Malha.new()
	for i in 3:
		var a := PI * i / 3.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a)) * 0.42
		var fora := Vector3(-d.z, 0, d.x) * 0.2
		var base := Color(0.5, 0.5, 0.45, 0.0)
		var topo := Color(1.05, 1.05, 1.0, 0.5)
		var nor := Vector3.UP
		var q := [g.ponto(-d + fora, nor, Vector2(0, 1), base), g.ponto(d + fora, nor, Vector2(1, 1), base),
			g.ponto(d + Vector3(0, 0.42, 0) - fora, nor, Vector2(1, 0), topo), g.ponto(-d + Vector3(0, 0.42, 0) - fora, nor, Vector2(0, 0), topo)]
		g.tri(q[0], q[1], q[2])
		g.tri(q[0], q[2], q[3])
	return g.pronta(mat)
