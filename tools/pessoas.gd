extends SceneTree
## Monta os moradores a partir da malha humana e das roupas CC0 do MakeHuman e grava assets/pessoas/*.res
## Uso: godot --headless -s tools/pessoas.gd -- PASTA_makehuman/data PASTA_PACOTE [nomes]

const OSSOS := ["quadril", "coluna", "peito", "pescoco", "cabeca", "clav_e", "braco_e", "ante_e", "mao_e", "clav_d", "braco_d", "ante_d", "mao_d", "coxa_e", "perna_e", "pe_e", "coxa_d", "perna_d", "pe_d"]
const PAIS := [-1, 0, 1, 2, 3, 2, 5, 6, 7, 2, 9, 10, 11, 0, 13, 14, 0, 16, 17]
const INICIO := ["root", "spine04", "spine02", "neck01", "head", "clavicle.L", "upperarm01.L", "lowerarm01.L", "wrist.L", "clavicle.R", "upperarm01.R", "lowerarm01.R", "wrist.R", "upperleg01.L", "lowerleg01.L", "foot.L", "upperleg01.R", "lowerleg01.R", "foot.R"]
const LIGA := {"root": 0, "spine05": 0, "spine04": 1, "spine03": 1, "spine02": 2, "spine01": 2, "neck01": 3, "head": 4, "clavicle.L": 5, "upperarm01.L": 6, "lowerarm01.L": 7, "wrist.L": 8,
	"clavicle.R": 9, "upperarm01.R": 10, "lowerarm01.R": 11, "wrist.R": 12, "upperleg01.L": 13, "lowerleg01.L": 14, "foot.L": 15, "upperleg01.R": 16, "lowerleg01.R": 17, "foot.R": 18}
var base := {}
var pesos := []
var rig: Dictionary
var dados: String
var pac: String


func obj(arq: String) -> Dictionary:
	var v := PackedVector3Array()
	var t := PackedVector2Array()
	var f := []
	var grupo := "body"
	for l in FileAccess.get_file_as_string(arq).split("\n"):
		var p := l.strip_edges().split(" ", false)
		if p.is_empty():
			continue
		match p[0]:
			"v": v.append(Vector3(p[1].to_float(), p[2].to_float(), p[3].to_float()))
			"vt": t.append(Vector2(p[1].to_float(), 1.0 - p[2].to_float()))
			"g": grupo = p[1]
			"f":
				var q := []
				for i in range(1, p.size()):
					var a := p[i].split("/")
					q.append([a[0].to_int() - 1, a[1].to_int() - 1 if a.size() > 1 and a[1] != "" else -1])
				f.append([grupo, q])
	return {v = v, t = t, f = f}


func alvo(v: PackedVector3Array, nome: String, w: float) -> void:
	if w < 0.001:
		return
	var arq := dados + "/targets/macrodetails/" + nome + ".target"
	assert(FileAccess.file_exists(arq), arq)
	for l in FileAccess.get_file_as_string(arq).split("\n"):
		if l == "" or l[0] == "#":
			continue
		var p := l.split(" ", false)
		v[p[0].to_int()] += Vector3(p[1].to_float(), p[2].to_float(), p[3].to_float()) * w


func corpo(d: Dictionary) -> PackedVector3Array:
	var v: PackedVector3Array = base.v.duplicate()
	for g in [["female", d.f], ["male", 1.0 - d.f]]:
		for i in [["young", 1.0 - d.idade], ["old", d.idade]]:
			var w: float = g[1] * i[1]
			for k in 3:
				alvo(v, "%s-%s-%s" % [["caucasian", "african", "asian"][k], g[0], i[0]], w * d.raca[k])
			# musculo e peso: minimo, medio e maximo, com o medio em 0.5
			for m in _tres(d.musculo, "muscle"):
				for q in _tres(d.peso, "weight"):
					alvo(v, "universal-%s-%s-%s-%s" % [g[0], i[0], m[0], q[0]], w * m[1] * q[1])
	return v


