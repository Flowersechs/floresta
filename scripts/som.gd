class_name Som
extends Node
## Sons gravados (assets/som), alguns sintetizados, ambiente por lugar e hora, e a trilha sonora.

const TX := 22050
const PASTA := "res://assets/som/"
const VOLTAS := ["chuva", "floresta", "grilos", "agua"]
const NOMES := {passo_terra = 6, passo_pedra = 6, passo_neve = 6, passo_madeira = 3, machado = 4, queda = 1, pedra = 3, construir = 3, ferro = 3, moeda = 3,
	porta_abre = 2, porta_fecha = 2, splash = 3, regar = 1, passaro = 2, trovao = 2}
var curtos := {}           # nome -> [AudioStream]
var tocadores: Array[AudioStreamPlayer] = []
var no_mundo: Array[AudioStreamPlayer3D] = []
var no_fogo: Array[AudioStreamPlayer3D] = []
var _olha_fogo := 0.0
var voltas := {}
var vento := AudioStreamPlayer.new()
var trilha := AudioStreamPlayer.new()
var prox_canto := 4.0
var silencio := 0.0        # segundos ate a proxima musica
var ultima := ""
var _baixa: Tween


func _init() -> void:
	for n in ["Musica", "Ambiente", "Efeitos"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func _ready() -> void:
	vento.stream = _vento()
	vento.bus = "Ambiente"
	vento.volume_db = -30
	add_child(vento)
	vento.play()
	for n in VOLTAS:
		var t := AudioStreamPlayer.new()
		t.stream = volta(n)
		t.bus = "Ambiente"
		t.volume_db = -80
		add_child(t)
		voltas[n] = t
	trilha.bus = "Musica"
	add_child(trilha)
	for i in 8:
		var t := AudioStreamPlayer.new()
		t.bus = "Efeitos"
		add_child(t)
		tocadores.append(t)
	for i in 8:
		var t := AudioStreamPlayer3D.new()
		t.bus = "Efeitos"
		t.attenuation_filter_cutoff_hz = 7000
		add_child(t)
		no_mundo.append(t)
	for i in 3:
		var t := AudioStreamPlayer3D.new()
		t.stream = volta("fogo")
		t.bus = "Ambiente"
		t.unit_size = 2.2
		t.max_distance = 17.0
		t.volume_db = 2.0
		add_child(t)
		no_fogo.append(t)
	curtos = {baque = [_batida(0.7, 0.08, 6.0, 48.0)], pegar = [_batida(0.1, 0.3, 50.0, 420.0)], gota = [_batida(0.12, 0.05, 40.0, 1500.0)], arco = [_batida(0.16, 0.2, 28.0, 95.0)],
		fincar = [_batida(0.1, 0.3, 48.0, 240.0)], bufo = [_batida(0.4, 0.45, 9.0, 0.0)], feito = [_sino()],
		canto = [_canto(3100, 5), _canto(2500, 3), _canto(4000, 8)]}
	for n in NOMES:
		curtos[n] = []
		for i in NOMES[n]:
			curtos[n].append(load(PASTA + "%s%d.ogg" % [n, i + 1]))


static func volta(n: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load(PASTA + n + ".ogg").duplicate()
	s.loop = true
	return s


static func volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, v < 0.01)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))


func tocar(nome: String, db := -10.0, tom := 1.0) -> void:
	for t in tocadores:
		if not t.playing:
			t.stream = curtos[nome].pick_random()
			t.volume_db = db
			t.pitch_scale = tom * randf_range(0.93, 1.07)
			t.play()
			return


## Som que vem de um lugar do mundo.
func tocar_em(nome: String, onde: Vector3, db := -4.0, tom := 1.0, alcance := 45.0) -> void:
	var ouvido := get_viewport().get_camera_3d()
	if ouvido and ouvido.global_position.distance_to(onde) > alcance:
		return
	for t in no_mundo:
		if not t.playing:
			t.stream = curtos[nome].pick_random()
			t.position = onde
			t.volume_db = db
			t.unit_size = alcance * 0.11
			t.max_distance = alcance
			t.pitch_scale = tom * randf_range(0.92, 1.08)
			t.play()
			return


## Tres tocadores servem todos os fogos do mundo: vao para os mais proximos.
func fogos(dt: float, onde: Vector3) -> void:
	_olha_fogo -= dt
	if _olha_fogo > 0.0:
		return
	_olha_fogo = 0.4
	var l := []
	for f: Node3D in get_tree().get_nodes_in_group("fogo"):
		var d := f.global_position.distance_to(onde)
		if d < 17.0:
			l.append([d, f.global_position])
	l.sort_custom(func(a, b): return a[0] < b[0])
	for i in no_fogo.size():
		var t := no_fogo[i]
		if i >= l.size():
			t.stop()
			continue
		t.position = l[i][1]
		if not t.playing:
			t.play(randf() * 20.0)


func _nivel(n: String, alvo: float, dt: float) -> void:
	var t: AudioStreamPlayer = voltas[n]
	t.volume_db = move_toward(t.volume_db, alvo, dt * (24.0 if t.volume_db > -45.0 or alvo < -45.0 else 200.0))
	if t.volume_db > -55.0 and not t.playing:
		t.play(randf() * 10.0)
	elif t.volume_db <= -55.0 and t.playing:
		t.stop()


