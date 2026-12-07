# riqueza.gd — quanto de cada minério há em cada célula (0 a 1): zonas
# mais ricas e mais pobres (um ruído suave por minério), mais fortes nos
# terrenos onde o minério costuma estar ([riqueza.*] no producao.cfg) e em
# volta das jazidas reais. Montanha não se conquista, então o minério dela
# transborda para a terra em volta (o sopé), caindo com a distância: a
# mina na borda tira dali. As Terras somam isto por cidade; daqui saem as
# vagas de mina da cidade e quanto cada mina rende. O jogador não vê as
# zonas (só no Debug, RiquezaNoMapa). A conta roda a cada célula
# conquistada: tudo o que vem da configuração é preparado uma vez só.
class_name Riqueza

const NIVEL_PERTO := 3       # olha a montanha em volta no mapa reduzido (8 x 8 células por ponto)
const MONTANHAS := [Biomas.MONTANHA, Biomas.PICO]
const LIMITE_GUARDADO := 300000

static var _lista: Array = []
static var _perto := {}      # ponto do nível NIVEL_PERTO -> montanha em volta (0 a 1)
static var _ajustes := {}    # números de [riqueza] já lidos
# Por minério (na ordem de minerios()), lido uma vez da configuração:
static var _afinidade: Array[PackedFloat32Array] = []   # por bioma
static var _rio := PackedFloat32Array()
static var _raridade := PackedFloat32Array()
static var _montanha := PackedFloat32Array()
static var _ruido: Array[FastNoiseLite] = []
static var _picos: Array[PackedVector2Array] = []
static var _forca_no_sope := 0.0
static var _inverso_do_raio2 := 0.0
static var _pico_forca := 0.0
static var _volta: Array[Vector2i] = []       # vizinhos do ponto, do mais perto ao mais longe
static var _forca_da_volta := PackedFloat32Array()


## Os minérios, sempre na mesma ordem (a das contas das Terras).
static func minerios() -> Array:
	if _lista.is_empty():
		_lista = Catalogo.geral("minerios").keys()
	return _lista


## Riqueza do minério na célula (a = os 4 bytes de DadosMapa.amostra).
static func valor(minerio: String, c: Vector2i, a: PackedByteArray) -> float:
	if not _terra(a):
		return 0.0
	_preparar()
	return _valor(minerios().find(minerio), c, a, -1.0)


## Riqueza de todos os minérios na célula, na ordem de minerios().
static func da_celula(c: Vector2i, a: PackedByteArray) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(minerios().size())
	if not _terra(a):
		return v
	_preparar()
	var perto := -1.0   # só olha a montanha em volta se algum minério precisar
	for k in v.size():
		if perto < 0.0 and _montanha[k] > _afinidade[k][a[0]]:
			perto = montanha_perto(c)
		v[k] = _valor(k, c, a, perto)
	return v


## Quanto de montanha há em volta da célula (1 = dentro ou colada nela;
## cai até 0 a [riqueza] sope_km). Guardado por ponto do mapa reduzido.
static func montanha_perto(c: Vector2i) -> float:
	var p := Vector2i(c.x >> NIVEL_PERTO, c.y >> NIVEL_PERTO)
	if _perto.has(p):
		return _perto[p]
	if _volta.is_empty():
		_montar_volta()
	var melhor := 0.0
	for i in _volta.size():   # a primeira montanha achada é a mais perto
		if MONTANHAS.has(_bioma_reduzido(p + _volta[i])):
			melhor = _forca_da_volta[i]
			break
	if _perto.size() > LIMITE_GUARDADO:
		_perto.clear()
	_perto[p] = melhor
	return melhor


## Vagas de mina do minério na cidade: x = quantas cabem, y = já usadas.
static func vagas(c: Cidade, minerio: String) -> Vector2i:
	var celulas := Territorio.terras.minerio(c.reino.id, c.numero, minerios().find(minerio)).x
	var total := int(celulas / _ajuste("celulas_por_mina"))
	return Vector2i(total, c.edificios.filter(func(e: Edificio) -> bool: return e.tipo.get("jazida", "") == minerio).size())


## Riqueza média das terras de minério da cidade (0 = não tem).
static func media(c: Cidade, minerio: String) -> float:
	var t := Territorio.terras.minerio(c.reino.id, c.numero, minerios().find(minerio))
	return t.y / t.x if t.x > 0.0 else 0.0


