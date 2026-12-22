extends SceneTree
## Esculpe os animais e grava assets/models/bicho_*.res. Uso: godot --headless -s tools/bichos.gd
## Corpo = cones arredondados fundidos suavemente (soma de exponenciais), virado malha por "surface nets".
## Cada cone pertence a um osso; os pesos saem da distancia a cada cone. Frente = -Z; pontos em (frente, altura, lado).

const OSSOS := ["quadril", "peito", "pescoco", "nuca", "cabeca", "rabo", "fe0", "fe1", "fe2", "fd0", "fd1", "fd2", "te0", "te1", "te2", "td0", "td1", "td2", "orelha_e", "orelha_d"]
const PAIS := [-1, 0, 1, 2, 3, 0, 1, 6, 7, 1, 9, 10, 0, 12, 13, 0, 15, 16, 4, 4]


func v(a: Array) -> Vector3:
	return Vector3(a[2] if a.size() > 2 else 0.0, a[1], -a[0])


## cone: [osso, a, ra, b, rb, achatamento lateral]; `par` espelha o lado e troca o osso e/d
func cervo(macho: bool) -> Dictionary:
	var p := 1.25 if macho else 1.0
	var cones := [
		["peito", [0.30, 0.95], 0.235, [0.02, 0.93], 0.225, 1.3], ["quadril", [-0.02, 0.93], 0.215, [-0.42, 0.98], 0.2, 1.25],
		["quadril", [-0.42, 0.98], 0.2, [-0.58, 0.97], 0.155, 1.15], ["peito", [0.36, 1.05], 0.14, [0.18, 1.1], 0.1, 1.3],
		["pescoco", [0.40, 1.04], 0.165 * p, [0.60, 1.30], 0.105 * p, 1.35], ["nuca", [0.60, 1.30], 0.105 * p, [0.76, 1.56], 0.075, 1.2],
		["cabeca", [0.80, 1.61], 0.082, [0.92, 1.555], 0.066, 1.15], ["cabeca", [0.92, 1.555], 0.062, [1.12, 1.455], 0.036, 1.05],
		["cabeca", [0.86, 1.53], 0.05, [1.09, 1.43], 0.026, 1.15], ["rabo", [-0.70, 1.04], 0.035, [-0.76, 0.90], 0.022, 1.0]]
	var pares := [
		["te0", [-0.46, 0.93, 0.085], 0.155, [-0.40, 0.72, 0.115], 0.09, 1.25], ["te1", [-0.40, 0.72, 0.115], 0.08, [-0.66, 0.49, 0.105], 0.033, 1.15],
		["te2", [-0.66, 0.49, 0.105], 0.032, [-0.62, 0.14, 0.105], 0.021, 1.0], ["te2", [-0.62, 0.13, 0.105], 0.024, [-0.575, 0.03, 0.105], 0.030, 1.0],
		["fe0", [0.36, 0.95, 0.095], 0.115, [0.27, 0.71, 0.11], 0.065, 1.25], ["fe1", [0.27, 0.71, 0.11], 0.058, [0.32, 0.43, 0.10], 0.033, 1.1],
		["fe2", [0.32, 0.43, 0.10], 0.031, [0.31, 0.14, 0.10], 0.020, 1.0], ["fe2", [0.31, 0.13, 0.10], 0.023, [0.355, 0.03, 0.10], 0.029, 1.0]]
	var j := {quadril = [-0.40, 0.98], peito = [-0.02, 1.0], pescoco = [0.40, 1.04], nuca = [0.60, 1.30], cabeca = [0.78, 1.60], rabo = [-0.68, 1.06],
		te0 = [-0.48, 0.95, 0.09], te1 = [-0.40, 0.72, 0.115], te2 = [-0.66, 0.49, 0.105], fe0 = [0.36, 0.98, 0.10], fe1 = [0.27, 0.71, 0.11], fe2 = [0.32, 0.43, 0.10],
		orelha_e = [0.76, 1.67, 0.055]}
	return {nome = "cervo" if macho else "cerva", cones = cones, pares = pares, juntas = j, malha = 0.021, fusao = 0.022,
		olho = [[0.925, 1.60, 0.062], 0.017], orelha = [[0.765, 1.655, 0.055], [0.70, 1.76, 0.21], 0.045], chifre = macho, presa = [],
		pinta = func(q: Vector3, n: Vector3, osso: int) -> Color:
			var f := -q.z
			var c := Color(0.27, 0.165, 0.095)
			c = c.lerp(Color(0.19, 0.12, 0.075), smoothstep(1.02, 1.2, q.y) * (1.0 - smoothstep(0.4, 0.6, f)))
			c = c.lerp(Color(0.42, 0.32, 0.22), smoothstep(-0.3, -0.85, n.y) * smoothstep(0.62, 0.72, q.y) * float(osso < 2))
			c = c.lerp(Color(0.56, 0.45, 0.31), smoothstep(-0.60, -0.68, f) * smoothstep(0.78, 0.88, q.y) * (1.0 - smoothstep(1.08, 1.13, q.y)))
			c = c.lerp(Color(0.16, 0.11, 0.075), smoothstep(0.66, 0.5, q.y))
			if macho:
				c = c.lerp(Color(0.15, 0.10, 0.068), smoothstep(0.35, 0.5, f) * (1.0 - smoothstep(1.35, 1.6, q.y)) * 0.85)
			if osso == 4:
				c = c.lerp(Color(0.4, 0.32, 0.23), smoothstep(1.47, 1.40, q.y))
				c = c.lerp(Color(0.012, 0.01, 0.01), smoothstep(1.115, 1.135, f))
			return Color(0.012, 0.01, 0.009) if q.y < 0.052 else c}


