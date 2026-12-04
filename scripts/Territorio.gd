# Territorio.gd — quem é dono de cada célula do mapa.
# - Fundação: capital + um círculo em volta dela, cortado pelo mar, pelos
#   rios grandes e pelo terreno inabitável.
# - Prévia: o mesmo cálculo, para mostrar o território antes de fundar.
# - Clique perto da fronteira: o reino ganha um pedacinho ali.
# Só terra firme tem dono: mar, lagos e rios nunca. O reino pode passar para
# o outro lado de um rio, mas a água continua sem dono.
# Fica sempre carregado (autoload).
extends Node

## Um reino foi criado ou mudou de dinheiro/tamanho.
signal reinos_mudaram
## Um bloco do mapa ganhou textura própria de dono (o mapa troca a textura).
signal textura_dono_criada(bx: int, by: int)
## Um crescimento parou ("fim" = completou; "dinheiro" = acabou o dinheiro).
signal crescimento_terminou(cr, motivo: String)

const DIAGONAL := 1.41421356
## Margem (em pixels) que cada textura de dono copia dos blocos vizinhos,
## para a fronteira ser desenhada certinha na emenda entre blocos.
const MARGEM := 8
const DX := [1, -1, 0, 0, 1, 1, -1, -1]
const DY := [0, 0, 1, -1, 1, -1, 1, -1]


## Os donos de um bloco. Fica dentro de um objeto para que mudar um pixel
## altere a lista no lugar (sem copiar o bloco inteiro).
class DonoBloco:
	var d := PackedByteArray()


## Uma cópia local de um pedaço do mapa onde os algoritmos trabalham rápido:
## dados (4 bytes por pixel), donos, custos acumulados e uma fila de prioridade.
class Janela:
	var x0 := 0
	var y0 := 0
	var l := 0
	var a := 0
	var passo_px := 1          # 1 = pixel normal; 4 = versão reduzida (prévia)
	var dados := PackedByteArray()
	var dono := PackedByteArray()
	var g := PackedFloat64Array()
	var heap_p := PackedFloat64Array()
	var heap_i := PackedInt32Array()
	var visto := PackedByteArray()   # rios por onde o crescimento já passou
	var custo := PackedFloat32Array()
	var irregularidade := 0.0

	func gx(i: int) -> int:
		return x0 + (i % l) * passo_px

	func gy(i: int) -> int:
		return y0 + (i / l) * passo_px

	func vizinho(i: int, k: int) -> int:
		var nx: int = i % l + DX[k]
		var ny: int = i / l + DY[k]
		if nx < 0 or ny < 0 or nx >= l or ny >= a:
			return -1
		return ny * l + nx

	## Custo de ir do pixel i ao vizinho j (-1 = não dá: água ou inabitável).
	func passo(i: int, j: int, diagonal: bool) -> float:
		var cj := custo[dados[j * 4]]
		if cj < 0.0 or (dados[j * 4 + 2] & DadosMapa.F_TERRA) == 0:
			return -1.0
		var ci := maxf(custo[dados[i * 4]], 0.0)
		var p := (ci + cj) * 0.5 * (DIAGONAL if diagonal else 1.0)
		# Ruído suave: deixa a fronteira irregular, com jeito natural.
		p *= 1.0 + irregularidade * Territorio.ruido(gx(j), gy(j))
		return p * passo_px

	func eh_rio(j: int) -> bool:
		return (dados[j * 4 + 2] & DadosMapa.F_RIO) != 0

	## O crescimento pode passar por aqui? (terra sem dono ou rio)
	func passavel(j: int) -> bool:
		return dono[j] == 0 and custo[dados[j * 4]] >= 0.0 and (dados[j * 4 + 2] & DadosMapa.F_TERRA) != 0

	## Dá para ocupar? (terra firme sem dono: rio não conta)
	func livre(j: int) -> bool:
		return passavel(j) and not eh_rio(j)

	# ---- fila de prioridade (heap binário) ----
	func push(p: float, i: int) -> void:
		heap_p.append(p)
		heap_i.append(i)
		var k := heap_p.size() - 1
		while k > 0:
			var pai := (k - 1) / 2
			if heap_p[pai] <= heap_p[k]:
				break
			_trocar(k, pai)
			k = pai

	func pop() -> int:
		var topo := heap_i[0]
		var ultimo := heap_p.size() - 1
		_trocar(0, ultimo)
		heap_p.resize(ultimo)
		heap_i.resize(ultimo)
		var k := 0
		while true:
			var e := 2 * k + 1
			var d := e + 1
			var menor := k
			if e < ultimo and heap_p[e] < heap_p[menor]:
				menor = e
			if d < ultimo and heap_p[d] < heap_p[menor]:
				menor = d
			if menor == k:
				break
			_trocar(k, menor)
			k = menor
		return topo

	func _trocar(x: int, y: int) -> void:
		var tp := heap_p[x]
		heap_p[x] = heap_p[y]
		heap_p[y] = tp
		var ti := heap_i[x]
		heap_i[x] = heap_i[y]
		heap_i[y] = ti


