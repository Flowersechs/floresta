class_name Caverna
extends Node3D
## Tunel escavado em um morro. O terreno nao muda: o shader recorta a boca, e o jogador
## ignora a colisao do terreno enquanto esta dentro do volume do tunel.

const L := 48             # comprimento em metros (uma amostra por metro)
const LARG := 1.9
const ALT := 2.9
const RETO := 14          # trecho reto da boca (o recorte do terreno supoe isso)
const DESCE := 0.07
const TIPOS := {
	carvao = {cor = Color(0.02, 0.02, 0.025), brilho = 0.0, rende = 3, golpes = 4},
	ferro = {cor = Color(0.4, 0.23, 0.14), brilho = 0.0, rende = 2, golpes = 5},
	ouro = {cor = Color(1.0, 0.68, 0.16), brilho = 0.05, rende = 1, golpes = 6},
}
const HORAS_VOLTA := 96.0

var terreno: Terreno
var indice := 0
var boca := Vector3.ZERO
var ang := 0.0
var pts: Array[Vector3] = []
var dirs: Array[Vector3] = []
var veios := {}            # n -> {no, tipo, vida}
static var mat_pedra: ShaderMaterial
static var mats := {}


static func largura(s: float) -> float:
	return (LARG + 3.0 * exp(-pow((s - 25.0) / 4.5, 2.0)) + 4.2 * exp(-pow((s - 41.0) / 5.0, 2.0))) * _fim(s)


static func teto(s: float) -> float:
	return (ALT + 1.3 * exp(-pow((s - 25.0) / 4.5, 2.0)) + 2.0 * exp(-pow((s - 41.0) / 5.0, 2.0))) * _fim(s)


static func _fim(s: float) -> float:
	return 1.0 if s < 42.0 else sqrt(maxf(0.0, 1.0 - pow((s - 42.0) / 6.0, 2.0)))


static func caminho(t: Terreno, b: Vector3, a0: float) -> Array[Vector3]:
	var r := FastNoiseLite.new()
	r.seed = int(b.x * 13.0 + b.z * 7.0)
	r.frequency = 0.045
	var saida: Array[Vector3] = []
	var p := b
	for s in L + 1:
		saida.append(p)
		var a := a0 + (0.0 if s < RETO else (r.get_noise_1d(s) - r.get_noise_1d(RETO)) * 2.2)
		p += Vector3(cos(a), 0, sin(a))
		p.y = b.y - DESCE * maxf(0.0, s + 1 - 2.0)
	return saida


