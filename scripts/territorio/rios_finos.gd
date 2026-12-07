# rios_finos.gd — rio de 1 célula entre terras do mesmo reino: o mapa não
# desenha fronteira nem degradê nas margens dele, e o rio parece cortar o
# reino. O rio continua azul e sem dono (só o desenho muda).
class_name RiosFinos
extends RefCounted


## Depois que o reino toma a célula c, marca os rios finos em volta dela que
## ficaram com terras do reino dos dois lados.
static func marcar(donos: Donos, c: Vector2i, reino: int, cidade: int) -> void:
	if not _rio_em_volta(c):
		return
	var janela := Janela.new(c, 2)
	for passo in Janela.EM_VOLTA:
		var r := janela.vizinha(janela.meio, passo)
		if janela.rio_fino(r) and _cercado_pelo_reino(janela, r, reino):
			donos.marcar_rio(janela.celula(r), reino, cidade)


static func _rio_em_volta(c: Vector2i) -> bool:
	for passo in Janela.EM_VOLTA:
		if DadosMapa.dentro(c + passo) and DadosMapa.amostra(c + passo)[2] & DadosMapa.F_RIO:
			return true
	return false


# Toda terra firme em volta do rio é do reino, e há terra em 2 lados ou mais.
static func _cercado_pelo_reino(janela: Janela, r: int, reino: int) -> bool:
	var lados := 0
	for k in Janela.EM_VOLTA.size():
		var n := janela.vizinha(r, Janela.EM_VOLTA[k])
		if n < 0:
			return false
		if janela.terra_firme(n):
			if janela.dono(n) != reino:
				return false
			if k < 4:
				lados += 1
	return lados >= 2
