class_name Bicho
extends Node3D
## Um animal: malha com esqueleto, animada por codigo (passo, corrida, pastar, alerta, queda).
## Quem decide para onde ele vai e a Fauna.

## tam = passada em metros (andando, correndo); vista/ouve = quanto percebe; vital = raio do corpo para a flecha
const ESPECIES := {
	cervo = {nome = "Cervo", passada = [1.35, 3.6], andar = 1.1, correr = 11.0, raio = 0.23, comp = [0.42, -0.5], alto = 0.95, vida = 2, rende = {carne = 5, couro = 3}, some = 230.0, pasto = [-1.05, -1.1, 1.05]},
	cerva = {nome = "Cerva", passada = [1.3, 3.4], andar = 1.1, correr = 11.0, raio = 0.22, comp = [0.42, -0.5], alto = 0.95, vida = 2, rende = {carne = 4, couro = 2}, some = 230.0, pasto = [-1.05, -1.1, 1.05]},
	javali = {nome = "Javali", passada = [0.85, 2.3], andar = 1.0, correr = 8.0, raio = 0.24, comp = [0.45, -0.45], alto = 0.58, vida = 3, rende = {carne = 5, couro = 1}, some = 170.0, pasto = [-0.35, -0.3, 0.1]},
	coelho = {nome = "Coelho", passada = [0.45, 1.5], andar = 0.9, correr = 8.5, raio = 0.1, comp = [0.08, -0.1], alto = 0.1, vida = 1, rende = {carne = 1, couro = 1}, some = 80.0, pasto = [-0.5, -0.45, 0.25]},
}
static var mat: Dictionary = {}

var especie := ""
var info: Dictionary
var esq := Skeleton3D.new()
var malha := MeshInstance3D.new()
var juntas: PackedVector3Array

# comportamento (usado pela Fauna)
var estado := "pastar"
var grupo := 0
var rumo := 0.0
var vel := 0.0
var vida := 1
var susto := 0.0
var espera := 0.0
var destino := Vector3.ZERO
var marco := Vector3.INF   # onde estava ha um segundo de fuga
var conta := 0.0
var trilha: Array[Vector3] = []   # saida achada quando fica encurralado
var sangra := 0.0
var flechas := 0
var ultimo_rastro := Vector3.INF
var lado_rastro := 1.0

# pose
var fase := 0.0
var pasto := 0.0
var alerta := 0.0
var corre := 0.0
var queda := 0.0
var t := randf() * 100.0


func montar(qual: String) -> void:
	especie = qual
	info = ESPECIES[qual]
	vida = info.vida
	var m: ArrayMesh = load("res://assets/models/bicho_%s.res" % qual)
	juntas = m.get_meta("juntas")
	var pais: PackedInt32Array = m.get_meta("pais")
	for i in juntas.size():
		esq.add_bone("o%d" % i)
	for i in juntas.size():
		if pais[i] >= 0:
			esq.set_bone_parent(i, pais[i])
		esq.set_bone_rest(i, Transform3D(Basis(), juntas[i] - (juntas[pais[i]] if pais[i] >= 0 else Vector3.ZERO)))
	esq.reset_bone_poses()
	add_child(esq)
	if not mat.has(qual):
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/pelo.gdshader")
		s.set_shader_parameter("ruido", Terreno.textura_ruido(0.04))
		s.set_shader_parameter("fio", {coelho = 4.0, javali = 0.8}.get(qual, 1.0))
		mat[qual] = s
	malha.mesh = m
	malha.material_override = mat[qual]
	malha.skin = esq.create_skin_from_rest_transforms()
	malha.visibility_range_end = info.some
	malha.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.8), Vector3(3, 3.6, 3.6)) if qual != "coelho" else AABB(Vector3(-0.5, -0.2, -0.5), Vector3(1, 1, 1))
	esq.add_child(malha)
	malha.skeleton = NodePath("..")


func morto() -> bool:
	return estado == "morto"


func _gira(o: int, x: float, y := 0.0, z := 0.0) -> void:
	esq.set_bone_pose_rotation(o, Quaternion.from_euler(Vector3(x, y, z)))


func ponta_cabeca() -> Vector3:
	return esq.global_transform * (esq.get_bone_global_pose(4) * Vector3(0, 0, -0.12 if especie != "coelho" else -0.03))