func javali() -> Dictionary:
	var cones := [
		["peito", [0.30, 0.60], 0.265, [0.0, 0.57], 0.26, 1.35], ["quadril", [0.0, 0.57], 0.25, [-0.44, 0.58], 0.185, 1.25],
		["peito", [0.36, 0.80], 0.09, [0.02, 0.80], 0.07, 1.6], ["quadril", [0.02, 0.79], 0.07, [-0.38, 0.70], 0.06, 1.5],
		["pescoco", [0.38, 0.61], 0.225, [0.52, 0.58], 0.185, 1.25], ["nuca", [0.52, 0.58], 0.18, [0.62, 0.55], 0.145, 1.15],
		["cabeca", [0.64, 0.56], 0.13, [0.78, 0.49], 0.095, 1.15], ["cabeca", [0.78, 0.49], 0.088, [1.0, 0.385], 0.047, 1.05],
		["cabeca", [0.70, 0.46], 0.085, [0.93, 0.36], 0.036, 1.2], ["cabeca", [1.0, 0.385], 0.046, [1.018, 0.378], 0.05, 1.0],
		["rabo", [-0.60, 0.64], 0.018, [-0.655, 0.42], 0.014, 1.0]]
	var pares := [
		["te0", [-0.42, 0.52, 0.085], 0.155, [-0.33, 0.37, 0.10], 0.085, 1.25], ["te1", [-0.33, 0.37, 0.10], 0.075, [-0.50, 0.23, 0.095], 0.04, 1.1],
		["te2", [-0.50, 0.23, 0.095], 0.037, [-0.475, 0.09, 0.095], 0.027, 1.0], ["te2", [-0.475, 0.09, 0.095], 0.029, [-0.44, 0.028, 0.095], 0.031, 1.0],
		["fe0", [0.29, 0.52, 0.10], 0.14, [0.22, 0.36, 0.11], 0.075, 1.25], ["fe1", [0.22, 0.36, 0.11], 0.065, [0.26, 0.21, 0.10], 0.041, 1.1],
		["fe2", [0.26, 0.21, 0.10], 0.038, [0.255, 0.085, 0.10], 0.027, 1.0], ["fe2", [0.255, 0.085, 0.10], 0.029, [0.29, 0.028, 0.10], 0.032, 1.0]]
	var j := {quadril = [-0.40, 0.58], peito = [0.0, 0.6], pescoco = [0.36, 0.62], nuca = [0.52, 0.58], cabeca = [0.64, 0.55], rabo = [-0.60, 0.65],
		te0 = [-0.44, 0.55, 0.09], te1 = [-0.33, 0.37, 0.10], te2 = [-0.50, 0.23, 0.095], fe0 = [0.30, 0.55, 0.10], fe1 = [0.22, 0.36, 0.11], fe2 = [0.26, 0.21, 0.10],
		orelha_e = [0.62, 0.66, 0.08]}
	return {nome = "javali", cones = cones, pares = pares, juntas = j, malha = 0.02, fusao = 0.022,
		olho = [[0.785, 0.55, 0.074], 0.012], orelha = [[0.625, 0.655, 0.07], [0.57, 0.79, 0.135], 0.05], chifre = false, presa = [[0.92, 0.37, 0.04], [0.925, 0.435, 0.068]],
		pinta = func(q: Vector3, n: Vector3, osso: int) -> Color:
			var f := -q.z
			var c := Color(0.19, 0.155, 0.125)
			c = c.lerp(Color(0.095, 0.075, 0.06), smoothstep(0.70, 0.84, q.y))
			c = c.lerp(Color(0.27, 0.23, 0.185), smoothstep(0.45, 0.7, f) * smoothstep(0.2, 0.7, absf(n.x)) * 0.8)
			c = c.lerp(Color(0.055, 0.045, 0.039), smoothstep(0.34, 0.2, q.y) * float(osso >= 6 and osso < 18))
			if osso == 4:
				c = c.lerp(Color(0.12, 0.085, 0.075), smoothstep(0.98, 1.01, f))
			return c}


