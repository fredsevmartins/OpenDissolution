# Estudo demonstrativo de dissolução

Este exemplo acompanha o percurso completo: pergunta científica → dados simulados → validação → perfis → condições de f₂ → incerteza → cinética → discussão. **Não há dados de laboratório ou medicamento comercial.**

## Material disponível

O [segundo estudo, do sinal à porcentagem](raw-concentrations.qmd), cobre calibração, diluições e correção de amostragem, com [HTML pronto](raw-concentrations.html) e [dados brutos documentados](../data/raw/README.md). Execute `Rscript scripts/run_raw_example.R` e `quarto render examples/raw-concentrations.qmd` a partir da raiz.

- [Relatório completo em HTML](demonstration.html): baixe com o botão **Raw/Download** do GitHub e abra no navegador. Gráficos e estilos estão incorporados; a visualização não depende de um servidor.
- [Fonte Quarto](demonstration.qmd): método, código, resultados calculados e discussão.
- [Síntese numérica](results.csv): precisão completa, tempos usados, intervalo bootstrap e condições verificadas.
- [Figura comparativa](figures/profiles.png): visão dos três cenários.

![Perfis de dissolução simulados](figures/profiles.png)

## Resultados que o exemplo permite discutir

| Cenário | f₁ | f₂ | Intervalo bootstrap percentil de 95% para f₂ | Condições verificadas |
|---|---:|---:|---|---|
| Perfis próximos | 4,21 | 78,43 | 67,57–95,15 | Atendidas |
| Teste mais lento | 36,83 | 32,71 | 31,23–34,31 | Atendidas |
| Alta variabilidade | 8,27 | 62,54 | 38,59–87,97 | Não atendidas: CV elevado |

Os tempos usados para os fatores são 5, 10, 15, 20 e 30 minutos nos três cenários. Os ajustes cinéticos usam todos os sete tempos positivos. A referência é compartilhada entre cenários, portanto não são três experimentos independentes.

No cenário próximo, as médias diferem pouco em relação ao cenário lento. No cenário variável, o valor pontual do f₂ excede 50, mas a verificação de CV falha: sua interpretação convencional fica limitada. O intervalo bootstrap é exploratório em todos os casos e não constitui aceitação regulatória.

## Reproduzir

Na raiz do repositório, com R ≥ 4.2:

```sh
# Regenera os três CSVs com a semente documentada:
Rscript scripts/generate_example.R
# Valida fórmulas, exportação e comportamento dos cenários:
Rscript tests/run_tests.R
# Gera tabelas, PDFs, figura e síntese:
Rscript scripts/run_example.R
```

Para o HTML, instale Quarto e execute no R `install.packages(c("knitr", "rmarkdown"))`. Depois:

```sh
quarto render examples/demonstration.qmd
```

O script atualiza `examples/results.csv` e `examples/figures/profiles.png`. A renderização atualiza `examples/demonstration.html`. São os artefatos demonstrativos deliberadamente versionados; os arquivos extensos de cada análise ficam em `outputs/demonstration/`, ignorados pelo Git.

O GitHub Actions verifica a reprodução dos dados, executa os testes, renderiza os relatórios e disponibiliza o pacote de resultados como artefato **dissolution-demonstration** em cada execução bem-sucedida. Consulte [Actions](https://github.com/fredsevmartins/OpenDissolution/actions).

## Rastreabilidade e limites

A geração usa semente 20261115, Mersenne–Twister e curvas de Weibull por unidade, com variação em escala, forma e platô. O bootstrap usa semente 2026 e 2.000 reamostragens de unidades completas. Não há ruído analítico adicional ou correção de retiradas nesta simulação; a variável de entrada já é porcentagem acumulada.

Cada pasta de resultados contém `validated_input.csv`, `input_provenance.csv`, `comparison_times.csv`, tabelas de cinética, resíduos e `session-info.txt`. O HTML registra hashes MD5 das entradas e o ambiente usado na renderização. Hashes identificam arquivos, não validam sua qualidade científica.

Esses cenários ilustram comportamentos esperados por construção. Não estimam taxas de erro, poder estatístico, risco clínico ou desempenho regulatório. As referências e a discussão completa estão no relatório; o [roteiro científico](../docs/study-plan.md) orienta a transição para um protocolo real.
