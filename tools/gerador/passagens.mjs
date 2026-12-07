// passagens.mjs — acha um corredor habitável em cada passo de montanha,
// seguindo o caminho mais baixo e suave entre os dois vales. Devolve os
// corredores como traços: cada faixa troca montanha por colinas neles.
import { KM_CELULA, etapa, lerSecaoCfg } from "./grade.mjs";
import { suavizar } from "./caminho.mjs";
import { FATOR } from "./grade_reduzida.mjs";
import { PASSOS } from "./passos_montanha.mjs";
import { Tracos } from "./tracos.mjs";

export function acharPassagens(altR, caminho) {
  const c = lerSecaoCfg("biomas");
  const raio = Math.max(1, Math.round(c.passagem_busca_km / (FATOR * KM_CELULA)));
  const peso = (i, n) => 1 + Math.max(0, altR[n] - 400) / 150 + Math.abs(altR[n] - altR[i]) / 25;
  const corredores = new Tracos();
  let abertas = 0;
  for (const [nome, ...pontos] of PASSOS) {
    const lista = caminho(pontos, raio, peso);
    if (!lista) { etapa(`  passagem sem caminho: ${nome}`); continue; }
    const p = suavizar(lista, 2);
    for (let k = 0; k + 1 < p.length; k++) corredores.juntar(...p[k], ...p[k + 1], c.passagem_largura_celulas, 0, 0);
    abertas++;
  }
  etapa(`  ${abertas} passagens abertas`);
  return corredores;
}
