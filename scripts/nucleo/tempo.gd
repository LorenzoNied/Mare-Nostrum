# tempo.gd — o relógio do jogo: conta os dias e guarda a velocidade
# (pausa, 1x, 2x, 4x). A cada quadro avisa quantos segundos de jogo
# passaram (tique), cortando exatamente na virada do dia. Se o computador
# não der conta, o dia demora mais em vez de o jogo travar: passa no máximo
# um dia por quadro. Fica sempre carregado (autoload).
extends Node

## Passaram "segundos" de jogo (0 na pausa). Nunca atravessa a virada do dia.
signal tique(segundos: float)
## Começou um dia novo.
signal dia_passou(dia: int)
## Pausou ou mudou a velocidade.
signal velocidade_mudou

const VELOCIDADES: Array[int] = [0, 1, 2, 4]

var dia := 1
var velocidade := 1

var _segundos_por_dia := Config.numero("tempo", "segundos_por_dia")
var _acumulado := 0.0


func _process(delta: float) -> void:
	avancar(delta * velocidade)


## Anda "segundos" de jogo (os testes chamam direto).
func avancar(segundos: float) -> void:
	var ate_virar := _segundos_por_dia - _acumulado
	if segundos >= ate_virar:
		tique.emit(ate_virar)
		_acumulado = 0.0
		dia += 1
		dia_passou.emit(dia)
		segundos = minf(segundos - ate_virar, _segundos_por_dia * 0.999)
	_acumulado += segundos
	tique.emit(segundos)


## Quantos segundos (de jogo) faltam para o próximo dia.
func falta_para_virar() -> float:
	return _segundos_por_dia - _acumulado


func definir_velocidade(v: int) -> void:
	velocidade = v
	velocidade_mudou.emit()


func reiniciar() -> void:
	dia = 1
	_acumulado = 0.0
	definir_velocidade(1)