## Um pedacinho de terra sendo conquistado: cresce até a meta de células.
class Crescimento:
	var reino: Reino
	var janela: Janela
	var alvo := Vector2i.ZERO  # célula clicada
	var meta := 0              # quantas células pretende ganhar
	var tomados := 0
	var acumulado := 0.0
	var peso := 1.0
	var parado := ""           # "" = crescendo; "fim" / "dinheiro" = terminou


var reinos: Array[Reino] = []
var crescimentos: Array[Crescimento] = []
## Por que o último clique não conquistou nada.
var motivo_erro := ""

var _dono_blocos := {}            # número do bloco -> DonoBloco
var _texturas := {}               # número do bloco -> ImageTexture com margem
var _blocos_sujos := {}
var textura_vazia: ImageTexture   # usada pelos blocos sem dono nenhum
var dono_visao := PackedByteArray()
var textura_dono_visao: ImageTexture
var _imagem_visao: Image
var _visao_suja := false
var _tempo_textura := 0.0

var _custo := PackedFloat32Array()    # custo de atravessar cada bioma (-1 = bloqueado)
var _preco := PackedFloat32Array()    # preço por km² de cada bioma
var _irregularidade := 0.9
var _fronteira := {}                  # reino -> {pixel: true}: pixels do reino encostados em terra livre


func _ready() -> void:
	_custo.resize(Biomas.QUANTIDADE)
	_preco.resize(Biomas.QUANTIDADE)
	for b in Biomas.QUANTIDADE:
		var chave: String = Biomas.CHAVE_TERRENO[b]
		_custo[b] = -1.0 if chave == "" else Config.numero("territorio", "custo_" + chave, 1.0)
		_preco[b] = 0.0 if chave == "" else Config.numero("economia", "preco_" + chave, 1.0)
	_irregularidade = Config.numero("territorio", "irregularidade", 0.9)

	var lado := DadosMapa.bloco + 2 * MARGEM
	textura_vazia = ImageTexture.create_from_image(Image.create_empty(lado, lado, false, Image.FORMAT_R8))
	dono_visao.resize(DadosMapa.visao_largura * DadosMapa.visao_altura)
	dono_visao.fill(0)
	_imagem_visao = Image.create_from_data(DadosMapa.visao_largura, DadosMapa.visao_altura, false, Image.FORMAT_R8, dono_visao)
	textura_dono_visao = ImageTexture.create_from_image(_imagem_visao)


## Apaga todos os reinos e territórios (usado ao reiniciar a partida).
func reiniciar() -> void:
	crescimentos.clear()
	reinos.clear()
	_fronteira.clear()
	_dono_blocos.clear()
	_texturas.clear()
	_blocos_sujos.clear()
	motivo_erro = ""
	dono_visao.fill(0)
	_visao_suja = true


func criar_reino(nome: String, nome_capital: String, cor: Color) -> Reino:
	var r := Reino.new()
	r.id = reinos.size() + 1
	r.nome = nome
	r.nome_capital = nome_capital
	r.cor = cor
	r.dinheiro = Config.numero("economia", "dinheiro_inicial", 2000)
	reinos.append(r)
	_fronteira[r.id] = {}
	reinos_mudaram.emit()
	return r


func reino_por_id(id: int) -> Reino:
	return reinos[id - 1] if id >= 1 and id <= reinos.size() else null


# ---------------- Dono de cada pixel ------------------------------------

func dono(x: int, y: int) -> int:
	if not DadosMapa.dentro(x, y):
		return 0
	var b: DonoBloco = _dono_blocos.get((y / DadosMapa.bloco) * DadosMapa.blocos_x + x / DadosMapa.bloco)
	if b == null:
		return 0
	var bx := x / DadosMapa.bloco
	var w := mini(DadosMapa.bloco, DadosMapa.largura - bx * DadosMapa.bloco)
	return b.d[(y % DadosMapa.bloco) * w + (x - bx * DadosMapa.bloco)]


