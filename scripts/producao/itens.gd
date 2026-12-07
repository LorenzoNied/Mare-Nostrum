# itens.gd — atalhos para os itens do producao.cfg: o nome que o jogador vê,
# os pontos de comida e a ordem em que o povo come.
class_name Itens


static func nome(item: String) -> String:
	return Catalogo.item(item).get("nome", item)


## Pontos de comida de 1 unidade (0 = não é comida).
static func pontos(item: String) -> float:
	return float(Catalogo.item(item).get("comida", 0.0))


## O povo come nesta ordem (comida pronta antes; trigo por último).
static func ordem_de_comer() -> Array:
	return Catalogo.geral("ordem_de_comer")
