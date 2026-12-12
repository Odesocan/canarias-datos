suppressPackageStartupMessages({
  library(dplyr)
  library(glue)
  library(ineapir)
  library(janitor)
  library(purrr)
  library(readr)
  library(readxl)
  library(tidyr)
})

download_ine_workbook <- function(url) {
  destfile <- tempfile(fileext = ".xlsx")
  utils::download.file(url, destfile = destfile, mode = "wb", quiet = TRUE)
  destfile
}

read_ine_sheet2 <- function(url) {
  path <- download_ine_workbook(url)
  on.exit(unlink(path), add = TRUE)
  suppressMessages(readxl::read_excel(path, sheet = 2))
}

# Las hojas del INE (Indicadores de Calidad de Vida, Encuesta de Condiciones de
# Vida) son ANUALES y no tocan los precios de Idealista. Una caída o un
# mantenimiento de ine.es no debe impedir que se actualicen los precios, así que
# si la descarga falla (tras reintentar) se reutiliza el RDS de la última
# extracción buena. Se avisa de forma visible: esas columnas quedan con datos del
# año anterior hasta que el INE vuelva a responder. Si no hay RDS previo no hay
# con qué sustituir el dato y sí se detiene.
read_ine_or_previous <- function(cfg, dataset_name, reader, intentos = 2, espera = 10) {
  for (intento in seq_len(intentos)) {
    resultado <- tryCatch(reader(), error = function(e) e)
    if (!inherits(resultado, "error")) {
      return(list(datos = resultado, reutilizado = FALSE))
    }

    motivo <- substr(gsub("\\s+", " ", conditionMessage(resultado)), 1, 200)
    log_event("WARN", glue("{dataset_name}: fallo al descargar del INE (intento {intento}/{intentos}): {motivo}"))
    if (intento < intentos) Sys.sleep(espera)
  }

  previous_path <- file.path(cfg$extraction_dir, paste0(dataset_name, ".rds"))
  if (!file.exists(previous_path)) {
    stop(
      glue("{dataset_name}: el INE no responde y no hay RDS previo en {previous_path}"),
      call. = FALSE
    )
  }

  log_event("WARN", glue("{dataset_name}: se reutiliza el RDS previo porque el INE no responde"))
  list(datos = readRDS(previous_path), reutilizado = TRUE)
}

read_raw_or_previous_price <- function(cfg, raw_name, dataset_name) {
  raw_path <- cfg$raw_files[[raw_name]]
  if (!is.null(raw_path) && file.exists(raw_path)) {
    return(suppressMessages(readr::read_csv(raw_path, show_col_types = FALSE)))
  }

  previous_path <- file.path(cfg$extraction_dir, paste0(dataset_name, ".rds"))
  if (file.exists(previous_path)) {
    log_event("WARN", glue("{dataset_name}: sin raw nuevo; se reutiliza RDS previo"))
    return(readRDS(previous_path))
  }

  stop(
    glue("{dataset_name}: no hay raw nuevo ni RDS previo en {previous_path}"),
    call. = FALSE
  )
}

run_extraccion <- function(cfg) {
  log_event("INFO", "Iniciando extracción")
  assert_raw_inputs(cfg)

  raw_prices <- list(
    precio_venta_historico = read_raw_or_previous_price(cfg, "venta_historico", "precio_venta_historico"),
    precio_venta_mensual = read_raw_or_previous_price(cfg, "venta_mensual", "precio_venta_mensual"),
    precio_alquiler_historico = read_raw_or_previous_price(cfg, "alquiler_historico", "precio_alquiler_historico"),
    precio_alquiler_mensual = read_raw_or_previous_price(cfg, "alquiler_mensual", "precio_alquiler_mensual")
  )

  ine_readers <- list(
    gasto_elevado = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D125_ICV_geo_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=73%2F135%2F125_ICV_geo_24.xlsx&ssbinary=true"),
    gasto_elevado_gen = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D125_ICV_indiv_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=708%2F233%2F125_ICV_indiv_24.xlsx&ssbinary=true"),
    dif_finmes = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D121_ICV_geo_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=69%2F681%2F121_ICV_geo_24.xlsx&ssbinary=true"),
    dif_finmes_gen = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D121_ICV_indiv_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=960%2F647%2F121_ICV_indiv_24.xlsx&ssbinary=true"),
    espacio_insuf = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D124_ICV_geo_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=584%2F527%2F124_ICV_geo_24.xlsx&ssbinary=true"),
    espacio_insuf_gen = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D124_ICV_indiv_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=259%2F593%2F124_ICV_indiv_24.xlsx&ssbinary=true"),
    retrasos_pagos = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D133_ICV_geo_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=614%2F16%2F133_ICV_geo_24.xlsx&ssbinary=true"),
    retrasos_pagos_gen = function() read_ine_sheet2("https://www.ine.es/ss/Satellite?blobcol=urldata&blobheader=Unknown+format&blobheadername1=Content-Disposition&blobheadervalue1=attachment%3B+filename%3D133_ICV_indiv_24.xlsx&blobkey=urldata&blobtable=MungoBlobs&blobwhere=417%2F46%2F133_ICV_indiv_24.xlsx&ssbinary=true"),
    hogares_mono = function() {
      hogares_path <- tempfile(fileext = ".csv")
      on.exit(unlink(hogares_path), add = TRUE)
      utils::download.file(
        "https://www.ine.es/jaxi/files/_px/es/csv_bdsc/t20/p274/serie/def/p02/l0/02015.csv_bdsc?nocab=1",
        destfile = hogares_path,
        mode = "wb",
        quiet = TRUE
      )
      suppressMessages(readr::read_csv2(hogares_path, show_col_types = FALSE))
    },
    salario_mediano = function() ineapir::get_data_table(idTable = 28191, tip = "A", unnest = TRUE)
  )

  ine_results <- purrr::imap(ine_readers, function(reader, dataset_name) {
    read_ine_or_previous(cfg, dataset_name, reader)
  })
  datasets <- c(raw_prices, purrr::map(ine_results, "datos"))

  reutilizados <- names(ine_results)[purrr::map_lgl(ine_results, "reutilizado")]
  if (length(reutilizados) > 0) {
    aviso <- glue(
      "{length(reutilizados)} de {length(ine_results)} datasets del INE se han reutilizado de la ",
      "extracción anterior porque ine.es no respondió: {paste(reutilizados, collapse = ', ')}. ",
      "Los precios de Idealista sí están actualizados; esas columnas no."
    )
    log_event("WARN", aviso)
    # Anotación visible en el resumen de la ejecución de GitHub Actions.
    if (nzchar(Sys.getenv("GITHUB_ACTIONS"))) {
      cat("::warning title=Vivienda: datos del INE reutilizados::", aviso, "\n", sep = "")
    }
  }

  save_named_rds(datasets, cfg$extraction_dir)
  log_event("OK", glue("Extracción completada: {length(datasets)} datasets"))

  invisible(datasets)
}