## Cantos da boca para cima e para fora: uma expressao tranquila.
func sorrir(v: PackedVector3Array) -> void:
	for lado in ["L", "R"]:
		var c := Vector3.ZERO
		for o in ["oris03.", "oris07."]:   # labio de cima e de baixo: o canto fica entre os dois, mais para fora
			var idx: Array = rig.joints[rig.bones[o + lado].tail]
			for i in idx:
				c += v[int(i)] / idx.size() * 0.5
		var fora := signf(c.x)
		c += Vector3(fora * 0.085, 0.0, -0.07)
		for i in 13380:
			var w := exp(-(v[i] - c).length_squared() / 0.012)
			if w > 0.01:
				v[i] += Vector3(fora * 0.02, 0.06, -0.01) * w


func _tres(x: float, nome: String) -> Array:
	return [["min" + nome, maxf(0.0, 1.0 - 2.0 * x)], ["average" + nome, 1.0 - absf(2.0 * x - 1.0)], ["max" + nome, maxf(0.0, 2.0 * x - 1.0)]]


func peca(pasta: String, v: PackedVector3Array) -> Dictionary:
	var arq := ""
	for f in DirAccess.get_files_at(pac + "/" + pasta):
		if f.ends_with(".mhclo"):
			arq = pac + "/" + pasta + "/" + f
	var esc := Vector3.ONE
	var pts := PackedVector3Array()
	var ps := []
	var apaga := {}
	var modo := ""
	var nome_obj := ""
	for l in FileAccess.get_file_as_string(arq).split("\n"):
		var p := l.strip_edges().split(" ", false)
		if p.is_empty() or p[0].begins_with("#"):
			continue
		match p[0]:
			"obj_file": nome_obj = p[1]
			"x_scale": esc.x = absf(v[p[1].to_int()].x - v[p[2].to_int()].x) / p[3].to_float()
			"y_scale": esc.y = absf(v[p[1].to_int()].y - v[p[2].to_int()].y) / p[3].to_float()
			"z_scale": esc.z = absf(v[p[1].to_int()].z - v[p[2].to_int()].z) / p[3].to_float()
			"verts": modo = "verts"
			"delete_verts": modo = "apaga"
			"weights": modo = ""
			_:
				if modo == "verts" and p[0].is_valid_int():
					if p.size() == 1:
						pts.append(v[p[0].to_int()])
						ps.append(pesos[p[0].to_int()])
					else:
						var q := Vector3.ZERO
						var w := {}
						for k in 3:
							var iv := p[k].to_int()
							var pw := p[k + 3].to_float()
							q += v[iv] * pw
							for o in pesos[iv]:
								w[o] = w.get(o, 0.0) + pesos[iv][o] * pw
						pts.append(q + Vector3(p[6].to_float(), p[7].to_float(), p[8].to_float()) * esc)
						ps.append(w)
				elif modo == "apaga" and p[0].is_valid_int():
					var i := 0
					while i < p.size():
						if i + 2 < p.size() and p[i + 1] == "-":
							for k in range(p[i].to_int(), p[i + 2].to_int() + 1):
								apaga[k] = true
							i += 3
						else:
							apaga[p[i].to_int()] = true
							i += 1
	var o := obj(arq.get_base_dir() + "/" + nome_obj)
	assert(o.v.size() == pts.size(), pasta)
	return {v = pts, t = o.t, f = o.f, p = ps, apaga = apaga}