func _definir_dono(x: int, y: int, id: int) -> void:
	var B := DadosMapa.bloco
	var bx := x / B
	var by := y / B
	var chave := by * DadosMapa.blocos_x + bx
	if not _dono_blocos.has(chave):
		var t := DadosMapa.tamanho_bloco(bx, by)
		var novo := DonoBloco.new()
		novo.d.resize(t.x * t.y)
		novo.d.fill(0)
		_dono_blocos[chave] = novo
	var w := mini(B, DadosMapa.largura - bx * B)
	var blk: DonoBloco = _dono_blocos[chave]
	blk.d[(y - by * B) * w + (x - bx * B)] = id
	# Marca para redesenhar este bloco e os vizinhos que copiam esta borda.
	var lx := x - bx * B
	var ly := y - by * B
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if (dx == -1 and lx >= MARGEM) or (dx == 1 and lx < w - MARGEM):
				continue
			if (dy == -1 and ly >= MARGEM) or (dy == 1 and ly < B - MARGEM):
				continue
			var nbx: int = bx + dx
			var nby: int = by + dy
			if nbx >= 0 and nby >= 0 and nbx < DadosMapa.blocos_x and nby < DadosMapa.blocos_y:
				_blocos_sujos[nby * DadosMapa.blocos_x + nbx] = true
	var r := DadosMapa.visao_reducao
	dono_visao[(y / r) * DadosMapa.visao_largura + x / r] = id
	_visao_suja = true


## Textura de dono de um bloco (com margem). Blocos sem dono usam a vazia.
func textura_dono_bloco(bx: int, by: int) -> ImageTexture:
	return _texturas.get(by * DadosMapa.blocos_x + bx, textura_vazia)


func _process(delta: float) -> void:
	_avancar_crescimentos(delta)
	_tempo_textura += delta
	if _tempo_textura < 0.05:
		return
	_tempo_textura = 0.0
	for chave in _blocos_sujos.keys():
		_reconstruir_textura(chave % DadosMapa.blocos_x, chave / DadosMapa.blocos_x)
	_blocos_sujos.clear()
	if _visao_suja:
		_imagem_visao.set_data(DadosMapa.visao_largura, DadosMapa.visao_altura, false, Image.FORMAT_R8, dono_visao)
		textura_dono_visao.update(_imagem_visao)
		_visao_suja = false


# Monta a textura de dono do bloco copiando também a margem dos vizinhos.
func _reconstruir_textura(bx: int, by: int) -> void:
	var B := DadosMapa.bloco
	var lado := B + 2 * MARGEM
	var dados := PackedByteArray()
	var zeros := PackedByteArray()
	zeros.resize(lado)
	zeros.fill(0)
	for linha in lado:
		var y := by * B - MARGEM + linha
		if y < 0 or y >= DadosMapa.altura:
			dados.append_array(zeros)
			continue
		var x := bx * B - MARGEM
		var fim := bx * B + B + MARGEM
		while x < fim:
			var nbx := floori(float(x) / B)
			var trecho_fim := mini((nbx + 1) * B, fim)
			var arr: DonoBloco = _dono_blocos.get((y / B) * DadosMapa.blocos_x + nbx) if (x >= 0 and x < DadosMapa.largura) else null
			if arr == null:
				dados.append_array(zeros.slice(0, trecho_fim - x))
			else:
				var w := mini(B, DadosMapa.largura - nbx * B)
				var o: int = (y % B) * w + (x - nbx * B)
				var n := mini(trecho_fim, nbx * B + w) - x
				dados.append_array(arr.d.slice(o, o + n))
				if n < trecho_fim - x:
					dados.append_array(zeros.slice(0, trecho_fim - x - n))
			x = trecho_fim
	var img := Image.create_from_data(lado, lado, false, Image.FORMAT_R8, dados)
	var chave := by * DadosMapa.blocos_x + bx
	if _texturas.has(chave):
		(_texturas[chave] as ImageTexture).update(img)
	else:
		_texturas[chave] = ImageTexture.create_from_image(img)
		textura_dono_criada.emit(bx, by)


# ---------------- Janelas -----------------------------------------------

