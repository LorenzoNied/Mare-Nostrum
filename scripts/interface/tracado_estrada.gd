# tracado_estrada.gd — como uma estrada e um caminho de viagem são
# pintados (no mapa e no minimapa), no estilo de terra batida: um
# acostamento bem fraco, a borda de terra e a crista mais clara no meio,
# com juntas redondas. Nível 1 é trilha clara e fina; 2 e 3, terra batida;
# 4, calçada de pedra. O caminho de uma viagem é um tracejado creme com
# contorno escuro.
class_name TracadoEstrada

## Por nível (0 a 4): [acostamento, borda, crista] e a largura relativa.
const CORES := [
	[Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0)],
	[Color("#786240", 0.10), Color("#ac966c", 0.55), Color("#b8a378", 0.55)],
	[Color("#786240", 0.14), Color("#ac9064", 0.86), Color("#ccb585", 0.86)],
	[Color("#786240", 0.18), Color("#ac9064", 0.92), Color("#ccb585", 0.92)],
	[Color("#5e5440", 0.22), Color("#948b76", 0.95), Color("#b8af98", 0.95)],
]
const LARGURA := [0.0, 0.55, 0.8, 1.0, 1.2]
const ACOSTAMENTO := 2.0    # largura do acostamento (vezes a da borda)
const CRISTA := 0.55        # largura da crista (vezes a da borda)
const TRACO := 6.0          # tracejado do caminho: traço e vão (px de tela)
const VAO := 5.0
const CREME := Color("#f1e6c8")
const CONTORNO := Color("#4a3a22", 0.9)


## Pinta as estradas: "trechos" = [[a, b, nivel], ...] já em posição de
## desenho; "largura" = largura da borda no nível 3.
static func estradas(no: CanvasItem, trechos: Array, largura: float) -> void:
	for camada in 3:   # acostamento de todas, depois bordas, depois cristas
		var fator: float = [ACOSTAMENTO, 1.0, CRISTA][camada]
		for t: Array in trechos:
			var n: int = t[2]
			var cor: Color = CORES[n][camada]
			var w: float = largura * LARGURA[n] * fator
			no.draw_line(t[0], t[1], cor, w)
			no.draw_circle(t[0], w / 2.0, cor)
			no.draw_circle(t[1], w / 2.0, cor)


## Tracejado creme com contorno escuro ao longo dos pontos. "escala" = px
## de tela por unidade de desenho (o traço fica do mesmo tamanho na tela).
static func tracejado(no: CanvasItem, pontos: PackedVector2Array, largura: float, escala: float) -> void:
	if pontos.size() < 2:
		return
	no.draw_polyline(pontos, CONTORNO, largura * 2.0, true)
	var traco := TRACO / escala
	var vao := VAO / escala
	var sobra := 0.0      # quanto do traço (ou vão) atual já foi andado
	var pintando := true
	for k in pontos.size() - 1:
		var a := pontos[k]
		var b := pontos[k + 1]
		var tamanho := a.distance_to(b)
		var andado := 0.0
		while andado < tamanho:
			var falta := (traco if pintando else vao) - sobra
			var passo := minf(falta, tamanho - andado)
			if pintando:
				no.draw_line(a.lerp(b, andado / tamanho), a.lerp(b, (andado + passo) / tamanho), CREME, largura)
			andado += passo
			sobra += passo
			if sobra >= (traco if pintando else vao) - 0.0001:
				sobra = 0.0
				pintando = not pintando
