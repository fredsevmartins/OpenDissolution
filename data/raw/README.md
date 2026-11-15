# Dados brutos simulados

Gerados por `Rscript scripts/generate_raw_example.R` a partir do cenário próximo em `data/example_profiles.csv`. São sinais sintéticos, sem ensaio de laboratório.

## Padrões: calibration.csv

| Coluna | Unidade/significado |
|---|---|
| `concentration_mg_ml` | Concentração conhecida em mg/mL |
| `replicate` | Leitura simulada do padrão (três por nível) |
| `signal` | Sinal analítico em unidades de absorbância (UA) |

São 18 leituras em seis níveis. A relação geradora tem intercepto 0,012 UA e inclinação 24 UA·mL/mg; perturbações balanceadas de −0,0004, 0 e +0,0004 UA. O ajuste mantém o intercepto livre.

## Amostras: samples.csv

| Coluna | Unidade/significado |
|---|---|
| `product`, `batch`, `unit` | Identificação do produto, lote e unidade |
| `time_min` | Minutos |
| `signal` | Sinal da alíquota após preparo, em UA |
| `dilution_factor` | Multiplicador total para voltar à concentração do vaso; ≥1 |
| `sample_volume_ml` | Volume retirado nesta coleta, em mL |
| `vessel_volume_ml` | Volume constante do vaso, em mL |
| `dose_mg` | Dose nominal por unidade, em mg |
| `sampling_mode` | Deve ser `replacement`: reposição imediata por meio sem fármaco |

São 192 linhas, 24 unidades e oito tempos. Volume 900 mL, dose 100 mg, retiradas de 5 mL por tempo positivo. O zero é condição inicial sem retirada. Diluição 5 até 10 min e 10 nos tempos posteriores. Uma pequena perturbação determinística é aplicada ao sinal positivo.

O modo sem reposição não é suportado. Não extrapole a curva para sinais fora da faixa e não trate uma réplica de leitura como unidade experimental independente. Veja [o relatório completo](../../examples/raw-concentrations.qmd) para equações, hipóteses e limitações.