## Quanto a mina rende na cidade: de rende_pobre (no limiar) a rende_rica.
static func fator(c: Cidade, minerio: String) -> float:
	var limiar := _ajuste("limiar")
	var parte := clampf((media(c, minerio) - limiar) / (1.0 - limiar), 0.0, 1.0)
	return lerpf(_ajuste("rende_pobre"), _ajuste("rende_rica"), parte)


static func _terra(a: PackedByteArray) -> bool:
	return (a[2] & DadosMapa.F_TERRA) and not Biomas.eh_agua(a[0])


# "perto" = montanha_perto(c) já calculado, ou -1 para calcular se precisar.
static func _valor(k: int, c: Vector2i, a: PackedByteArray, perto: float) -> float:
	var terreno := _afinidade[k][a[0]]
	if a[2] & DadosMapa.F_MARGEM:
		terreno = maxf(terreno, _rio[k])
	if _montanha[k] > terreno:   # o sopé herda o minério da montanha ao lado
		if perto < 0.0:
			perto = montanha_perto(c)
		terreno = maxf(terreno, _montanha[k] * perto * _forca_no_sope)
	var pico := 0.0   # perto de uma jazida real, qualquer terra tem
	for p in _picos[k]:
		var d2 := (Vector2(c) - p).length_squared() * _inverso_do_raio2
		if d2 < 9.0:
			pico += exp(-d2) * _pico_forca
	if terreno <= 0.0:
		return minf(pico, 1.0)
	var n := (_ruido[k].get_noise_2d(c.x, c.y) + 1.0) / 2.0
	var zona := clampf((n - _raridade[k]) / (1.0 - _raridade[k]), 0.0, 1.0)
	return clampf(terreno * zona + pico, 0.0, 1.0)


# Lê da configuração, uma vez, tudo o que a conta de cada minério precisa.
static func _preparar() -> void:
	if not _ruido.is_empty():
		return
	_forca_no_sope = _ajuste("forca_no_sope")
	_pico_forca = _ajuste("pico_forca")
	var raio := _ajuste("pico_raio_km") / DadosMapa.km_por_celula
	_inverso_do_raio2 = 1.0 / (raio * raio)
	for m: String in minerios():
		var cfg := Catalogo.riqueza(m)
		var afinidade := PackedFloat32Array()
		for b in Biomas.QUANTIDADE:
			var chave: String = Biomas.CHAVE_TERRENO[b]
			afinidade.append(float(cfg.terrenos.get(chave, 0.0)) if chave != "" else 0.0)
		_afinidade.append(afinidade)
		_rio.append(float(cfg.rio))
		_raridade.append(float(cfg.raridade))
		_montanha.append(float(cfg.terrenos.get("montanha", 0.0)))
		var ruido := FastNoiseLite.new()
		ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		ruido.seed = int(_ajuste("semente")) + _ruido.size() * 7919
		ruido.frequency = DadosMapa.km_por_celula / _ajuste("zona_km")
		ruido.fractal_type = FastNoiseLite.FRACTAL_FBM
		ruido.fractal_octaves = 3
		_ruido.append(ruido)
		var picos := PackedVector2Array()
		for j: Dictionary in Catalogo.jazidas():
			if j.minerio == m:
				picos.append(Vector2(DadosMapa.celula_de(float(j.lon), float(j.lat))))
		_picos.append(picos)


# Os vizinhos até sope_km, em ordem de distância, e a força em cada um.
static func _montar_volta() -> void:
	var raio_km := _ajuste("sope_km")
	var passo_km := DadosMapa.km_por_celula * (1 << NIVEL_PERTO)
	var r := ceili(raio_km / passo_km)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if Vector2(dx, dy).length() * passo_km < raio_km:
				_volta.append(Vector2i(dx, dy))
	_volta.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	for v in _volta:
		var d := Vector2(v).length() * passo_km / raio_km
		_forca_da_volta.append(1.0 - d * d)


static func _ajuste(chave: String) -> float:
	if not _ajustes.has(chave):
		_ajustes[chave] = Config.numero("riqueza", chave)
	return _ajustes[chave]


# Bioma de um ponto do mapa reduzido (nível NIVEL_PERTO); fora = mar.
static func _bioma_reduzido(q: Vector2i) -> int:
	var blocos := DadosMapa.blocos
	if not Rect2i(Vector2i.ZERO, blocos.tamanho_nivel(NIVEL_PERTO)).has_point(q):
		return Biomas.MAR
	var chave := Vector3i(NIVEL_PERTO, q.x / blocos.lado, q.y / blocos.lado)
	var dados := blocos.obter(chave)
	return dados[((q.y % blocos.lado) * blocos.tamanho_bloco(chave).x + q.x % blocos.lado) * 4]
