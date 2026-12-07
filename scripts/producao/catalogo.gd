# catalogo.gd — lê o config/producao.cfg: itens, edifícios, receitas,
# jazidas, a riqueza dos minérios e os bens do povo (necessários e
# desejados). Tudo o que é produção (nomes e números) vem de lá; aqui só
# se organiza para o resto do jogo consultar.
class_name Catalogo

const CAMINHO := "res://config/producao.cfg"

static var _lido := false
static var _geral := {}
static var _evolucao := {}
static var _itens := {}          # id -> { nome, familia, comida }
static var _edificios := {}      # id -> { id, nome, grupo, ..., receitas: [ids] }
static var _receitas := {}       # id -> { id, edificio, entradas, saidas, dias }
static var _jazidas := {}        # id -> { id, nome, minerio, lon, lat }
static var _riqueza := {}        # minério -> { terrenos, rio, raridade }
static var _necessidades := {}   # nível -> { item: por 100 habitantes por dia } (necessários)
static var _desejos := {}        # nível -> { item: por 100 habitantes por dia } (desejados)


static func item(id: String) -> Dictionary:
	_ler()
	return _itens.get(id, {})


static func itens() -> Array:
	_ler()
	return _itens.keys()


## Os tipos de edifício, na ordem do arquivo.
static func edificios() -> Array:
	_ler()
	return _edificios.values()


static func tipo(id: String) -> Dictionary:
	_ler()
	return _edificios.get(id, {})


static func receita(id: String) -> Dictionary:
	_ler()
	return _receitas.get(id, {})


## As receitas que o edifício sabe fazer (ele escolhe uma).
static func receitas_de(t: Dictionary) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for id: String in t.receitas:
		lista.append(_receitas[id])
	return lista


static func jazidas() -> Array:
	_ler()
	return _jazidas.values()


## Onde o minério aparece: { terrenos: { terreno: afinidade }, rio, raridade }.
static func riqueza(minerio: String) -> Dictionary:
	_ler()
	return _riqueza[minerio]


static func geral(chave: String) -> Variant:
	_ler()
	return _geral[chave]


## Um valor de [evolucao] (números ou { material: fração }).
static func evolucao(chave: String) -> Variant:
	_ler()
	return _evolucao[chave]


## Categorias dos menus de construção: [[nome, ícone, [grupos]], ...]
## (categorias em [geral] no producao.cfg).
static func categorias() -> Array:
	return geral("categorias")


## O nome da categoria do tipo, pelo grupo dele.
static func categoria(t: Dictionary) -> String:
	for cat: Array in categorias():
		if cat[2].has(t.grupo):
			return cat[0]
	push_error("producao.cfg: grupo %s fora das categorias" % t.grupo)
	return ""


## Armazém (celeiro, deposito, mercadorias) que guarda o item, pela família.
static func armazem_do_item(item_id: String) -> String:
	var familia: String = item(item_id).get("familia", "")
	var tabela: Dictionary = geral("armazens")
	for tipo_armazem: String in tabela:
		if tabela[tipo_armazem].has(familia):
			return tipo_armazem
	return ""


## Bens necessários: { nível mínimo: { item: por 100 habitantes por dia } }.
static func necessidades() -> Dictionary:
	_ler()
	return _necessidades


## Bens desejados, no mesmo formato.
static func desejos() -> Dictionary:
	_ler()
	return _desejos


## Oficina = trabalha em lotes, dentro da cidade (sem terreno, água ou jazida).
static func eh_oficina(t: Dictionary) -> bool:
	return not (t.has("terrenos") or t.has("agua") or t.has("jazida") or eh_civico(t))


## Construção da cidade (teatro, templo, aqueduto, armazéns...): não produz
## itens; dá efeitos à cidade (água, lazer, religião, atratividade,
## desenvolvimento) ou espaço de armazém.
static func eh_civico(t: Dictionary) -> bool:
	return t.has("efeitos")


## Quanto o tipo rende no bioma (1 = normal; 0 = não cabe ali).
static func rendimento(t: Dictionary, bioma: int) -> float:
	var chave: String = Biomas.CHAVE_TERRENO[bioma]
	return float(t.get("terrenos", {}).get(chave, 0.0)) if chave != "" else 0.0


static func _ler() -> void:
	if _lido:
		return
	_lido = true
	var arquivo := ConfigFile.new()
	var erro := arquivo.load(CAMINHO)
	if erro != OK:
		push_error("Não consegui ler %s (erro %d)" % [CAMINHO, erro])
		return
	for secao in arquivo.get_sections():
		var dados := {}
		for chave in arquivo.get_section_keys(secao):
			dados[chave] = arquivo.get_value(secao, chave)
		var partes := secao.split(".")
		var id := partes[1] if partes.size() > 1 else ""
		dados["id"] = id
		match partes[0]:
			"geral": _geral = dados
			"evolucao": _evolucao = dados
			"item": _itens[id] = dados
			"edificio":
				dados["receitas"] = []
				_edificios[id] = dados
			"receita":
				dados.merge({ "entradas": {}, "dias": 0 })
				_receitas[id] = dados
			"jazida": _jazidas[id] = dados
			"riqueza": _riqueza[id] = dados
			"necessidades", "desejos":
				var tabela := _necessidades if partes[0] == "necessidades" else _desejos
				for chave: String in arquivo.get_section_keys(secao):
					tabela[int(chave.trim_prefix("nivel_"))] = arquivo.get_value(secao, chave)
	for r: Dictionary in _receitas.values():
		if _edificios.has(r.edificio):
			_edificios[r.edificio].receitas.append(r.id)
		else:
			push_error("producao.cfg: receita %s de edifício que não existe (%s)" % [r.id, r.edificio])