## Cria uma janela em volta de "centro". Com passo_px > 1, pega só 1 pixel a
## cada passo_px (versão reduzida, bem mais rápida, usada na prévia).
func _abrir_janela(centro: Vector2i, raio: int, passo_px := 1) -> Janela:
	var j := Janela.new()
	j.passo_px = passo_px
	var r := raio * passo_px
	j.x0 = centro.x - r
	j.y0 = centro.y - r
	var lado := 2 * r + 1
	var dados := DadosMapa.recorte(j.x0, j.y0, lado, lado)
	var donos := _recorte_dono(j.x0, j.y0, lado, lado)
	if passo_px == 1:
		j.l = lado
		j.a = lado
		j.dados = dados
		j.dono = donos
	else:
		j.l = 2 * raio + 1
		j.a = 2 * raio + 1
		j.dados.resize(j.l * j.a * 4)
		j.dono.resize(j.l * j.a)
		for ly in j.a:
			for lx in j.l:
				var o := (ly * passo_px) * lado + lx * passo_px
				var i := ly * j.l + lx
				for c in 4:
					j.dados[i * 4 + c] = dados[o * 4 + c]
				j.dono[i] = donos[o]
	j.g.resize(j.l * j.a)
	j.g.fill(INF)
	j.visto.resize(j.l * j.a)
	j.visto.fill(0)
	j.custo = _custo
	j.irregularidade = _irregularidade
	return j


func _recorte_dono(x0: int, y0: int, w: int, h: int) -> PackedByteArray:
	var B := DadosMapa.bloco
	var saida := PackedByteArray()
	var zeros := PackedByteArray()
	zeros.resize(w)
	zeros.fill(0)
	for y in range(y0, y0 + h):
		if y < 0 or y >= DadosMapa.altura:
			saida.append_array(zeros)
			continue
		var x := x0
		while x < x0 + w:
			var nbx := floori(float(x) / B)
			var fim := mini((nbx + 1) * B, x0 + w)
			var blk: DonoBloco = _dono_blocos.get((y / B) * DadosMapa.blocos_x + nbx) if (x >= 0 and x < DadosMapa.largura) else null
			if blk == null:
				saida.append_array(zeros.slice(0, fim - x))
			else:
				var bw := mini(B, DadosMapa.largura - nbx * B)
				var o: int = (y % B) * bw + (x - nbx * B)
				saida.append_array(blk.d.slice(o, o + fim - x))
			x = fim
	return saida


# ---------------- Fundação e prévia -------------------------------------

## Por que não dá para fundar aqui? ("" = dá). exato=false usa a visão
## geral se o bloco não estiver carregado (para não travar).
func motivo_nao_fundar(c: Vector2i, exato := true) -> String:
	if not DadosMapa.dentro(c.x, c.y):
		return "Fora do mapa"
	var a := DadosMapa.amostra(c.x, c.y, exato)
	if a[2] & DadosMapa.F_LAGO:
		return "Lago"
	if (a[2] & DadosMapa.F_TERRA) == 0:
		return "Mar aberto"
	if a[0] >= _custo.size() or _custo[a[0]] < 0.0:
		return "%s: inabitável" % Biomas.nome(a[0]).replace(" (inabitável)", "")
	if a[2] & DadosMapa.F_RIO:
		return "Rio"
	var d := dono(c.x, c.y)
	if d != 0:
		var r := reino_por_id(d)
		return "Terra de %s" % (r.nome if r else "outro reino")
	return ""


func pode_fundar(c: Vector2i, exato := true) -> bool:
	return motivo_nao_fundar(c, exato) == ""


## Raio do círculo inicial (+0,5 para a borda ficar redonda, sem "pontinha").
func raio_fundacao() -> float:
	return Config.numero("territorio", "raio_inicial_celulas", 10) + 0.5


## Funda a capital e cria o território inicial. Devolve quantas células ganhou.
func fundar(reino: Reino, c: Vector2i) -> int:
	if not pode_fundar(c):
		return 0
	reino.capital = c
	var j := preparar_previa(c)
	var lista := _area_inicial(j, raio_fundacao())
	for i in lista:
		_tomar(reino, j, i, false)
	# Fronteira: células do reino que encostam em terra livre.
	var fr: Dictionary = _fronteira[reino.id]
	for i in lista:
		if _encosta_em_livre(j, i):
			fr[j.gy(i) * DadosMapa.largura + j.gx(i)] = true
	reinos_mudaram.emit()
	return lista.size()


