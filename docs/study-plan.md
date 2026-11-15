# Roteiro científico

Defina se o objetivo é comparar formulações/lotes, estudar cinética ou desenvolver método discriminativo. Registre tipo de liberação, princípio ativo, dose, solubilidade e contexto biofarmacêutico. Não transfira automaticamente critérios entre liberação imediata e modificada.

## Planejamento

1. Defina previamente aparato, meio, condições sink, agitação, volume, temperatura, tempos e unidades.
2. Documente lotes, preparo, calibração, método analítico, estabilidade e filtros.
3. Preserve concentrações brutas, diluições e volumes retirados/reposicionados. Esta versão recebe porcentagem corrigida.
4. Escolha critérios antes de observar o resultado e justifique exclusões.
5. Examine unidades, variabilidade e anomalias antes de interpretar médias.

## Próximas etapas

A versão 1.0.0 oferece interface Shiny, cinética por unidade, comparação com referência externa e propagação analítica opcional; veja os métodos e o guia de uso. Após definir o desenho real, avaliar importação de planilhas, platô livre, efeitos mistos e robustez em dados experimentais. Higuchi e Korsmeyer–Peppas precisam de justificativa da região de ajuste e não são aplicados automaticamente.

## Referências iniciais

- Moore JW, Flanner HH. Mathematical comparison of dissolution profiles. Pharmaceutical Technology. 1996;20(6):64–74.
- FDA. [Dissolution Testing of Immediate Release Solid Oral Dosage Forms](https://www.fda.gov/regulatory-information/search-fda-guidance-documents/dissolution-testing-immediate-release-solid-oral-dosage-forms), 1997. Conferir aplicabilidade e atualizações.
- EMA. [Guideline on the investigation of bioequivalence](https://www.ema.europa.eu/en/investigation-bioequivalence-scientific-guideline). Consultar versão e apêndices pertinentes.
- ANVISA. [Legislação](https://www.gov.br/anvisa/pt-br/assuntos/regulamentacao/legislacao). Identificar a norma vigente para o produto e objetivo antes de definir critérios.
- Costa P, Sousa Lobo JM. Modeling and comparison of dissolution profiles. European Journal of Pharmaceutical Sciences. 2001;13(2):123–133. [DOI](https://doi.org/10.1016/S0928-0987(01)00095-1).

A implementação não afirma cumprir integralmente essas fontes. A seleção por 85% é conservadora e explícita no README; o bootstrap é percentil exploratório, sem regra regulatória de aceitação.
