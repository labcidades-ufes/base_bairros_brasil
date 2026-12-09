#!/usr/bin/env Rscript
# ==============================================================================
# PRÉ-PROCESSAMENTO — BASE BAIRROS BRASIL (Silver)
# Lê bronze, padroniza o schema e aplica o portão de qualidade da silver.
# Qualquer verificação que falhe encerra com quit(status = 1) — [G-8.1].
# Limiares declarados em metadados.yml (qualidade) — [G-8.2].
# Entrada:  bronze/base_bairros_brasil/raw_bairros_YYYYMMDD.parquet
# Saída:    silver/base_bairros_brasil/silver_bairros_YYYYMMDD.parquet
# ==============================================================================
library(dplyr)
library(stringr)
library(glue)
source("utils.R")
Sys.setlocale("LC_ALL", "C.UTF-8")

# DF e TO não têm shapefile de bairros no Censo 2022 (ver metadados.yml)
UFS_ESPERADAS <- c("AC","AL","AM","AP","BA","CE","ES","GO","MA","MG","MS","MT",
                   "PA","PB","PE","PI","PR","RJ","RN","RO","RR","RS","SC","SE","SP")

# ------------------------------------------------------------------------------
# 1. LEITURA DO BRONZE
# ------------------------------------------------------------------------------
read_from_minio_duckdb <- function() {
  cat("[PRE_PROCESSAMENTO] Lendo bronze...\n")
  tryCatch({
    dados <- read_latest_parquet_from_minio("bronze/base_bairros_brasil/")
    if (is.null(dados)) stop("Nenhum arquivo bronze encontrado em bronze/base_bairros_brasil/.")
    dados
  }, error = function(e) {
    cat("[PRE_PROCESSAMENTO] Erro ao ler bronze:", conditionMessage(e), "\n")
    quit(status = 1)
  })
}

# ------------------------------------------------------------------------------
# 2. PADRONIZAÇÃO
# ------------------------------------------------------------------------------
process_data <- function(data) {
  tryCatch({
    cat(glue("[PRE_PROCESSAMENTO] {nrow(data)} bairros recebidos do bronze.\n"))

    as_tibble(data) |>
      transmute(
        cd_bairro        = as.character(CD_BAIRRO),
        nm_bairro_raw    = as.character(NM_BAIRRO),
        cd_municipio     = as.character(CD_MUN),
        nm_municipio_raw = as.character(NM_MUN),
        cd_distrito      = as.character(CD_DIST),
        nm_distrito_raw  = as.character(NM_DIST),
        sigla_uf         = as.character(sigla_uf),
        ano_censo        = as.integer(ano_censo),
        geometry_wkt     = as.character(geometry_wkt),
        data_coleta      = as.character(data_coleta)
      )
  }, error = function(e) {
    # Coluna ausente aqui = mudança de layout da fonte — §8.3
    cat("[PRE_PROCESSAMENTO] Erro:", conditionMessage(e), "\n")
    quit(status = 1)
  })
}

# ------------------------------------------------------------------------------
# 3. PORTÃO DE QUALIDADE (silver)
# ------------------------------------------------------------------------------
validate_data <- function(registros, n_bronze) {
  falhas <- character(0)

  # Completude: todas as UFs esperadas presentes
  ufs_faltando <- setdiff(UFS_ESPERADAS, unique(registros$sigla_uf))
  if (length(ufs_faltando) > 0) {
    falhas <- c(falhas, glue("UFs esperadas ausentes: {paste(ufs_faltando, collapse = ', ')}"))
  }

  # Completude: chave e geometria sem nulo
  sem_chave <- sum(is.na(registros$cd_bairro) | str_trim(registros$cd_bairro) == "")
  if (sem_chave > 0) falhas <- c(falhas, glue("{sem_chave} registros sem cd_bairro"))

  sem_geometry <- registros |> filter(is.na(geometry_wkt) | str_trim(geometry_wkt) == "")
  if (nrow(sem_geometry) > 0) {
    falhas <- c(falhas, glue("{nrow(sem_geometry)} bairros sem geometry_wkt"))
    sem_geometry |> count(sigla_uf, name = "n_sem_geom") |> print()
  }

  # Unicidade: cd_bairro é a chave declarada
  duplicatas <- registros |> count(cd_bairro) |> filter(n > 1)
  if (nrow(duplicatas) > 0) {
    falhas <- c(falhas, glue("{nrow(duplicatas)} cd_bairro duplicados"))
    print(head(duplicatas, 20))
  }

  # Conformidade: código de município com 7 dígitos
  mun_invalido <- sum(!str_detect(registros$cd_municipio, "^[0-9]{7}$"), na.rm = TRUE) +
                  sum(is.na(registros$cd_municipio))
  if (mun_invalido > 0) falhas <- c(falhas, glue("{mun_invalido} cd_municipio fora do padrão de 7 dígitos"))

  # Conformidade: encoding (caractere de substituição)
  encoding_suspeito <- registros |>
    filter(str_detect(nm_bairro_raw, "\ufffd") | str_detect(nm_municipio_raw, "\ufffd"))
  if (nrow(encoding_suspeito) > 0) {
    falhas <- c(falhas, glue("{nrow(encoding_suspeito)} registros com encoding inválido"))
    encoding_suspeito |> count(sigla_uf, name = "n") |> print()
  }

  # Coerência entre camadas: nenhuma linha perdida no pré-processamento
  if (nrow(registros) != n_bronze) {
    falhas <- c(falhas, glue("silver ({nrow(registros)}) difere do bronze ({n_bronze})"))
  }

  if (length(falhas) > 0) {
    cat("[PRE_PROCESSAMENTO] Portão de qualidade REPROVADO:\n")
    cat(paste0("  - ", falhas, "\n"), sep = "")
    quit(status = 1)
  }

  cat(glue("[PRE_PROCESSAMENTO] Portão de qualidade OK: {nrow(registros)} bairros | ",
           "{n_distinct(registros$sigla_uf)}/{length(UFS_ESPERADAS)} UFs esperadas\n"))
  invisible(registros)
}

# ------------------------------------------------------------------------------
# 4. SALVAR SILVER
# ------------------------------------------------------------------------------
save_to_minio_duckdb <- function(data) {
  tryCatch({
    filepath <- sprintf("silver/base_bairros_brasil/silver_bairros_%s.parquet", format(Sys.time(), "%Y%m%d"))
    cat(glue("[PRE_PROCESSAMENTO] Salvando em: {filepath}\n"))
    write_parquet_to_minio(data, filepath)
    filepath
  }, error = function(e) {
    cat("[PRE_PROCESSAMENTO] Erro ao salvar:", conditionMessage(e), "\n")
    quit(status = 1)
  })
}

bronze <- read_from_minio_duckdb()
silver <- process_data(bronze)
validate_data(silver, nrow(bronze))
saida  <- save_to_minio_duckdb(silver)
cat("[PRE_PROCESSAMENTO] Finalizado:", saida, "\n")