## Janela em volta do lugar da capital (para a prévia e a fundação).
func preparar_previa(c: Vector2i) -> Janela:
	return _abrir_janela(c, ceili(raio_fundacao()) + 2)


## Prévia: máscara da janela (255 = entra no território).
func calcular_previa(j: Janela) -> PackedByteArray:
	var mascara := PackedByteArray()
	mascara.resize(j.l * j.a)
	mascara.fill(0)
	for i in _area_inicial(j, raio_fundacao()):
		mascara[i] = 255
	return mascara


# Território inicial: espalha da capital para os lados (sem diagonal) até o
# raio do círculo. Não passa por mar, lago, terreno inabitável nem rio médio
# ou grande. Rio pequeno é atravessado, mas continua sem dono.
func _area_inicial(j: Janela, raio: float) -> PackedInt32Array:
	var lista := PackedInt32Array()
	var r := j.l / 2
	var i0 := r * j.l + r
	if not j.livre(i0):
		return lista
	var visto := PackedByteArray()
	visto.resize(j.l * j.a)
	visto.fill(0)
	visto[i0] = 1
	var fila := PackedInt32Array([i0])
	var k := 0
	while k < fila.size():
		var i := fila[k]
		k += 1
		if j.livre(i):
			lista.append(i)
		for v in 4:
			var n := j.vizinho(i, v)
			if n < 0 or visto[n] != 0 or not j.passavel(n):
				continue
			if DadosMapa.classe_rio_de(j.dados[n * 4 + 2]) >= 2:
				continue
			if Vector2(n % j.l - r, n / j.l - r).length() > raio:
				continue
			visto[n] = 1
			fila.append(n)
	return lista


# ---------------- Expansão por clique -----------------------------------

## Preço de uma célula para o reino (sobe conforme o reino cresce).
func preco_pixel(bioma_id: int, reino: Reino) -> float:
	var cresc := Config.numero("economia", "preco_crescimento_por_km2", 0.0002)
	return _preco[bioma_id] * DadosMapa.km2_por_pixel() * (1.0 + reino.area_km2() * cresc)


## Clique em terra livre perto da fronteira: o reino ganha um pedacinho ali,
## crescendo a partir da fronteira mais próxima rumo ao ponto clicado.
func expandir_clique(reino: Reino, c: Vector2i) -> bool:
	motivo_erro = motivo_nao_fundar(c, false)
	if motivo_erro != "":
		return false
	var alcance := int(Config.numero("expansao", "clique_distancia", 5))
	var perto := false
	for dy in range(-alcance, alcance + 1):
		for dx in range(-alcance, alcance + 1):
			if Vector2(dx, dy).length() <= alcance and dono(c.x + dx, c.y + dy) == reino.id:
				perto = true
	if not perto:
		motivo_erro = "Clique mais perto da sua fronteira."
		return false
	var meta := int(Config.numero("expansao", "clique_celulas", 15))
	if not _novo_crescimento(reino, c, meta, alcance + ceili(sqrt(meta)) + 4):
		motivo_erro = "Não há terra livre para crescer aqui."
		return false
	return true


# Cria um crescimento numa janela em volta do alvo. As sementes são as
# células (terra livre ou rio) encostadas na fronteira do reino.
func _novo_crescimento(reino: Reino, alvo: Vector2i, meta: int, raio: int) -> bool:
	var cr := Crescimento.new()
	cr.reino = reino
	cr.alvo = alvo
	cr.meta = meta
	cr.peso = Config.numero("expansao", "direcao_peso", 1.0)
	cr.janela = _abrir_janela(alvo, raio)
	var j := cr.janela
	for chave in _fronteira[reino.id].keys():
		var lx: int = chave % DadosMapa.largura - j.x0
		var ly: int = chave / DadosMapa.largura - j.y0
		if lx < 1 or ly < 1 or lx >= j.l - 1 or ly >= j.a - 1:
			continue
		var i := ly * j.l + lx
		for k in 4:
			var n := j.vizinho(i, k)
			if n < 0 or not j.passavel(n):
				continue
			var custo := j.passo(i, n, false)
			if custo < 0.0 or custo >= j.g[n]:
				continue
			j.g[n] = custo
			j.push(custo + cr.peso * _dist(j, n, alvo), n)
	if j.heap_i.is_empty():
		return false
	crescimentos.append(cr)
	return true


