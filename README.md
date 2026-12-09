# base_bairros_brasil

Pipeline de coleta e padronização da malha oficial de bairros do Brasil, extraída dos
shapefiles do Censo Demográfico 2022 publicados pelo IBGE. Cobre todas as UFs com malha
publicada e preserva a geometria dos bairros na camada silver.

Submódulo do [Data Lake do Lab Cidades UFES](https://github.com/labcidades-ufes/datalake),
montado em `dags/base_bairros_brasil/`. Instalação, build e convenções estão na
[Wiki do Data Lake](https://github.com/labcidades-ufes/datalake/wiki).

| | |
| --- | --- |
| **Ficha da base** | [`metadados.yml`](metadados.yml): curador, estado, classificação, regras de qualidade, dependências e limitações |
| **Dicionário de dados** | [`docs/dicionario.md`](docs/dicionario.md) |
| **DAG** | `base_bairros_brasil` |
| **Estado** | homologação |
| **Classificação** | pública (todas as camadas) |

## Estrutura

```
base_bairros_brasil/
├── base_bairros_brasil.py          # DAG do Airflow
├── metadados.yml                   # ficha da base (Governança §7.1)
├── docs/dicionario.md              # dicionário silver e gold (Governança §7.2)
├── coleta/                         # geoftp do IBGE (HTTP) → bronze
│   ├── Dockerfile
│   └── coleta_bairros.R
├── pre_processamento/              # bronze → silver + portão de qualidade
│   ├── Dockerfile
│   └── pre_processamento_bairros.R
└── processamento/                  # silver → gold
    ├── Dockerfile
    └── processamento_bairros.R
```

As imagens geradas pelo `make build-dags` são `base_bairros_brasil-coleta`,
`base_bairros_brasil-pre_processamento` e `base_bairros_brasil-processamento`, todas
derivadas de `utils-r_duckdb` (ver [Sistema de Build](https://github.com/labcidades-ufes/datalake/wiki/Sistema-de-Build)).

## Fluxo e saídas

| Etapa | Task | Saída no MinIO |
| --- | --- | --- |
| Coleta | `coleta_base_bairros_brasil` | `bronze/base_bairros_brasil/raw_bairros_<AAAAMMDD>.parquet` |
| Pré-processamento | `pre_processamento_base_bairros_brasil` | `silver/base_bairros_brasil/silver_bairros_<AAAAMMDD>.parquet` |
| Processamento | `processamento_base_bairros_brasil` | `gold/base_bairros_brasil/gold_bairros_<AAAAMMDD>.parquet` |

- **Bronze**: atributos dos shapefiles de todas as UFs empilhados, com geometria convertida
  para WKT e metadados de coleta (`sigla_uf`, `ano_censo`, `data_coleta`).
- **Silver**: schema padrão, encoding validado e geometria preservada em `geometry_wkt`.
- **Gold**: texto padronizado em maiúsculas sem acento, sem geometria (use a silver para
  análise espacial).

## Detecção automática de versão

A coleta testa os anos de Censo em `ANOS_CANDIDATOS` por requisição HEAD no geoftp do IBGE (HTTP) e
usa o mais recente disponível. Quando o IBGE publicar a malha de bairros do próximo Censo,
basta acrescentar o ano ao vetor. Mudar o ano do Censo é **revisão histórica** e deve ser
registrada no histórico da ficha.

## Portão de qualidade

A coleta tenta cada UF até 3 vezes (timeout de 180 s por download) e falha se o ES não
for baixado, porque a `turismo_serra` depende dele.

O pré-processamento interrompe a DAG (`quit(status = 1)`) se qualquer verificação falhar,
conforme `[G-8.1]`. As regras e suas justificativas estão em `metadados.yml` → `qualidade`:
as 25 UFs esperadas presentes, `cd_bairro` e `geometry_wkt` preenchidos, `cd_bairro` único,
`cd_municipio` com 7 dígitos, ausência de caractere de encoding inválido (`\ufffd`) e
contagem da silver igual à do bronze.

## Encoding

Os shapefiles do Censo 2022 vêm em UTF-8. A coleta lê sem forçar encoding (`st_read()`
padrão) e nenhuma recodificação é aplicada no pipeline.

## Fonte oficial

[FTP Malhas Censo 2022 — IBGE](https://geoftp.ibge.gov.br/organizacao_do_territorio/malhas_territoriais/malhas_de_setores_censitarios__divisoes_intramunicipais/)