## Procura encostas onde o tunel inteiro caiba debaixo da terra.
static func procurar(t: Terreno, semente: int, qtd: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = semente * 17 + 3
	var achados := []
	for tentativa in 9000:
		if achados.size() == qtd:
			break
		var x := r.randf_range(-170, 170)
		var z := r.randf_range(-170, 170)
		var h := t.altura(x, z)
		var n := t.normal(x, z)
		if h < 2.5 or Vector2(x, z).length() < 38.0 or n.y > 0.97:
			continue
		var perto := false
		for c in achados:
			if Vector2(c[0] - x, c[1] - z).length() < 75.0:
				perto = true
		if perto:
			continue
		var a := atan2(-n.z, -n.x)
		if _cabe(t, Vector3(x, h, z), a):
			achados.append([x, z, a])
	return achados


static func _cabe(t: Terreno, b: Vector3, a: float) -> bool:
	var d := Vector3(cos(a), 0, sin(a))
	for s in [-5.0, -3.0, -1.5]:
		var p: Vector3 = b + d * s
		var h := t.altura(p.x, p.z)
		if h > b.y + 0.15 or h < b.y - 2.6:
			return false
	var c := caminho(t, b, a)
	if c[L].y < Terreno.NIVEL_AGUA + 0.8:
		return false
	for s in range(9, L + 1):
		var lado := (c[s] - c[s - 1]).cross(Vector3.UP).normalized()
		for l in [-1.0, 0.0, 1.0]:
			var p: Vector3 = c[s] + lado * l * (largura(s) + 0.6)
			if absf(p.x) > 236 or absf(p.z) > 236 or t.altura(p.x, p.z) < p.y + teto(s) + 1.1:
				return false
	return true


func montar(t: Terreno, dados: Array, i: int) -> void:
	terreno = t
	indice = i
	ang = dados[2]
	boca = Vector3(dados[0], t.altura(dados[0], dados[1]) - 0.06, dados[1])
	pts = caminho(t, boca, ang)
	for s in L + 1:
		dirs.append((pts[mini(s + 1, L)] - pts[maxi(s - 1, 0)]).slide(Vector3.UP).normalized())
	if mat_pedra == null:
		mat_pedra = ShaderMaterial.new()
		mat_pedra.shader = load("res://shaders/caverna.gdshader")
		mat_pedra.set_shader_parameter("foto", load("res://assets/tex/caverna.jpg"))
		mat_pedra.set_shader_parameter("ruido", Terreno.textura_ruido(0.03))
	_tunel()
	_pedras_da_boca()
	_veios()


func _tunel() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = indice + 40
	ruido.frequency = 0.22
	var m := Malha.new()
	var arco := 14
	var piso := 8
	var volta := arco + piso
	var passos := []
	var s := -1.0
	while s <= L:
		passos.append(s)
		s += 0.25 if s < 10.0 else 0.8
	if passos[-1] < L:
		passos.append(float(L))   # o ultimo anel tem raio zero: fecha o fundo
	for sp in passos:
		var c := ponto(sp)
		var d := rumo(sp)
		var lado := d.cross(Vector3.UP).normalized()
		var w := largura(sp)
		var h := teto(sp)
		var bruto := smoothstep(5.0, 13.0, sp)
		for k in volta + 1:
			var p: Vector3
			var n: Vector3
			if k <= arco:
				var a := PI * k / arco
				p = lado * cos(a) * w + Vector3.UP * sin(a) * h
				n = -(lado * cos(a) + Vector3.UP * sin(a))
				p += -n * ruido.get_noise_3dv((c + p) * 1.0) * 1.5 * bruto * minf(1.0, w)
				# na boca a rocha so avanca para fora, para nao invadir o recorte do terreno
				p -= n * (0.05 + absf(ruido.get_noise_3dv((c + p) * 2.2)) * 1.3) * (1.0 - bruto)
			else:
				var f := (k - arco) / float(piso)
				p = lado * lerpf(-w, w, f)
				n = Vector3.UP
				if sp < 0.3:   # soleira rente ao terreno, sem degrau
					p.y = minf(0.0, terreno.altura(c.x + p.x, c.z + p.z) - 0.03 - c.y)
				elif k < volta:
					p.y += ruido.get_noise_3dv((c + p) * 1.6) * 0.3 * bruto
			if k == volta and sp >= 0.3:   # fecha o anel exatamente no primeiro ponto
				p = m.v[m.v.size() - volta] - c
			var dia := maxf(0.015, exp(-maxf(sp, 0.0) / 5.5))
			# g > 0.5 = acima do terreno: o shader apaga o que sobraria para fora do morro
			var q := c + p
			var fora := clampf(0.5 + (q.y - terreno.altura(q.x, q.z)) * 0.4, 0.0, 1.0) if sp < 13.0 else 0.0
			m.ponto(q, n, Vector2.ZERO, Color(dia, fora, 0))
	var faces := PackedVector3Array()
	for i in passos.size() - 1:
		for k in volta:
			if passos[i] < 0.0 and k < arco:
				continue
			var a := i * (volta + 1) + k
			for t in [[a, a + 1, a + volta + 1], [a + 1, a + volta + 2, a + volta + 1]]:
				if passos[i] < 13.0:
					var fora := true
					for q in t:
						if m.v[q].y < terreno.altura(m.v[q].x, m.v[q].z) + 0.02:
							fora = false
					if fora:
						continue
				m.tri(t[0], t[1], t[2])
				for q in t:
					faces.append(m.v[q])
	# estalactites e estalagmites nos saloes
	var r := RandomNumberGenerator.new()
	r.seed = indice * 9 + 1
	for i in 46:
		var sp := r.randf_range(16, 45)
		var w := largura(sp)
		var l := r.randf_range(-0.8, 0.8) * w
		var alto := teto(sp) * sqrt(1.0 - pow(l / w, 2.0))
		var base := ponto(sp) + rumo(sp).cross(Vector3.UP).normalized() * l
		var tam := r.randf_range(0.25, 0.9) * alto * 0.35
		var gros := tam * r.randf_range(0.1, 0.17)
		var desvio := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * 0.05
		if i % 3 == 0 and absf(l) > w * 0.5:
			m.tubo([base + Vector3(0, -0.2, 0), base + Vector3(0, tam * 0.5, 0) + desvio, base + Vector3(0, tam, 0)], [gros * 1.5, gros * 0.8, 0.01], 7, 1, 1)
		else:
			var y := Vector3(0, alto + 0.35, 0)
			m.tubo([base + y, base + y + Vector3(0, -tam * 0.6, 0) + desvio, base + y + Vector3(0, -tam - 0.35, 0)], [gros * 1.6, gros * 0.7, 0.008], 7, 1, 1)
	for i in m.cor.size():   # estalactites nascem brancas: no fundo nao ha luz do dia
		if i >= passos.size() * (volta + 1):
			m.cor[i] = Color(0.015, 0, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = m.pronta(mat_pedra, null, true)
	mi.layers = 2             # o sol nao ilumina esta camada
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var forma := ConcavePolygonShape3D.new()
	forma.backface_collision = true
	forma.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = forma
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1 | 16
	corpo.add_child(cs)
	add_child(corpo)


func ponto(s: float) -> Vector3:
	if s < 0.0:
		return pts[0] + dirs[0] * s
	var i := mini(int(s), L - 1)
	return pts[i].lerp(pts[i + 1], s - i)


func rumo(s: float) -> Vector3:
	return dirs[clampi(roundi(s), 0, L)]


func _pedras_da_boca() -> void:
	var tipos := Floresta.malhas_glb("boulder_01") + Floresta.malhas_glb("rock_moss_set_01")
	var lado := dirs[0].cross(Vector3.UP).normalized()
	# [s, lateral, escala, altura extra]
	for q in [[0.7, -3.1, 1.5, 0.0], [0.5, 3.15, 1.6, 0.0], [2.3, -3.0, 1.3, 0.5], [2.4, 3.0, 1.3, 0.5], [-1.2, 3.6, 0.7, 0.0], [-1.6, -3.7, 0.55, 0.0]]:
		var p: Vector3 = pts[0] + dirs[0] * q[0] + lado * q[1]
		p.y = terreno.altura(p.x, p.z) - 0.25 + q[3]
		var malha: Mesh = tipos[0] if absf(q[2]) > 1.0 else tipos[2]
		var mi := MeshInstance3D.new()
		mi.mesh = malha
		var corpo := StaticBody3D.new()
		corpo.collision_layer = 1
		corpo.position = p
		corpo.rotation.y = q[0] * 3.0 + q[1]
		mi.scale = Vector3.ONE * q[2]
		var cs := CollisionShape3D.new()
		var f: ConvexPolygonShape3D = malha.create_convex_shape(true, true)
		var pp := f.points
		for i in pp.size():
			pp[i] *= q[2]
		f.points = pp
		cs.shape = f
		corpo.add_child(mi)
		corpo.add_child(cs)
		add_child(corpo)


## Quao fundo o ponto esta: 0 = fora, 1 = totalmente no escuro.
func fundura(p: Vector3) -> float:
	if p.distance_squared_to(pts[L / 2]) > 1600.0:
		return 0.0
	var melhor := INF
	var i := 0
	for k in L + 1:
		var d := Vector2(pts[k].x - p.x, pts[k].z - p.z).length_squared()
		if d < melhor:
			melhor = d
			i = k
	var rel := p - pts[i]
	var s := i + rel.dot(dirs[i])
	var folga := 0.25 if s < 12.0 else 1.1
	if s < -0.5 or absf(rel.dot(dirs[i].cross(Vector3.UP))) > largura(clampf(s, 0, 42)) + folga or rel.y < -1.2 or rel.y > teto(clampf(s, 0, 42)) + folga - 0.2:
		return 0.0
	return clampf(s / 13.0, 0.01, 1.0)


func _veios() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = indice * 101 + 8
	var malhas := Floresta.malhas_glb("rock_moss_set_01")
	for n in 18:
		var s := lerpf(13.0, 45.0, (n + r.randf() * 0.7) / 18.0)
		var sorte := r.randf()
		var tipo := "carvao" if sorte < 0.6 else "ferro"
		if s > 24.0:
			tipo = "carvao" if sorte < 0.3 else "ferro"
		if s > 34.0:
			tipo = "ouro" if sorte < 0.45 else ("ferro" if sorte < 0.85 else "carvao")
		if n == 1: tipo = "ferro"
		if n == 17: tipo = "ouro"
		var lado := rumo(s).cross(Vector3.UP).normalized() * (1.0 if n % 2 else -1.0)
		var malha: Mesh = malhas[[2, 3, 4][n % 3]]
		var esc := r.randf_range(0.5, 0.75)
		var corpo := StaticBody3D.new()
		corpo.collision_layer = 1 | 2
		corpo.position = ponto(s) + lado * largura(s) * 0.78 + Vector3(0, r.randf_range(0.25, 0.75), 0)
		corpo.rotation = Vector3(r.randf() * 0.5, r.randf() * TAU, r.randf() * 0.5)
		corpo.set_meta("minerio", [self, n])
		var mi := MeshInstance3D.new()
		mi.mesh = malha
		mi.scale = Vector3.ONE * esc
		mi.layers = 2
		mi.material_override = material(tipo)
		mi.visibility_range_end = 45.0
		var cs := CollisionShape3D.new()
		var f: ConvexPolygonShape3D = malha.create_convex_shape(true, true)
		var pp := f.points
		for i in pp.size():
			pp[i] *= esc
		f.points = pp
		cs.shape = f
		corpo.add_child(mi)
		corpo.add_child(cs)
		add_child(corpo)
		veios[n] = {no = corpo, tipo = tipo, vida = TIPOS[tipo].golpes, volta = -1.0}


static func material(tipo: String) -> ShaderMaterial:
	if not mats.has(tipo):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/minerio.gdshader")
		m.set_shader_parameter("rocha", load("res://assets/tex/caverna.jpg"))
		m.set_shader_parameter("ruido", Terreno.textura_ruido(0.03))
		m.set_shader_parameter("cor", TIPOS[tipo].cor)
		m.set_shader_parameter("brilho", TIPOS[tipo].brilho)
		mats[tipo] = m
	return mats[tipo]


func esgotar(n: int, volta: float) -> void:
	veios[n].volta = volta
	veios[n].no.visible = false
	veios[n].no.collision_layer = 0


func renovar(agora: float) -> void:
	for n in veios:
		var v: Dictionary = veios[n]
		if v.volta > 0.0 and agora > v.volta:
			v.volta = -1.0
			v.vida = TIPOS[v.tipo].golpes
			v.no.visible = true
			v.no.collision_layer = 1 | 2


func salvar() -> Dictionary:
	var d := {}
	for n in veios:
		if veios[n].volta > 0.0:
			d[str(n)] = veios[n].volta
	return d