# Faz os crescimentos avançarem um pouquinho a cada quadro.
func _avancar_crescimentos(delta: float) -> void:
	if crescimentos.is_empty():
		return
	var velocidade := Config.numero("expansao", "celulas_por_segundo", 40)
	var mudou := false
	for cr in crescimentos:
		if cr.parado != "":
			continue
		cr.acumulado += velocidade * delta
		var n := int(cr.acumulado)
		cr.acumulado -= n
		if n > 0 and _crescer(cr, n) > 0:
			mudou = true
	for cr in crescimentos.duplicate():
		if cr.parado != "":
			crescimentos.erase(cr)
			crescimento_terminou.emit(cr, cr.parado)
	if mudou:
		reinos_mudaram.emit()


func _crescer(cr: Crescimento, quantos: int) -> int:
	var j := cr.janela
	var reino := cr.reino
	var tomados := 0
	while tomados < quantos:
		if j.heap_i.is_empty() or cr.tomados >= cr.meta:
			cr.parado = "fim"
			break
		var i := j.heap_i[0]
		var g := j.g[i]
		# Outro crescimento pode ter tomado esta célula: confere no mapa.
		if j.visto[i] != 0 or j.dono[i] != 0 or dono(j.gx(i), j.gy(i)) != 0:
			if j.visto[i] == 0:
				j.dono[i] = maxi(j.dono[i], 1)
			j.pop()
			continue
		if j.eh_rio(i):
			# Passa para o outro lado sem ocupar a água (e sem pagar).
			j.pop()
			j.visto[i] = 1
		else:
			var preco := preco_pixel(j.dados[i * 4], reino)
			if reino.dinheiro < preco:
				cr.parado = "dinheiro"
				break
			j.pop()
			reino.dinheiro -= preco
			_tomar(reino, j, i, true)
			tomados += 1
			cr.tomados += 1
		for k in 4:
			var n := j.vizinho(i, k)
			if n < 0 or not j.passavel(n):
				continue
			var custo := j.passo(i, n, false)
			if custo < 0.0 or g + custo >= j.g[n]:
				continue
			j.g[n] = g + custo
			j.push(g + custo + cr.peso * _dist(j, n, cr.alvo), n)
	return tomados


func _dist(j: Janela, i: int, alvo: Vector2i) -> float:
	var dx := j.gx(i) - alvo.x
	var dy := j.gy(i) - alvo.y
	return sqrt(float(dx * dx + dy * dy))


# O reino passa a ser dono do pixel i da janela.
func _tomar(reino: Reino, j: Janela, i: int, atualizar_fronteira: bool) -> void:
	j.dono[i] = reino.id
	_definir_dono(j.gx(i), j.gy(i), reino.id)
	reino.pixels += 1
	if not atualizar_fronteira:
		return
	var fr: Dictionary = _fronteira[reino.id]
	for k in 5:
		var n := i if k == 4 else j.vizinho(i, k)
		if n < 0 or j.dono[n] != reino.id:
			continue
		var chave := j.gy(n) * DadosMapa.largura + j.gx(n)
		if _encosta_em_livre(j, n):
			fr[chave] = true
		else:
			fr.erase(chave)


func _encosta_em_livre(j: Janela, i: int) -> bool:
	for k in 4:
		var n := j.vizinho(i, k)
		if n >= 0 and j.passavel(n):
			return true
	return false


# ---------------- Ruído suave (fronteiras naturais) ---------------------

## Ruído suave entre -1 e 1 (duas escalas: ondas grandes + detalhes).
static func ruido(x: int, y: int) -> float:
	return _ruido_grade(x, y, 15) * 0.6 + _ruido_grade(x, y, 5) * 0.4


static func _ruido_grade(x: int, y: int, passo: int) -> float:
	var gx := floori(float(x) / passo)
	var gy := floori(float(y) / passo)
	var tx := float(x - gx * passo) / passo
	var ty := float(y - gy * passo) / passo
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := lerpf(_aleatorio(gx, gy), _aleatorio(gx + 1, gy), tx)
	var b := lerpf(_aleatorio(gx, gy + 1), _aleatorio(gx + 1, gy + 1), tx)
	return lerpf(a, b, ty)


# Número "aleatório" fixo para cada ponto da grade, entre -1 e 1.
static func _aleatorio(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 32767.5 - 1.0
