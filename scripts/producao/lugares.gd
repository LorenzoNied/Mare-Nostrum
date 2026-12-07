# lugares.gd — onde cada edifício cabe numa cidade e quanto rende ali:
# áreas de terreno, vagas de água (rio e costa), terras de minério (vagas
# de mina e riqueza, Riqueza) e clima. As oficinas não ocupam lugar: só
# espaço urbano.
class_name Lugares

const NOME_AGUA := { "rio": "margem de rio", "costa": "costa", "agua": "rio ou costa" }


## Quantas áreas de um bioma a cidade tem e quantas já estão ocupadas.
static func areas(c: Cidade, bioma: int) -> Vector2i:
	var total := int(Territorio.terras.de(c.reino.id, c.numero)[bioma] / Config.numero("areas", "celulas_por_area"))
	return Vector2i(total, c.edificios.filter(func(e: Edificio) -> bool: return e.bioma == bioma).size())


## Vagas de água ("rio" ou "costa") da cidade e quantas estão ocupadas.
static func vagas_agua(c: Cidade, agua: String) -> Vector2i:
	var indice := Terras.MARGEM if agua == "rio" else Terras.COSTA
	var total := int(Territorio.terras.de(c.reino.id, c.numero)[indice] / Config.numero("areas", "celulas_por_vaga_agua"))
	return Vector2i(total, c.edificios.filter(func(e: Edificio) -> bool: return e.vaga == agua).size())


## Temperatura (°C) e chuva (mm/ano) no centro da cidade.
static func clima(c: Cidade) -> Vector2:
	var alt := DadosMapa.altitude(DadosMapa.amostra(c.celula))
	return Vector2(DadosMapa.clima.temperatura(c.celula, alt), DadosMapa.clima.chuva(c.celula, alt))


## Por que o clima da cidade não serve ("" = serve).
static func fora_do_clima(c: Cidade, t: Dictionary) -> String:
	var aqui := clima(c)
	if t.has("clima_temp") and (aqui.x < t.clima_temp[0] or aqui.x > t.clima_temp[1]):
		return "clima fora: precisa de %d a %d °C, aqui %s °C" % [t.clima_temp[0], t.clima_temp[1], Formato.decimal(aqui.x)]
	if t.has("clima_chuva") and (aqui.y < t.clima_chuva[0] or aqui.y > t.clima_chuva[1]):
		return "clima fora: precisa de %d a %d mm de chuva, aqui %d mm" % [t.clima_chuva[0], t.clima_chuva[1], roundi(aqui.y)]
	return ""


## Rendimento no bioma; nas lavouras, a chuva da cidade também conta.
static func fator(c: Cidade, t: Dictionary, bioma: int) -> float:
	var f := Catalogo.rendimento(t, bioma)
	if t.get("lavoura", false):
		var mm := clima(c).y
		if mm < Config.numero("lavoura", "chuva_seca_mm"):
			f *= Config.numero("lavoura", "fator_seco")
		elif mm >= Config.numero("lavoura", "chuva_boa_mm"):
			f *= Config.numero("lavoura", "fator_chuvoso")
	return f


## Biomas com área livre onde o tipo cabe, do que mais rende ao que menos.
static func biomas(c: Cidade, t: Dictionary) -> Array[int]:
	var lista: Array[int] = []
	for b in Biomas.QUANTIDADE:
		var a := areas(c, b)
		if Catalogo.rendimento(t, b) > 0.0 and a.x > a.y:
			lista.append(b)
	lista.sort_custom(func(a: int, b: int) -> bool: return fator(c, t, a) > fator(c, t, b))
	return lista


## O melhor lugar livre: { bioma, vaga, fator }; {} = não cabe.
static func melhor(c: Cidade, t: Dictionary) -> Dictionary:
	if fora_do_clima(c, t) != "":
		return {}
	if t.has("terrenos"):
		var lista := biomas(c, t)
		return {} if lista.is_empty() else { "bioma": lista[0], "vaga": "", "fator": fator(c, t, lista[0]) }
	if t.has("agua"):
		for agua: String in (["costa", "rio"] if t.agua == "agua" else [t.agua]):
			var v := vagas_agua(c, agua)
			if v.x > v.y:
				return { "bioma": -1, "vaga": agua, "fator": 1.0 }
		return {}
	if t.has("jazida"):
		var v := Riqueza.vagas(c, t.jazida)
		return {} if v.x <= v.y else { "bioma": -1, "vaga": t.jazida, "fator": Riqueza.fator(c, t.jazida) }
	return { "bioma": -1, "vaga": "", "fator": 1.0 }


## Por que não cabe (quando melhor() é vazio).
static func motivo(c: Cidade, t: Dictionary) -> String:
	var clima_ruim := fora_do_clima(c, t)
	if clima_ruim != "":
		return clima_ruim
	if t.has("agua"):
		return "precisa de vaga livre de %s (1 vaga a cada %d células)" % [NOME_AGUA[t.agua],
			int(Config.numero("areas", "celulas_por_vaga_agua"))]
	if t.has("jazida"):
		var v := Riqueza.vagas(c, t.jazida)
		var nome: String = Catalogo.geral("minerios")[t.jazida]
		if v.x == 0:
			return "as terras da cidade não têm %s que dê mina (costuma haver em %s)" % [nome, _terrenos_do_minerio(t.jazida)]
		return "as terras de %s da cidade já têm %d mina(s), o máximo; conquiste mais terra com %s" % [nome, v.y, nome]
	return "sem área livre que sirva"


## Onde o tipo cabe, para o jogador. Ex.: "Floresta, Colinas" / "margem de rio".
static func onde_cabe(t: Dictionary) -> String:
	if t.has("agua"):
		return NOME_AGUA[t.agua]
	if t.has("jazida"):
		return "terras com %s (%s)" % [Catalogo.geral("minerios")[t.jazida], _terrenos_do_minerio(t.jazida)]
	var nomes: Array[String] = []
	for b in Biomas.QUANTIDADE:
		if Catalogo.rendimento(t, b) > 0.0:
			nomes.append(Biomas.nome(b))
	return ", ".join(nomes) if not nomes.is_empty() else "dentro da cidade"


# Os terrenos onde o minério mais aparece, do mais ao menos (ex.: "Montanhas, Colinas").
static func _terrenos_do_minerio(minerio: String) -> String:
	var terrenos: Dictionary = Catalogo.riqueza(minerio).terrenos
	var chaves := terrenos.keys().filter(func(k: String) -> bool: return float(terrenos[k]) >= 0.5)
	chaves.sort_custom(func(a: String, b: String) -> bool: return float(terrenos[a]) > float(terrenos[b]))
	var nomes: Array[String] = []
	for k: String in chaves:
		nomes.append(Biomas.nome(Biomas.CHAVE_TERRENO.find(k)).to_lower())
	if float(Catalogo.riqueza(minerio).rio) >= 0.5:
		nomes.append("margem de rio")
	return ", ".join(nomes)
