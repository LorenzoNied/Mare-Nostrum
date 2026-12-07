# fundacao.gd — calcula o território inicial de uma capital. Ele tem tamanho
# fixo e se espalha como um slime: ocupa as células livres mais próximas sem
# atravessar água nem terreno inabitável. Encostou num rio, escorre pros lados.
class_name Fundacao
extends RefCounted

## Quantas células além do limite a forma continua, para a borda sair suave.
const BORDA := 2.0

var janela: Janela
var celulas := PackedInt32Array()    # números das células do território

var _espalhamento: Espalhamento


static func raio_inicial() -> float:
	return Config.numero("territorio", "raio_inicial_celulas") + 0.5


## Até onde a área pode se esticar a partir da capital, em células.
static func alcance() -> int:
	return ceili(raio_inicial() * Config.numero("territorio", "esticar_maximo"))


func _init(centro: Vector2i) -> void:
	janela = Janela.new(centro, alcance())
	var irregular := Config.numero("territorio", "irregularidade_inicial")
	_espalhamento = Espalhamento.new(janela)
	_espalhamento.preparar(func(i: int) -> float:
		return 1.0 + irregular * Territorio.ruido.get_noise_2dv(janela.celula(i)) if janela.livre(i) else -1.0)
	var raio := raio_inicial()
	_espalhamento.espalhar(roundi(PI * raio * raio), INF, BORDA)
	celulas = _espalhamento.celulas


## Quanto cada célula está dentro da área: acima de 0,5 = dentro, 0 = longe.
## A prévia usa esta rampa para se moldar aos poucos.
func forma() -> PackedFloat32Array:
	var distancia := _espalhamento.distancia
	var limite := _espalhamento.limite
	var f := PackedFloat32Array()
	f.resize(janela.total())
	for i in f.size():
		if distancia[i] < INF:
			f[i] = clampf(0.5 + (limite - distancia[i]) / (2.0 * BORDA), 0.0, 0.48)
	for i in celulas:
		f[i] = clampf(0.5 + (limite - distancia[i]) / (2.0 * BORDA), 0.52, 1.0)
	return f