## lago = distancia ate a margem; abrigo = debaixo de telhado.
func ambiente(dt: float, noite: bool, fundura := 0.0, chuva := 0.0, neva := false, lago := 999.0, abrigo := false) -> void:
	var fora := -34.0 * fundura
	vento.volume_db = lerpf(vento.volume_db, (-29.0 + chuva * 6.0 if not abrigo else -36.0) + fora * 0.6, minf(1.0, dt * 2.0))
	_nivel("chuva", -80.0 if chuva < 0.03 or neva else linear_to_db(chuva) - (13.0 if abrigo else 5.0) + fora, dt)
	_nivel("floresta", (-80.0 if noite else -10.0 - chuva * 14.0 - (6.0 if neva else 0.0)) + fora, dt)
	_nivel("grilos", (-13.0 if noite and chuva < 0.1 and not neva else -80.0) - (6.0 if abrigo else 0.0) + fora, dt)
	_nivel("agua", -80.0 if lago > 38.0 else -9.0 - 0.75 * maxf(0.0, lago) + fora, dt)
	prox_canto -= dt
	if prox_canto < 0.0:
		prox_canto = randf_range(3.0, 11.0)
		if fundura > 0.3:
			tocar("gota", randf_range(-30, -20))
		elif not noite and chuva < 0.2 and not neva:
			tocar("canto" if randf() < 0.6 else "passaro", randf_range(-36, -26))


# ---------- trilha ----------

func escolher(hora: float, chuva: float, vila: bool, festa: bool) -> String:
	if festa or vila and hora > 6.0 and hora < 21.0 and ultima != "vila":
		return "vila"
	if chuva > 0.2:
		return "chuva"
	if hora < 5.6 or hora > 18.7:
		return "noite"
	return "manha" if hora < 12.5 else "tarde"


func musica(dt: float, hora: float, chuva: float, vila: bool, festa: bool) -> void:
	if trilha.playing:
		if festa and ultima != "vila":
			parar(1.5)
		return
	silencio -= dt
	if silencio < 0.0:
		por_musica(escolher(hora, chuva, vila, festa))
		silencio = 2.0 if festa else randf_range(45.0, 110.0)


func por_musica(n: String) -> void:
	if _baixa:
		_baixa.kill()
	ultima = n
	trilha.stream = load(PASTA + "musica_%s.ogg" % n)
	trilha.volume_db = -7.0
	trilha.play()


func parar(seg: float) -> void:
	if _baixa and _baixa.is_running():
		return
	_baixa = create_tween()
	_baixa.tween_property(trilha, "volume_db", -50.0, seg)
	_baixa.tween_callback(trilha.stop)
	silencio = seg + 0.3


# ---------- sintese ----------

func _faixa(f: PackedFloat32Array, repetir := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(f.size() * 2)
	for i in f.size():
		b.encode_s16(i * 2, int(clampf(f[i], -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = TX
	w.data = b
	if repetir:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = f.size()
	return w


func _batida(dur: float, filtro: float, decai: float, tom: float) -> AudioStreamWAV:
	var f := PackedFloat32Array()
	f.resize(int(dur * TX))
	var y := 0.0
	for i in f.size():
		var t := i / float(TX)
		y += (randf_range(-1, 1) - y) * filtro
		f[i] = (y * 1.4 + (sin(TAU * tom * t) * 0.5 if tom > 0.0 else 0.0)) * exp(-t * decai) * minf(1.0, i / 40.0)
	return _faixa(f)


## Tres notas subindo: objetivo cumprido.
func _sino() -> AudioStreamWAV:
	var f := PackedFloat32Array()
	f.resize(int(1.5 * TX))
	for k in 3:
		var hz: float = [587.3, 740.0, 880.0][k]
		var ini := int(k * 0.13 * TX)
		for i in range(ini, f.size()):
			var t := (i - ini) / float(TX)
			f[i] += (sin(TAU * hz * t) + 0.3 * sin(TAU * hz * 2.0 * t) * exp(-t * 4.0) + 0.12 * sin(TAU * hz * 3.01 * t) * exp(-t * 8.0)) * exp(-t * 4.0) * minf(1.0, t * 300.0) * 0.24
	return _faixa(f)


func _vento() -> AudioStreamWAV:
	var f := PackedFloat32Array()
	var total := TX * 6
	f.resize(total)
	var y := 0.0
	for i in total:
		y += (randf_range(-1, 1) - y) * 0.06
		f[i] = y * (0.75 + 0.25 * sin(TAU * i / total * 2.0)) * 2.0
	for i in 2000:   # emenda sem estalo
		f[total - 2000 + i] = lerpf(f[total - 2000 + i], f[0], i / 2000.0)
	return _faixa(f, true)


func _canto(base: float, notas: int) -> AudioStreamWAV:
	var f := PackedFloat32Array()
	for k in notas:
		var tam := int(randf_range(0.05, 0.13) * TX)
		var ini := base * randf_range(0.85, 1.2)
		var vai := randf_range(-0.3, 0.35)
		var fase := 0.0
		for i in tam:
			var t := i / float(tam)
			fase += TAU * ini * (1.0 + vai * t) / TX
			f.append(sin(fase) * sin(PI * t) * 0.6)
		for i in int(randf_range(0.02, 0.09) * TX):
			f.append(0.0)
	return _faixa(f)
