class_name Clima
extends Node3D
## Chuva e neve. A previsao de cada dia sai da semente do mundo, entao nada precisa ser salvo.
## As gotas param em telhados e pedras: uma grade de alturas em volta do jogador e refeita aos poucos.

const CHANCE := [0.5, 0.3, 0.5, 0.65]
const GRADE := 32
const CELA := 0.75
const CAIXA := Vector3(18, 12, 18)

var ciclo: Ciclo
var som: Som
var jogador: Node3D
var semente := 0
var ligado := true
var seco := 0              # dia sem chuva (festa)
var chuva := 0.0           # 0..1 agora
var nublado := 0.0         # as nuvens chegam antes e saem depois
var molhado := 0.0
var clarao := 0.0
var gotas := MeshInstance3D.new()
var respingos := MeshInstance3D.new()
var alturas := PackedFloat32Array()
var foto: ImageTexture
var _i := 0
var _raio := 8.0
var _trovao := -1.0


## [[inicio, fim, forca]] em horas totais.
func do_dia(dia: int) -> Array:
	if not ligado or dia < 3 or dia == seco:
		return []
	var r := RandomNumberGenerator.new()
	r.seed = semente * 1000003 + dia * 7919
	r.randf()
	var est := ((dia - 1) / Ciclo.DIAS_ESTACAO) % 4
	if r.randf() > CHANCE[est]:
		return []
	var ini := r.randf_range(3.0, 17.0)
	return [[dia * 24.0 + ini, dia * 24.0 + ini + r.randf_range(2.5, 6.5), r.randf_range(0.45, 1.0)]]


func previsao(dia: int) -> String:
	var l := do_dia(dia)
	if l.is_empty():
		return "tempo firme"
	var h: float = l[0][0] - dia * 24.0
	var quando := "de madrugada" if h < 6.0 else ("de manhã" if h < 12.0 else "à tarde")
	return ("neve " if ((dia - 1) / Ciclo.DIAS_ESTACAO) % 4 == 3 else ("chuva forte " if l[0][2] > 0.8 else "chuva ")) + quando


func medir(total: float) -> void:
	chuva = 0.0
	nublado = 0.0
	molhado = 0.0
	var dia := int(total / 24.0)
	for d in [dia - 1, dia, dia + 1]:
		for j in do_dia(d):
			chuva = maxf(chuva, j[2] * smoothstep(j[0], j[0] + 0.5, total) * (1.0 - smoothstep(j[1] - 0.5, j[1], total)))
			nublado = maxf(nublado, smoothstep(j[0] - 1.4, j[0] + 0.2, total) * (1.0 - smoothstep(j[1] - 0.2, j[1] + 1.6, total)))
			molhado = maxf(molhado, smoothstep(j[0], j[0] + 0.8, total) * (1.0 - smoothstep(j[1], j[1] + 4.0, total)))


func _ready() -> void:
	alturas.resize(GRADE * GRADE)
	alturas.fill(-100.0)
	foto = ImageTexture.create_from_image(Image.create_from_data(GRADE, GRADE, false, Image.FORMAT_RF, alturas.to_byte_array()))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for par in [[gotas, 2600, "res://shaders/chuva.gdshader"], [respingos, 420, "res://shaders/respingo.gdshader"]]:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var c := PackedColorArray()
		var idx := PackedInt32Array()
		for i in par[1]:
			var b := v.size()
			var cor := Color(r.randf(), r.randf(), r.randf(), r.randf())
			for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
				v.append(Vector3(q.x, q.y, 0))
				uv.append(q)
				c.append(cor)
			idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mat := ShaderMaterial.new()
		mat.shader = load(par[2])
		mat.set_shader_parameter("alturas", foto)
		mat.set_shader_parameter("caixa", CAIXA)
		mat.set_shader_parameter("lado", GRADE * CELA)
		m.surface_set_material(0, mat)
		var no: MeshInstance3D = par[0]
		no.mesh = m
		no.custom_aabb = AABB(Vector3(-600, -200, -600), Vector3(1200, 500, 1200))
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.visible = false
		add_child(no)


func _process(dt: float) -> void:
	medir(ciclo.total())
	ciclo.nublado = nublado
	RenderingServer.global_shader_parameter_set("molhado", molhado * (1.0 if ciclo.estacao() != 3 else 0.0))
	var fora: float = chuva * (1.0 - float(jogador.fundura))
	var neva := ciclo.estacao() == 3
	gotas.visible = fora > 0.02
	respingos.visible = gotas.visible and not neva
	if gotas.visible:
		var luz := clampf(ciclo.amb.ambient_light_energy * 0.55 + ciclo.sol.light_energy * 0.2, 0.12, 0.9)
		var m: ShaderMaterial = gotas.mesh.surface_get_material(0)
		m.set_shader_parameter("forca", fora)
		m.set_shader_parameter("neva", 1.0 if neva else 0.0)
		m.set_shader_parameter("luz", luz)
		m = respingos.mesh.surface_get_material(0)
		m.set_shader_parameter("forca", fora)
		m.set_shader_parameter("luz", luz)
	# tempestade: clarao suave e trovao atrasado
	clarao = move_toward(clarao, 0.0, dt * 3.0)
	ciclo.clarao = clarao
	if fora > 0.72 and not neva and jogador.ativo:
		_raio -= dt
		if _raio < 0.0:
			_raio = randf_range(14.0, 45.0)
			clarao = randf_range(0.5, 1.0)
			_trovao = randf_range(0.8, 4.0)
	if _trovao > 0.0:
		_trovao -= dt
		if _trovao <= 0.0:
			som.tocar("trovao", -9.0 - 12.0 * jogador.fundura, 0.95)


## Refaz a grade de telhados: 48 colunas por passo, a volta toda em um terco de segundo.
func _physics_process(_dt: float) -> void:
	if not gotas.visible:
		return
	var esp := get_world_3d().direct_space_state
	var p: Vector3 = jogador.position
	var base := Vector2i(floori(p.x / CELA) - GRADE / 2, floori(p.z / CELA) - GRADE / 2)
	for k in 48:
		_i = (_i + 1) % (GRADE * GRADE)
		var c := base + Vector2i(_i % GRADE, _i / GRADE)
		var x := (c.x + 0.5) * CELA
		var z := (c.y + 0.5) * CELA
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, p.y + 14.0, z), Vector3(x, p.y - 12.0, z), 1)
		var h := esp.intersect_ray(q)
		alturas[posmod(c.y, GRADE) * GRADE + posmod(c.x, GRADE)] = h.position.y if h else -100.0
	foto.update(Image.create_from_data(GRADE, GRADE, false, Image.FORMAT_RF, alturas.to_byte_array()))


## O jogador esta debaixo de telhado?
func abrigado() -> bool:
	var p: Vector3 = jogador.position
	return alturas[posmod(floori(p.z / CELA), GRADE) * GRADE + posmod(floori(p.x / CELA), GRADE)] > p.y + 1.9