func coelho() -> Dictionary:
	var cones := [
		["quadril", [-0.095, 0.098], 0.078, [-0.02, 0.108], 0.074, 1.15], ["peito", [0.0, 0.105], 0.07, [0.085, 0.10], 0.054, 1.15],
		["pescoco", [0.085, 0.11], 0.05, [0.115, 0.13], 0.044, 1.1], ["nuca", [0.115, 0.13], 0.042, [0.14, 0.155], 0.036, 1.1],
		["cabeca", [0.15, 0.17], 0.038, [0.18, 0.163], 0.031, 1.05], ["cabeca", [0.18, 0.163], 0.029, [0.213, 0.148], 0.018, 1.0],
		["cabeca", [0.165, 0.15], 0.027, [0.195, 0.142], 0.017, 0.9], ["rabo", [-0.175, 0.105], 0.018, [-0.188, 0.12], 0.02, 1.0]]
	var pares := [
		["te0", [-0.095, 0.085, 0.042], 0.056, [-0.035, 0.055, 0.055], 0.03, 1.15], ["te1", [-0.035, 0.05, 0.055], 0.022, [-0.125, 0.022, 0.055], 0.013, 1.0],
		["te2", [-0.125, 0.017, 0.055], 0.013, [-0.02, 0.011, 0.058], 0.0115, 0.9],
		["fe0", [0.085, 0.085, 0.025], 0.03, [0.07, 0.055, 0.031], 0.017, 1.1], ["fe1", [0.07, 0.055, 0.031], 0.015, [0.092, 0.025, 0.029], 0.0105, 1.0],
		["fe2", [0.092, 0.022, 0.029], 0.0105, [0.115, 0.010, 0.029], 0.0105, 1.0]]
	var j := {quadril = [-0.09, 0.10], peito = [0.0, 0.11], pescoco = [0.085, 0.11], nuca = [0.115, 0.13], cabeca = [0.14, 0.16], rabo = [-0.165, 0.105],
		te0 = [-0.10, 0.085, 0.045], te1 = [-0.035, 0.052, 0.055], te2 = [-0.125, 0.02, 0.055], fe0 = [0.085, 0.09, 0.025], fe1 = [0.07, 0.055, 0.031], fe2 = [0.092, 0.024, 0.029],
		orelha_e = [0.14, 0.198, 0.014]}
	return {nome = "coelho", cones = cones, pares = pares, juntas = j, malha = 0.0068, fusao = 0.0062,
		olho = [[0.176, 0.176, 0.0285], 0.0066], orelha = [[0.142, 0.196, 0.014], [0.108, 0.285, 0.03], 0.0165], chifre = false, presa = [],
		pinta = func(q: Vector3, n: Vector3, osso: int) -> Color:
			var c := Color(0.27, 0.205, 0.14)
			c = c.lerp(Color(0.17, 0.128, 0.09), smoothstep(0.13, 0.18, q.y) * float(osso < 2))
			c = c.lerp(Color(0.28, 0.2, 0.13), smoothstep(0.08, 0.11, -q.z) * float(osso == 2 or osso == 3))
			c = c.lerp(Color(0.45, 0.4, 0.33), smoothstep(-0.35, -0.8, n.y))
			if osso == 5:
				c = Color(0.62, 0.58, 0.52)
			if osso == 4:
				c = c.lerp(Color(0.07, 0.035, 0.03), smoothstep(0.226, 0.231, -q.z))
			return c}


