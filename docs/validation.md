# Evidências de verificação

## Verificação numérica independente

`tests/fixtures/reference_profiles.csv` contém cinco casos sintéticos pequenos: identidade, diferença constante, teste lento, curvas que se cruzam e diferença pequena. Os resultados externos em `reference_results.csv` foram calculados executando **disprofas 0.2.1**, distribuído pelo CRAN, sem copiar seu código para este projeto.

Foi usado `use_ema="ignore"` para comparar os fatores nos **mesmos tempos fornecidos**. Portanto, esta conferência verifica as fórmulas de f₁/f₂, não a equivalência das regras de seleção de tempos ou dos critérios de aplicabilidade. A diferença absoluta foi inferior a 10⁻¹⁰ nos cinco casos. O f₂ do caso com diferença constante de dez pontos é aproximadamente 49,89197.

Fonte: [CRAN disprofas](https://cran.r-project.org/package=disprofas); arquivo original `disprofas_0.2.1.tar.gz`, MD5 `e82abab75a83d01c46a20779bf75c693`. O pacote é dependência apenas da verificação de desenvolvimento, não da interface ou análise.

Para repetir a conferência em um ambiente separado com disprofas 0.2.1 instalado:

```sh
RENV_CONFIG_AUTOLOADER_ENABLED=false Rscript scripts/verify_reference.R
```

O script confere a versão e compara o pacote externo, os valores registrados e os fatores do projeto. Os testes normais usam os valores de referência registrados e não precisam instalar disprofas. Não há alegação de validação com ensaio de laboratório, conjunto clínico ou referência certificada.

## Outras verificações

- Cálculos manuais de f₁/f₂, correção de retiradas e inversão da calibração.
- Rejeição de grades incompletas, duplicações, dados ausentes, extrapolação e protocolos incompatíveis.
- Recuperação de parâmetros em curvas conhecidas e registro de falhas por unidade.
- Reprodução das curvas de origem a partir dos sinais sintéticos, dentro do erro introduzido.
- Propagação de incerteza: caso degenerado sem fontes ativas coincide com o nominal; dose compartilhada preserva dependência temporal; rejeições não são ocultadas; semente reproduzível e RNG da sessão preservado.
- CSV brasileiro e preservação de identificadores como `001`.
- Escape de conteúdo informado pelo usuário no HTML, pacote ZIP, upload, entradas inválidas e invalidação de resultados quando as entradas mudam.

## Como executar

```sh
Rscript tests/run_tests.R
Rscript tests/test_product.R
Rscript tests/test_app.R
```

A automação restaura `renv.lock`, executa os testes, confere os CSVs simulados, verifica os dois caminhos de usuário e renderiza os relatórios Quarto. O resultado remoto da execução, vinculado ao commit, é a evidência final da automação.

Ambiente de referência: Linux, R 4.5.0, Quarto 1.11.9. As dependências R estão em `renv.lock`, gerado a partir dos pacotes instalados. A restauração em instalação limpa é conferida no Actions. Não foi feita homologação de Windows/macOS nem validação regulatória ou metrológica completa.
