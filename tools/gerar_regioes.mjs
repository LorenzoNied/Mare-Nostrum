// gerar_regioes.mjs — refaz só as regiões e estados (assets/mapa/regioes.*)
// a partir do mapa já gerado. O gerar_mapa.mjs também chama isto no fim.
// Uso:  node tools/gerar_regioes.mjs   (~1 min)
import { gerarRegioes } from "./gerador/regioes.mjs";

gerarRegioes();