func dist(p: Vector3, a: Vector3, ra: float, b: Vector3, rb: float) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) - lerpf(ra, rb, t)


func esculpir(d: Dictionary) -> void:
	var cones := []
	for c in d.cones:
		cones.append([OSSOS.find(c[0]), v(c[1]), c[2], v(c[3]), c[4], c[5]])
	for c in d.pares:
		var o := OSSOS.find(c[0])
		for lado in [-1.0, 1.0]:   # esquerda = -X
			var m := Vector3(lado, 1, 1)
			cones.append([o + (3 if lado > 0 else 0), v(c[1]) * m, c[2], v(c[3]) * m, c[4], c[5]])
	var h: float = d.malha
	var k: float = 1.0 / d.fusao
	var cx := AABB(cones[0][1], Vector3.ZERO)
	for c in cones:
		cx = cx.expand(c[1] + Vector3.ONE * c[2]).expand(c[1] - Vector3.ONE * c[2]).expand(c[3] + Vector3.ONE * c[4]).expand(c[3] - Vector3.ONE * c[4])
	cx = cx.grow(h * 4)
	# x comeca simetrico em volta de zero
	var nx := int(cx.size.x / h / 2) * 2 + 2
	var ny := int(cx.size.y / h) + 1
	var nz := int(cx.size.z / h) + 1
	var orig := Vector3(-(nx - 1) * 0.5 * h, cx.position.y, cx.position.z)
	var soma := PackedFloat32Array()
	soma.resize(nx * ny * nz)
	for c in cones:
		var r: float = maxf(c[2], c[4]) + d.fusao * 6.0
		var b := AABB(c[1], Vector3.ZERO).expand(c[3]).grow(r)
		var i0 := ((b.position - orig) / h).floor()
		var i1 := ((b.end - orig) / h).ceil()
		var esc := Vector3(c[5], 1, 1)
		var a: Vector3 = c[1]
		var e: Vector3 = c[3]
		for z in range(maxi(0, int(i0.z)), mini(nz, int(i1.z))):
			for y in range(maxi(0, int(i0.y)), mini(ny, int(i1.y))):
				for x in range(maxi(0, int(i0.x)), mini(nx, int(i1.x))):
					var p := orig + Vector3(x, y, z) * h
					var mx := lerpf(a.x, e.x, 0.5)
					p.x = mx + (p.x - mx) * esc.x
					soma[(z * ny + y) * nx + x] += exp(-k * dist(p, a, c[2], e, c[4]))
	# superficie em soma = 1; interpola no logaritmo (distancia)
	var val := func(i: int) -> float: return -log(maxf(soma[i], 1e-9)) / k
	var campo := PackedFloat32Array()
	campo.resize(soma.size())
	for i in soma.size():
		campo[i] = val.call(i)
	var ids := {}
	var m := Malha.new()
	var pesos := []
	var passo := [1, nx, nx * ny]
	for z in nz - 1:
		for y in ny - 1:
			for x in nx - 1:
				var base := (z * ny + y) * nx + x
				var n := 0
				for q in 8:
					if campo[base + (q & 1) + ((q >> 1) & 1) * nx + (q >> 2) * nx * ny] < 0.0:
						n += 1
				if n == 0 or n == 8:
					continue
				var s := Vector3.ZERO
				var cont := 0
				for eixo in 3:
					for q in 4:
						var o1 := (eixo + 1) % 3
						var o2 := (eixo + 2) % 3
						var ca := Vector3.ZERO
						ca[o1] = q & 1
						ca[o2] = q >> 1
						var ia: int = base + (q & 1) * passo[o1] + (q >> 1) * passo[o2]
						var va := campo[ia]
						var vb := campo[ia + passo[eixo]]
						if (va < 0.0) != (vb < 0.0):
							ca[eixo] = va / (va - vb)
							s += ca
							cont += 1
				var p := orig + (Vector3(x, y, z) + s / cont) * h
				var g := Vector3(campo[base + 1] - campo[base], campo[base + nx] - campo[base], campo[base + nx * ny] - campo[base]).normalized()
				ids[base] = m.v.size()
				# pesos pela proximidade de cada cone
				var w := {}
				for c in cones:
					var pp := p
					var mx := lerpf(c[1].x, c[3].x, 0.5)
					pp.x = mx + (p.x - mx) * c[5]
					var pw := exp(-maxf(0.0, dist(pp, c[1], c[2], c[3], c[4])) / (h * 1.1))
					w[c[0]] = maxf(w.get(c[0], 0.0), pw)
				m.ponto(p, g, Vector2.ZERO, Color.WHITE)
				pesos.append(w)
	for z in range(1, nz - 1):
		for y in range(1, ny - 1):
			for x in range(1, nx - 1):
				var i := (z * ny + y) * nx + x
				for eixo in 3:
					if (campo[i] < 0.0) == (campo[i + passo[eixo]] < 0.0):
						continue
					var o1: int = passo[(eixo + 1) % 3]
					var o2: int = passo[(eixo + 2) % 3]
					var a: int = ids[i]
					var b: int = ids[i - o1]
					var c: int = ids[i - o1 - o2]
					var e: int = ids[i - o2]
					m.tri(a, b, c)
					m.tri(a, c, e)
	# normais suaves a partir das faces
	var nor := PackedVector3Array()
	nor.resize(m.v.size())
	for t in range(0, m.idx.size(), 3):
		var f := (m.v[m.idx[t + 2]] - m.v[m.idx[t]]).cross(m.v[m.idx[t + 1]] - m.v[m.idx[t]])
		for q in 3:
			nor[m.idx[t + q]] += f
	for i in nor.size():
		m.n[i] = nor[i].normalized()
		var w: Dictionary = pesos[i]
		var dono: int = w.keys().reduce(func(a, b): return a if w[a] >= w[b] else b)
		var cor: Color = d.pinta.call(m.v[i], m.n[i], dono)
		cor.a = 0.5 if dono >= 6 and dono < 18 else 0.0   # pelo desce nas pernas, corre para tras no corpo
		m.cor[i] = cor
	var corpo_v := m.v.size()
	_detalhes(d, m, pesos)
	_gravar(d, m, pesos, corpo_v)


