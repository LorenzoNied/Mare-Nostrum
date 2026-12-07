# formato.gd — escreve números do jeito brasileiro (12.345).
class_name Formato


static func numero(v: float) -> String:
	var s := str(int(roundf(absf(v))))
	var saida := ""
	while s.length() > 3:
		saida = "." + s.substr(s.length() - 3) + saida
		s = s.substr(0, s.length() - 3)
	return ("-" if v < -0.5 else "") + s + saida


## Com até 1 casa decimal e vírgula: 0,5 / 12,5 / 3.
static func decimal(v: float) -> String:
	var arredondado := roundf(v * 10.0) / 10.0
	if is_equal_approx(arredondado, roundf(arredondado)):
		return numero(arredondado)
	return numero(floorf(arredondado)) + "," + str(int(roundf(absf(arredondado) * 10.0)) % 10)
