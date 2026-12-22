class_name Ciclo
extends Node3D
## Sol, ceu, neblina e hora do dia. Cores tiradas de fotos de floresta em cada horario.

const DURACAO := 24.0 * 60.0   # segundos reais por dia de jogo

# hora: [topo do ceu, horizonte, cor do sol, energia do sol, ambiente, energia ambiente]
const TABELA := [
	[0.0, Color("060a14"), Color("0c1420"), Color("8fa6cf"), 0.10, Color("31415c"), 0.32],
	[5.0, Color("0d1626"), Color("2b3444"), Color("8fa6cf"), 0.10, Color("3c4b63"), 0.36],
	[6.3, Color("48648c"), Color("e0a97c"), Color("ff9d5c"), 0.75, Color("8b8fa0"), 0.50],
	[8.0, Color("4b7bb5"), Color("d9d5c4"), Color("ffd9a6"), 1.45, Color("a3b3bd"), 0.55],
	[12.0, Color("3d73b8"), Color("c3d6e2"), Color("fff1d9"), 1.75, Color("b0c2cc"), 0.60],
	[16.0, Color("4478b4"), Color("d8d6c6"), Color("ffe0ad"), 1.55, Color("a9b6ba"), 0.56],
	[18.0, Color("46587f"), Color("eba066"), Color("ff9148"), 0.85, Color("8f8898"), 0.48],
	[19.3, Color("16203a"), Color("4c4456"), Color("8fa6cf"), 0.10, Color("48506a"), 0.38],
	[24.0, Color("060a14"), Color("0c1420"), Color("8fa6cf"), 0.10, Color("31415c"), 0.32],
]

var hora := 8.5
var dia := 1
var mostra := -1.0   # hora so da vitrine do menu; -1 = a hora do jogo
var nublado := 0.0
var clarao := 0.0
var fundura := 0.0   # 0 = ao ar livre, 1 = dentro da caverna
var sol := DirectionalLight3D.new()
var amb := Environment.new()
var ceu := ShaderMaterial.new()
var mat_agua: ShaderMaterial


func _ready() -> void:
	ceu.shader = load("res://shaders/ceu.gdshader")
	ceu.set_shader_parameter("nuvens", Terreno.textura_ruido(0.012))
	var s := Sky.new()
	s.sky_material = ceu
	s.radiance_size = Sky.RADIANCE_SIZE_32
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	amb.background_mode = Environment.BG_SKY
	amb.sky = s
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	amb.tonemap_mode = Environment.TONE_MAPPER_AGX
	amb.tonemap_exposure = 1.18
	amb.tonemap_white = 6.0
	amb.fog_enabled = true
	amb.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	amb.fog_sky_affect = 0.0
	amb.fog_sun_scatter = 0.25
	amb.adjustment_enabled = true
	amb.adjustment_saturation = 1.16
	amb.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = amb
	add_child(we)
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 55.0
	sol.directional_shadow_split_1 = 0.25
	sol.directional_shadow_fade_start = 0.75
	sol.shadow_normal_bias = 1.5
	sol.light_cull_mask = 0xFFFFF & ~(2 | 8)   # cavernas ficam na camada 2
	add_child(sol)
	aplicar()


func avancar(dt: float) -> void:
	hora += dt * 24.0 / DURACAO
	if hora >= 24.0:
		hora -= 24.0
		dia += 1
	aplicar()


const DIAS_ESTACAO := 5


func total() -> float:
	return dia * 24.0 + hora


func estacao() -> int:
	return ((dia - 1) / DIAS_ESTACAO) % 4


func noite() -> bool:
	return hora < 5.8 or hora > 18.8


func aplicar() -> void:
	var h := hora if mostra < 0.0 else mostra
	var i := 0
	while TABELA[i + 1][0] < h:
		i += 1
	var a: Array = TABELA[i]
	var b: Array = TABELA[i + 1]
	var f := smoothstep(0.0, 1.0, (h - a[0]) / (b[0] - a[0]))
	var topo: Color = a[1].lerp(b[1], f)
	var hor: Color = a[2].lerp(b[2], f)
	var cinza := hor.lerp(topo, 0.3).get_luminance()
	var nuvem := Color(cinza * 0.7, cinza * 0.74, cinza * 0.8)
	var csol: Color = a[3].lerp(b[3], f)
	# o sol nasce as 6 e se poe as 18:40, inclinado como em latitude media
	var ang := (h - 6.0) / 12.6 * PI
	var d := Vector3(cos(ang), sin(ang) * 0.9, 0.42).normalized()
	var esc := 1.0 - smoothstep(-0.12, 0.08, d.y)
	var de_luz := d if d.y > 0.02 else Vector3(-d.x, maxf(-d.y, 0.25), d.z).normalized()
	# perto do horizonte a luz troca de sol para lua: apaga na passagem
	var passagem := smoothstep(0.0, 0.12, absf(d.y - 0.02))
	sol.basis = Basis.looking_at(-de_luz, Vector3.UP)
	sol.light_color = csol
	var e := fposmod((dia - 1 + hora / 24.0) / DIAS_ESTACAO, 4.0)
	RenderingServer.global_shader_parameter_set("outono", smoothstep(1.9, 2.2, e) * (1.0 - smoothstep(3.0, 3.25, e)))
	RenderingServer.global_shader_parameter_set("neve", smoothstep(3.0, 3.25, e) * (1.0 - smoothstep(3.8, 4.0, e)))
	sol.light_energy = lerpf(a[4], b[4], f) * passagem * (1.0 + esc * 1.6) * lerpf(1.0, 0.16, nublado)
	amb.ambient_light_color = a[5].lerp(b[5], f)
	amb.ambient_light_energy = lerpf(a[6], b[6], f) * (1.85 + esc * 1.1) * lerpf(1.0, 0.07, fundura) * lerpf(1.0, 0.92, nublado) + clarao * 1.4 * (1.0 - fundura)
	var manha := exp(-pow((h - 6.8) / 1.6, 2.0))
	amb.fog_light_color = hor.lerp(topo, 0.22).lerp(nuvem, nublado * 0.9)
	amb.fog_light_energy = 0.9 * (1.0 - fundura)
	amb.fog_density = 0.0055 + manha * 0.009 + esc * 0.002 + nublado * 0.0065
	ceu.set_shader_parameter("topo", topo)
	ceu.set_shader_parameter("horizonte", hor)
	ceu.set_shader_parameter("cor_sol", csol)
	ceu.set_shader_parameter("dir_sol", d)
	ceu.set_shader_parameter("noite", esc)
	ceu.set_shader_parameter("nublado", nublado)
	if mat_agua:
		mat_agua.set_shader_parameter("ceu", hor.lerp(topo, 0.35).lerp(nuvem, nublado * 0.8))


func texto() -> String:
	return "%s, dia %d   %02d:%02d" % [Itens.ESTACOES[estacao()], (dia - 1) % DIAS_ESTACAO + 1, int(hora), int(fposmod(hora, 1.0) * 60.0)]
