class_name Malha
## Montador de malhas: garante a orientacao das faces a partir da normal pedida.

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var cor := PackedColorArray()
var idx := PackedInt32Array()


func ponto(p: Vector3, nor: Vector3, t: Vector2, c := Color.WHITE) -> int:
	v.append(p); n.append(nor); uv.append(t); cor.append(c)
	return v.size() - 1


func tri(a: int, b: int, c: int) -> void:
	# no Godot a frente e horaria: o produto vetorial aponta para tras
	if (v[b] - v[a]).cross(v[c] - v[a]).dot(n[a] + n[b] + n[c]) > 0.0:
		idx.append_array([a, c, b])
	else:
		idx.append_array([a, b, c])


func quad(p: Array, nor: Vector3, t: Array, c := Color.WHITE) -> void:
	var i: Array[int] = []
	for k in 4:
		i.append(ponto(p[k], nor, t[k], c))
	tri(i[0], i[1], i[2])
	tri(i[0], i[2], i[3])


## Tubo afunilado seguindo `pts`; tampas opcionais.
func tubo(pts: Array, raios: Array, lados: int, rep_u: float, rep_v: float, tampas := false) -> void:
	var base := v.size()
	var comp := 0.0
	for k in pts.size():
		var d: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		if k > 0:
			comp += pts[k].distance_to(pts[k - 1])
		for l in lados + 1:
			var a := TAU * l / lados
			var r := x * cos(a) + y * sin(a)
			ponto(pts[k] + r * raios[k], r, Vector2(rep_u * l / lados, comp * rep_v))
	for k in pts.size() - 1:
		for l in lados:
			var a := base + k * (lados + 1) + l
			var b := a + lados + 1
			tri(a, a + 1, b)
			tri(a + 1, b + 1, b)
	if tampas:
		for ponta: int in [0, pts.size() - 1]:
			var d: Vector3 = (pts[ponta] - pts[1 if ponta == 0 else ponta - 1]).normalized()
			var ini := base + ponta * (lados + 1)
			var c := ponto(pts[ponta], d, Vector2(0.5, 0.5), Color(1.5, 1.35, 1.1))
			var anel: Array[int] = []
			for l in lados + 1:
				anel.append(ponto(v[ini + l], d, Vector2(0.5 + 0.1 * cos(TAU * l / lados), 0.5 + 0.1 * sin(TAU * l / lados)), Color(1.3, 1.15, 0.95)))
			for l in lados:
				tri(c, anel[l], anel[l + 1])


func caixa(tam: Vector3, xf: Transform3D, escala_uv := 1.0, c := Color.WHITE) -> void:
	var h := tam * 0.5
	for eixo in 3:
		for s in [-1.0, 1.0]:
			var nor := Vector3.ZERO
			nor[eixo] = s
			# a textura corre no sentido do lado mais comprido
			var a := (eixo + 1) % 3
			var b := (eixo + 2) % 3
			if tam[a] > tam[b]:
				var troca := a; a = b; b = troca
			var pts := []
			var ts := []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := nor * h
				p[a] = q[0] * h[a]
				p[b] = q[1] * h[b]
				pts.append(xf * p)
				ts.append(Vector2(p[a] + xf.origin[a], p[b] + xf.origin[b]) * escala_uv)
			quad(pts, (xf.basis * nor).normalized(), ts, c)


func pronta(mat: Material, em: ArrayMesh = null, alisar := false) -> ArrayMesh:
	var m := em if em else ArrayMesh.new()
	var st := SurfaceTool.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = cor
	arr[Mesh.ARRAY_INDEX] = idx
	st.create_from_arrays(arr)
	if alisar:
		st.generate_normals()
	st.generate_tangents()
	st.set_material(mat)
	return st.commit(m)