func _detalhes(d: Dictionary, m: Malha, pesos: Array) -> void:
	var marcar := func(osso: String):
		while pesos.size() < m.v.size():
			pesos.append({OSSOS.find(osso): 1.0})
	for lado in [-1.0, 1.0]:
		var esp := Vector3(lado, 1, 1)
		# olho
		var c := v(d.olho[0]) * esp
		var r: float = d.olho[1]
		var ini := m.v.size()
		for i in 7:
			for j in 11:
				var n := Vector3(sin(PI * i / 6) * cos(TAU * j / 10), cos(PI * i / 6), sin(PI * i / 6) * sin(TAU * j / 10))
				m.ponto(c + n * r, n, Vector2.ZERO, Color(0.012, 0.007, 0.005, 1.0))
		for i in 6:
			for j in 10:
				var a := ini + i * 11 + j
				m.tri(a, a + 1, a + 11)
				m.tri(a + 1, a + 12, a + 11)
		marcar.call("cabeca")
		# orelha: folha em concha, dois lados
		var b0 := v(d.orelha[0]) * esp
		var b1 := v(d.orelha[1]) * esp
		var larg: float = d.orelha[2]
		var eixo := b1 - b0
		var frente := (Vector3(lado * 0.55, 0.1, -1.0)).normalized()
		var tr := eixo.cross(frente).normalized()
		frente = tr.cross(eixo).normalized()
		if frente.z > 0:
			frente = -frente
		for face in [1.0, -1.0]:
			ini = m.v.size()
			for i in 8:
				var t := i / 7.0
				var w: float = larg * pow(sin(PI * clampf(t * 0.86 + 0.14, 0, 1)), 0.7)
				for j in 7:
					var s := j / 3.0 - 1.0
					var p: Vector3 = b0 + eixo * t + tr * s * w + frente * (s * s - 0.75) * w * 0.62 - frente * face * larg * -0.05
					var n: Vector3 = (frente * face - tr * s * 0.9 * face).normalized()
					var pele: Color = d.pinta.call(b0 - Vector3(0, 0, 0), Vector3.UP, 4)
					var cor := (pele * 1.25).lerp(Color(0.32, 0.22, 0.17), 0.65 * (1.0 - absf(s))) if face > 0 else pele * lerpf(1.0, 0.55, t)
					cor.a = 0.5
					m.ponto(p, n, Vector2.ZERO, cor)
			for i in 7:
				for j in 6:
					var a := ini + i * 7 + j
					m.tri(a, a + 1, a + 7)
					m.tri(a + 1, a + 8, a + 7)
		marcar.call("orelha_e" if lado < 0 else "orelha_d")
		if d.presa:
			ini = m.v.size()
			m.tubo([v(d.presa[0]) * esp, (v(d.presa[0]) * esp).lerp(v(d.presa[1]) * esp, 0.5) + Vector3(lado * 0.012, 0, 0), v(d.presa[1]) * esp], [0.011, 0.008, 0.002], 7, 1, 1)
			for i in range(ini, m.v.size()):
				m.cor[i] = Color(0.52, 0.45, 0.32, 0.9)
			marcar.call("cabeca")
		if d.chifre:
			ini = m.v.size()
			var g := func(pts: Array, raios: Array):
				m.tubo(pts.map(func(q): return v(q) * esp), raios, 7, 1, 1)
			g.call([[0.80, 1.67, 0.04], [0.74, 1.77, 0.09], [0.62, 1.92, 0.22], [0.58, 2.10, 0.33], [0.66, 2.30, 0.37], [0.76, 2.46, 0.33]], [0.026, 0.023, 0.021, 0.019, 0.015, 0.004])
			g.call([[0.78, 1.70, 0.05], [0.90, 1.73, 0.11], [1.01, 1.83, 0.15]], [0.017, 0.013, 0.003])
			g.call([[0.70, 1.82, 0.13], [0.82, 1.88, 0.20], [0.90, 1.99, 0.23]], [0.014, 0.011, 0.003])
			g.call([[0.585, 2.07, 0.31], [0.72, 2.12, 0.39], [0.82, 2.23, 0.42]], [0.015, 0.012, 0.003])
			g.call([[0.65, 2.28, 0.37], [0.60, 2.40, 0.44], [0.60, 2.50, 0.47]], [0.013, 0.009, 0.003])
			for i in range(ini, m.v.size()):
				var cl := smoothstep(1.7, 2.45, m.v[i].y)
				m.cor[i] = Color(0.17, 0.12, 0.08).lerp(Color(0.42, 0.33, 0.22), cl * cl)
				m.cor[i].a = 0.5
			marcar.call("cabeca")


