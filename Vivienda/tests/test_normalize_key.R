# Prueba de reproducibilidad del agregado provincia -> CCAA de precio_venta.
#
#   Rscript Vivienda/tests/test_normalize_key.R
#
# Debe pasar igual en Linux, macOS y Windows y en cualquier locale (incluido
# LC_ALL=C). Las cadenas con tilde se escriben con escapes \u para que la prueba
# no dependa de la codificación con la que se lea este fichero.
# La ejecuta .github/workflows/vivienda-normalize-key.yml en los tres sistemas.

suppressPackageStartupMessages({
  library(dplyr)
})

resolve_vivienda_root <- function() {
  file_arg <- grep("^--file=", commandArgs(), value = TRUE)
  here <- if (length(file_arg)) dirname(normalizePath(sub("^--file=", "", file_arg[[1]]))) else getwd()
  for (candidate in c(file.path(here, ".."), here, file.path(here, "Vivienda"))) {
    if (file.exists(file.path(candidate, "R", "pipeline_utils.R"))) {
      return(normalizePath(candidate, winslash = "/"))
    }
  }
  stop("No se encuentra la carpeta Vivienda", call. = FALSE)
}

root <- resolve_vivienda_root()
source(file.path(root, "R", "ccaa_dictionary.R"))
source(file.path(root, "R", "pipeline_utils.R"))

failures <- character()
check <- function(ok, label) {
  status <- if (isTRUE(ok)) "OK  " else "FAIL"
  cat(sprintf("[%s] %s\n", status, label))
  if (!isTRUE(ok)) failures <<- c(failures, label)
}

cat(sprintf("R %s | %s | LC_CTYPE=%s | stringi ICU %s\n",
            getRversion(), R.version$platform, Sys.getlocale("LC_CTYPE"),
            stringi::stri_info()$ICU.version))

# 1. Plegado a ASCII --------------------------------------------------------
input <- c(
  "Almer\u00eda", "\u00c1vila", "C\u00e1ceres", "C\u00e1diz", "Castell\u00f3n",
  "C\u00f3rdoba", "Ja\u00e9n", "A Coru\u00f1a", "Le\u00f3n", "M\u00e1laga",
  "\u00c1lava", "Andaluc\u00eda", "Catalu\u00f1a", "Pa\u00eds Vasco",
  "Regi\u00f3n de Murcia", "Arag\u00f3n", "Ag\u00fcimes"
)
expected <- c(
  "almeria", "avila", "caceres", "cadiz", "castellon", "cordoba", "jaen",
  "a coruna", "leon", "malaga", "alava", "andalucia", "cataluna",
  "pais vasco", "region de murcia", "aragon", "aguimes"
)
got <- normalize_key(input)
check(identical(got, expected), "normalize_key() pliega tildes, e\u00f1es y di\u00e9resis")
check(identical(ced_normalize_text_key(input), expected), "ced_normalize_text_key() coincide")
# Misma cadena marcada como latin1: el resultado no debe depender de la marca.
check(identical(normalize_key(iconv(input, "UTF-8", "latin1")), expected),
      "normalize_key() da lo mismo con cadenas latin1")

# 2. Catálogo de CCAA -------------------------------------------------------
check(length(official_ccaa_levels()) == 17, "official_ccaa_levels() tiene 17 CCAA")

# 3. Todas las provincias casan con su CCAA ---------------------------------
lookup <- province_lookup_table()
check(identical(province_to_ccaa(lookup$provincia), lookup$ccaa),
      "province_to_ccaa() devuelve la CCAA de cada provincia de la tabla")
check(all(setdiff(lookup$ccaa, c("Ceuta", "Melilla")) %in% official_ccaa_levels()),
      "las CCAA de province_lookup_table() est\u00e1n en official_ccaa_levels()")

for (name in c("precio_venta_historico", "precio_venta_mensual")) {
  raw <- readRDS(file.path(root, "1_extraccion", paste0(name, ".rds")))
  located <- tryCatch(prepare_price_locations(raw), error = function(e) e)
  check(!inherits(located, "error") && !anyNA(located$ccaa),
        sprintf("%s: todas las provincias casan con una CCAA", name))
  if (!inherits(located, "error")) {
    n_prov <- dplyr::n_distinct(located$provincia)
    check(n_prov == 52, sprintf("%s: 52 provincias distintas (hay %s)", name, n_prov))
  }
}

# 4. El agregado coincide con lo versionado ---------------------------------
precio_venta <- combine_price_series(
  prepare_price_historic(readRDS(file.path(root, "1_extraccion", "precio_venta_historico.rds")), "precio_venta_m2"),
  prepare_price_monthly_proxy(readRDS(file.path(root, "1_extraccion", "precio_venta_mensual.rds")), "precio_venta_m2"),
  "precio_venta"
)
versioned <- readRDS(file.path(root, "2_transformacion", "precio_venta.rds"))
# En locale C los literales de los .R quedan sin marca de codificación y
# readRDS() marca los suyos como UTF-8: mismos bytes, pero identical() los ve
# distintos. Se marcan ambos como UTF-8 antes de comparar.
mark_utf8 <- function(df) {
  dplyr::mutate(df, dplyr::across(where(is.character), function(x) {
    Encoding(x[stringi::stri_enc_isutf8(x)]) <- "UTF-8"
    x
  }))
}
check(isTRUE(all.equal(mark_utf8(precio_venta), mark_utf8(versioned), tolerance = 0)),
      "precio_venta recalculado == Vivienda/2_transformacion/precio_venta.rds")
# Huella independiente de la plataforma (suma a 2 decimales), por si cambia el RDS.
cat(sprintf("precio_venta: filas=%s | suma=%.2f | Andaluc\u00eda 2008=%.2f\n",
            nrow(precio_venta), sum(precio_venta$precio_venta),
            precio_venta$precio_venta[precio_venta$ccaa == "Andaluc\u00eda" & precio_venta$periodo == 2008]))

if (length(failures)) {
  stop(sprintf("%s comprobaciones fallidas:\n- %s", length(failures), paste(failures, collapse = "\n- ")), call. = FALSE)
}
cat("Todas las comprobaciones pasan.\n")