## Junta uma superficie na malha final. `desl` poe os pes no chao; a pessoa olha para -Z.
func superficie(im: ImporterMesh, nome: String, v: PackedVector3Array, t: PackedVector2Array, faces: Array, ps: Array, desl: float) -> int:
	var nor := PackedVector3Array()
	nor.resize(v.size())
	for f in faces:
		for k in range(1, f.size() - 1):
			var n: Vector3 = (v[f[k][0]] - v[f[0][0]]).cross(v[f[k + 1][0]] - v[f[0][0]])
			for q in [0, k, k + 1]:
				nor[f[q][0]] += n
	var m := Malha.new()
	var ids := {}
	var ossos := PackedInt32Array()
	var pw := PackedFloat32Array()
	for f in faces:
		var a := []
		for c in f:
			var k := Vector2i(c[0], c[1])
			if not ids.has(k):
				var p := v[c[0]]
				var n := nor[c[0]].normalized()
				ids[k] = m.ponto(Vector3(-p.x, p.y + desl, -p.z) * 0.1, Vector3(-n.x, n.y, -n.z), t[c[1]] if c[1] >= 0 else Vector2.ZERO)
				var w: Dictionary = ps[c[0]]
				var l: Array = w.keys()
				l.sort_custom(func(x, y): return w[x] > w[y])
				var total := 0.0
				for q in 4:
					total += maxf(0.0, w[l[q]]) if q < l.size() else 0.0
				for q in 4:
					ossos.append(l[q] if q < l.size() else 0)
					pw.append(maxf(0.0, w[l[q]]) / total if q < l.size() and total > 0.0 else 0.0)
			a.append(ids[k])
		for k in range(1, a.size() - 1):
			m.tri(a[0], a[k], a[k + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = m.v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_TEX_UV] = m.uv
	arr[Mesh.ARRAY_INDEX] = m.idx
	arr[Mesh.ARRAY_BONES] = ossos
	arr[Mesh.ARRAY_WEIGHTS] = pw
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, nome)
	return m.idx.size() / 3


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	dados = a[0]
	pac = a[1]
	base = obj(dados + "/3dobjs/base.obj")
	rig = JSON.parse_string(FileAccess.get_file_as_string(dados + "/rigs/default.mhskel"))
	var pj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dados + "/rigs/default_weights.mhw")).weights
	pesos.resize(base.v.size())
	for i in pesos.size():
		pesos[i] = {}
	for osso in pj:
		var o: Variant = osso
		while not LIGA.has(o):
			o = rig.bones[o].parent
		for par in pj[osso]:
			var i := int(par[0])
			pesos[i][LIGA[o]] = pesos[i].get(LIGA[o], 0.0) + par[1]
	var gente: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/pessoas.json"))
	for nome in (a[2].split(",") if a.size() > 2 else gente.keys()):
		var d: Dictionary = gente[nome]
		var v := corpo(d)
		sorrir(v)
		var im := ImporterMesh.new()
		var sapato := peca("clothes/" + d.sapato, v)
		var pe := INF
		for p in sapato.v:
			pe = minf(pe, p.y)
		var roupas := [["roupa", peca("clothes/" + d.roupa, v)], ["sapato", sapato]]
		if d.has("chapeu"):
			roupas.append(["chapeu", peca("clothes/" + d.chapeu, v)])
		roupas.append_array([["cabelo", peca("hair/" + d.cabelo, v)], ["sobrancelha", peca("eyebrows/eyebrow001", v)], ["olho", peca("eyes/low-poly", v)]])
		if d.has("chapeu"):   # o cabelo de cima fica por baixo do chapeu
			var ch: Dictionary = roupas[2][1]
			var aba := INF
			for p in ch.v:
				aba = minf(aba, p.y)
			var cb: Dictionary = roupas[3][1]
			cb.f = cb.f.filter(func(f): return f[1].all(func(c): return cb.v[c[0]].y < aba + 0.04))
		var apaga := {}
		for r in roupas:
			apaga.merge(r[1].apaga)
		var faces := []
		for f in base.f:
			if f[0] == "body" and not f[1].all(func(c): return apaga.has(c[0])):
				faces.append(f[1])
		var tris := superficie(im, "pele", v, base.t, faces, pesos, -pe)
		for r in roupas:
			tris += superficie(im, r[0], r[1].v, r[1].t, r[1].f.map(func(f): return f[1]), r[1].p, -pe)
		im.generate_lods(50.0, -1.0, [])
		var malha: ArrayMesh = im.get_mesh()
		var juntas := PackedVector3Array()
		for o in INICIO:
			var c := Vector3.ZERO
			var idx: Array = rig.joints[rig.bones[o].head]
			for i in idx:
				c += v[int(i)]
			c /= idx.size()
			juntas.append(Vector3(-c.x, c.y - pe, -c.z) * 0.1)
		var topo := 0.0
		for i in 13380:
			topo = maxf(topo, (v[i].y - pe) * 0.1)
		malha.set_meta("juntas", juntas)
		malha.set_meta("pais", PackedInt32Array(PAIS))
		malha.set_meta("ficha", d)
		var err := ResourceSaver.save(malha, "res://assets/pessoas/%s.res" % nome, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangulos, %.2f m, erro %d" % [nome, tris, topo, err])
	quit()
