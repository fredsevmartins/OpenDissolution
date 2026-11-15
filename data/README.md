# Dados

Cada arquivo contém **192 observações inteiramente simuladas**, dois produtos fictícios, 12 unidades por produto e oito tempos:

| Arquivo | Teste simulado |
|---|---|
| `example_profiles.csv` | Velocidade próxima da referência |
| `example_slow.csv` | Liberação mais lenta |
| `example_variable.csv` | Maior dispersão entre unidades |

A referência é idêntica nos três arquivos. Os identificadores de lote começam com `SIM-`; não identificam medicamentos reais. Os tempos são 0, 5, 10, 15, 20, 30, 45 e 60 minutos.

Geração reproduzível em `scripts/generate_example.R`, semente 20261115, usando curvas de Weibull com variação individual de escala, forma e platô. A simulação não inclui ruído analítico adicional. Os parâmetros e as distribuições estão no [relatório demonstrativo](../examples/demonstration.qmd).

A variabilidade é construída e não foi calibrada em experimento real. Os resultados não são evidência de desempenho de medicamento. A entrada espera porcentagens acumuladas corrigidas, não concentrações brutas.