## Avanca as transicoes e aplica a pose. So e chamado para animais visiveis.
func posar(dt: float) -> void:
	t += dt
	var passada := lerpf(info.passada[0], info.passada[1], corre)
	fase = fposmod(fase + vel * dt / passada, 1.0)
	pasto = move_toward(pasto, float(estado == "pastar"), dt * 1.4)
	alerta = move_toward(alerta, float(estado == "alerta" or estado == "ameaca"), dt * 4.0)
	corre = move_toward(corre, smoothstep(info.andar * 1.6, info.correr * 0.5, vel), dt * 3.0)
	if morto():
		queda = move_toward(queda, 1.0, dt * 1.7)
	var anda := clampf(vel / info.andar, 0.0, 1.0)
	var coelho := especie == "coelho"
	var salto := 1.0 if coelho else corre   # coelho so anda aos pulos
	var vivo := 1.0 - queda
	# corpo sobe e inclina no galope
	var pulo := sin(TAU * fase)
	var alto := absf(sin(PI * fase)) * (0.045 + corre * 0.12) if coelho else maxf(0.0, pulo) * 0.13 * corre
	var pitch := cos(TAU * fase) * 0.13 * salto * anda * vivo
	esq.set_bone_pose_position(0, juntas[0] + Vector3(0, alto * anda * vivo, 0))
	_gira(0, pitch)
	var curva := (sin(TAU * fase + 0.6) * 0.16 * salto * anda) * vivo
	_gira(1, -curva - pasto * (0.1 if not coelho else 0.05))
	# pescoco: pasto abaixa, alerta ergue, passo balanca
	var bal := sin(TAU * fase * 2.0) * 0.035 * anda * (1.0 - corre)
	var fuca := sin(t * 5.0) * 0.05 * pasto * float(fmod(t, 7.0) < 5.0)
	var pp: Array = info.pasto
	var ergue := alerta * (0.16 if especie != "javali" else 0.1)
	_gira(2, (pasto * pp[0] + ergue + bal - corre * 0.32 * float(not coelho)) * vivo - queda * 0.25)
	_gira(3, (pasto * pp[1] + ergue * 0.6 + bal - corre * 0.12) * vivo - queda * 0.2)
	var olha := sin(t * 0.45) * 0.35 * (1.0 - pasto) * (1.0 - alerta) * (1.0 - anda)
	_gira(4, (pasto * (pp[2] + fuca) - ergue * 1.3 - bal * 2.0 + corre * 0.35) * vivo + queda * 0.3, olha * vivo)
	_gira(5, (0.9 * maxf(alerta, corre) if especie != "javali" else 0.5 * corre) * -1.0, 0.0, sin(t * 6.0) * 0.18 * float(fmod(t, 5.0) < 1.2) * vivo)
	# orelhas giram sozinhas
	var pisca := maxf(0.0, sin(t * 9.0)) * 0.35 * float(fmod(t, 4.3) < 0.35)
	_gira(18, 0.55 * corre * float(coelho), pisca - alerta * 0.3, 0)
	_gira(19, 0.55 * corre * float(coelho), -maxf(0.0, sin(t * 8.0)) * 0.35 * float(fmod(t + 2.0, 5.1) < 0.35) + alerta * 0.3, 0)
	# pernas: [osso, defasagem no passo, defasagem no galope, dianteira]
	for p in [[12, 0.0, 0.5, false], [6, 0.25, 0.0, true], [15, 0.5, 0.58, false], [9, 0.75, 0.1, true]]:
		var f: float = TAU * (fase + (p[2] if salto > 0.5 else p[1]))
		var amp := lerpf(0.38, 0.75, salto) * anda * vivo
		var balanco := sin(f) * amp
		var dobra := maxf(0.0, cos(f)) * lerpf(0.75, 1.15, salto) * anda * vivo   # pe no ar indo para a frente
		if p[3]:
			_gira(p[0], balanco - pasto * 0.0 + queda * 0.35)
			_gira(p[0] + 1, -dobra * 0.25 + dobra * 0.3 - queda * 0.3)
			_gira(p[0] + 2, -dobra * 1.1 - queda * 0.35)
		elif coelho:
			_gira(p[0], balanco * 0.9 + queda * -0.3)
			_gira(p[0] + 1, balanco * -0.9 + queda * 0.4)
			_gira(p[0] + 2, minf(0.0, balanco) * 1.2 - queda * 0.5)
		else:
			_gira(p[0], balanco * 0.85 + dobra * 0.25 - queda * 0.2)
			_gira(p[0] + 1, -dobra * 0.7 - queda * 0.1)
			_gira(p[0] + 2, dobra * 0.75 + queda * 0.25)
	# tomba de lado
	var q := queda * queda * (3.0 - 2.0 * queda)
	esq.rotation.z = q * PI * 0.5
	esq.position = Vector3(q * info.alto * 0.8, q * (info.raio * 0.78), 0)
