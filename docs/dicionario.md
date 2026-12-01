# Dicionário de dados — base_bairros_brasil

Dicionário das tabelas silver e gold, conforme a §7.2 da
[Governança de Dados](https://github.com/labcidades-ufes/datalake/wiki/Governanca-de-Dados#72-dicionário-de-dados).
Nenhuma coluna carrega dado pessoal.

Alterar nome, tipo ou significado de uma coluna é **ruptura de contrato** e exige aviso de
30 dias aos consumidores listados em `metadados.yml` ([G-14.1]).

---

## silver — `silver/base_bairros_brasil/silver_bairros_<AAAAMMDD>.parquet`

Granularidade: um registro por bairro do Censo. Chave: `cd_bairro`.

| Coluna | Tipo | Nulo | Domínio / unidade | Descrição |
| --- | --- | --- | --- | --- |
| `cd_bairro` | texto | não | código IBGE do bairro | Código oficial do bairro, conforme o shapefile do Censo (`CD_BAIRRO`). Único na tabela. |
| `nm_bairro_raw` | texto | sim | — | Nome do bairro exatamente como publicado pelo IBGE (`NM_BAIRRO`), em UTF-8. |
| `cd_municipio` | texto | não | 7 dígitos | Código IBGE do município (`CD_MUN`). |
| `nm_municipio_raw` | texto | sim | — | Nome do município como publicado (`NM_MUN`). |
| `cd_distrito` | texto | sim | código IBGE do distrito | Código do distrito (`CD_DIST`). |
| `nm_distrito_raw` | texto | sim | — | Nome do distrito como publicado (`NM_DIST`). |
| `sigla_uf` | texto | não | sigla de UF (25 valores; sem DF e TO) | UF do shapefile de origem. Derivada do nome do arquivo baixado. |
| `ano_censo` | inteiro | não | ano | Ano do Censo cuja malha foi coletada (hoje 2022). |
| `geometry_wkt` | texto | não | WKT (polígono/multipolígono) | Geometria do bairro em WKT, no sistema de referência publicado pelo IBGE (SIRGAS 2000). O WKT **não carrega o CRS**: ao reconstruir com `sf::st_as_sfc()`, declare o CRS explicitamente. |
| `data_coleta` | texto | não | `AAAAMMDD` | Data da execução da coleta que gerou o registro. |

## gold — `gold/base_bairros_brasil/gold_bairros_<AAAAMMDD>.parquet`

Granularidade: um registro por bairro do Censo. Chave: `cd_bairro`. Ordenada por
`sigla_uf`, `nome_municipio`, `nome_bairro`. Sem geometria — para análise espacial, use a
silver.

| Coluna | Tipo | Nulo | Domínio / unidade | Descrição |
| --- | --- | --- | --- | --- |
| `cd_bairro` | texto | não | código IBGE do bairro | Igual à silver. |
| `nome_bairro` | texto | sim | maiúsculas, sem acento | **Derivada:** `nm_bairro_raw` → transliteração Latin-ASCII → maiúsculas → espaços colapsados. Para joins por nome. |
| `nome_bairro_original` | texto | sim | — | Igual a `nm_bairro_raw` da silver. |
| `cd_municipio` | texto | não | 7 dígitos | Igual à silver. |
| `nome_municipio` | texto | sim | maiúsculas, sem acento | **Derivada** de `nm_municipio_raw`, mesma regra de `nome_bairro`. |
| `cd_distrito` | texto | sim | código IBGE do distrito | Igual à silver. |
| `nome_distrito` | texto | sim | maiúsculas, sem acento | **Derivada** de `nm_distrito_raw`, mesma regra de `nome_bairro`. |
| `sigla_uf` | texto | não | sigla de UF | Igual à silver. |
| `ano_censo` | inteiro | não | ano | Igual à silver. |