func _gravar(d: Dictionary, m: Malha, pesos: Array, corpo_v: int) -> void:
	var ossos := PackedInt32Array()
	var ps := PackedFloat32Array()
	var rep := PackedFloat32Array()
	for i in m.v.size():
		var l: Array = pesos[i].keys()
		l.sort_custom(func(a, b): return pesos[i][a] > pesos[i][b])
		var total := 0.0
		for q in 4:
			total += pesos[i][l[q]] if q < l.size() else 0.0
		for q in 4:
			ossos.append(l[q] if q < l.size() else 0)
			ps.append(pesos[i][l[q]] / total if q < l.size() else 0.0)
		rep.append_array([m.v[i].x, m.v[i].y, m.v[i].z])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = m.v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_COLOR] = m.cor
	arr[Mesh.ARRAY_INDEX] = m.idx
	arr[Mesh.ARRAY_BONES] = ossos
	arr[Mesh.ARRAY_WEIGHTS] = ps
	arr[Mesh.ARRAY_CUSTOM0] = rep   # posicao em repouso: o pelo nao escorrega quando o bicho anda
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "pelo", Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	im.generate_lods(60.0, -1.0, [])
	var malha: ArrayMesh = im.get_mesh()
	var juntas := PackedVector3Array()
	for o in OSSOS:
		var base: String = o
		var lado := 1.0
		if o in ["fd0", "fd1", "fd2", "td0", "td1", "td2"]:
			base = o[0] + "e" + o[2]
		elif o == "orelha_d":
			base = "orelha_e"
		if o != base or not d.juntas.has(base):
			lado = 1.0
		elif d.juntas[base].size() > 2:
			lado = -1.0
		juntas.append(v(d.juntas[base]) * Vector3(lado, 1, 1))
	malha.set_meta("juntas", juntas)
	malha.set_meta("pais", PackedInt32Array(PAIS))
	var err := ResourceSaver.save(malha, "res://assets/models/bicho_%s.res" % d.nome, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d vertices (%d do corpo), %d triangulos, %d niveis, erro %d" % [d.nome, m.v.size(), corpo_v, m.idx.size() / 3, im.get_surface_lod_count(0), err])


func _initialize() -> void:
	for d in [cervo(true), cervo(false), javali(), coelho()]:
		esculpir(d)
	quit()
