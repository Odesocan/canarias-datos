# =============================================================================
# ODESOCAN · Canarias en Datos
# Análisis temático de vivienda: esfuerzo salarial mensual para pagar el alquiler.
# Canarias frente al resto de comunidades autónomas, 2008-2024.
#
# Pregunta: ¿qué porcentaje de su salario bruto mensual necesita una persona
# asalariada para pagar el alquiler de una vivienda de 80 m²? ¿Cómo se sitúa
# Canarias frente al resto de CCAA y cómo ha evolucionado?
#
# Indicador (misma definición que Vivienda/3_modelado y Empleo/2_transformacion):
#   esfuerzo (%) = (precio €/m²·mes × 80 m²) / (salario bruto anual / 12) × 100
#
# Fuentes (todas ya extraídas por los pipelines de Canarias en Datos):
#   · Alquiler: Idealista, precio de oferta mensual por CCAA (€/m²).
#       Vivienda/1_extraccion/precio_alquiler_mensual.rds
#   · Salario: INE, Encuesta Anual de Estructura Salarial (EAES), tabla 28191,
#     ganancia bruta anual por trabajador (mediana y media), por CCAA y sexo.
#       2008-2023: Vivienda/1_extraccion/salario_mediano.rds
#       2024:      Empleo/2_transformacion/intermedio/eaes_ganancia_ccaa_limpio.parquet
#                  (si no hay lector de parquet: datos/eaes_2024_extracto_empleo.csv)
#
# Decisiones metodológicas (detalle en informe_esfuerzo_alquiler.md):
#   1. Se usan solo años con dato real en las dos fuentes. No hay proyecciones.
#   2. Precio anual = media de los 12 meses; los años incompletos se descartan.
#   3. Se corrige un error de parseo del scraper de Idealista que añade el «2»
#      de «€/m2» a cada precio (15,6 → 15,62). Ver corregir_precio_idealista().
#   4. Salario principal: mediana (la persona asalariada típica). La media se
#      calcula como análisis de sensibilidad (es la que usa la sección Empleo).
#   5. Comparación entre CCAA solo con las 17 CCAA que tienen serie completa
#      en ambas fuentes (2011-2024). Ceuta y Melilla no tienen dato en la EAES.
#
# Uso:  Rscript esfuerzo_alquiler_ccaa.R [ruta_a_canarias-datos]
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(ggplot2)
  library(scales)
})

# --- 0. Configuración ---------------------------------------------------------

args <- commandArgs(trailingOnly = TRUE)

localizar_script <- function() {
  file_arg <- grep("^--file=", commandArgs(), value = TRUE)
  if (length(file_arg) == 0) return(normalizePath(getwd()))
  dirname(normalizePath(sub("^--file=", "", file_arg[[1]])))
}

dir_script <- localizar_script()
# Por defecto el script vive en canarias-datos/Vivienda/analisis/esfuerzo_alquiler
ruta_repo  <- if (length(args) >= 1) args[[1]] else normalizePath(file.path(dir_script, "..", "..", ".."))
dir_salida <- file.path(dir_script, "salidas")
dir.create(dir_salida, showWarnings = FALSE, recursive = TRUE)

SUPERFICIE_M2 <- 80   # vivienda de referencia (igual que Vivienda y Empleo)
PAGAS         <- 12   # salario bruto anual prorrateado en 12 meses
ANIO_BASE     <- 2015 # base de índices y comparación entre CCAA (los mínimos de Canarias son de 2013)
FUENTE_GRAF   <- "Inter"
# Precio del año en curso (incompleto). "ultimo_mes": último precio mensual
# publicado, criterio del pipeline (prepare_price_monthly_proxy). "media_meses":
# media de los meses publicados. Los años completos usan siempre la media anual.
CRITERIO_ANIO_INCOMPLETO <- "ultimo_mes"
MESES_ES <- c("enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
              "agosto", "septiembre", "octubre", "noviembre", "diciembre")

ruta <- function(...) {
  p <- file.path(ruta_repo, ...)
  if (!file.exists(p)) stop("No existe el fichero de entrada: ", p, call. = FALSE)
  p
}

# Códigos INE de CCAA. Idealista usa 26 (código provincial) para La Rioja.
ccaa_ref <- tibble::tribble(
  ~cod, ~ccaa,                    ~nombre_ine,
  "01", "Andalucía",              "Andalucía",
  "02", "Aragón",                 "Aragón",
  "03", "Asturias",               "Asturias, Principado de",
  "04", "Illes Balears",          "Balears, Illes",
  "05", "Canarias",               "Canarias",
  "06", "Cantabria",              "Cantabria",
  "07", "Castilla y León",        "Castilla y León",
  "08", "Castilla-La Mancha",     "Castilla - La Mancha",
  "09", "Cataluña",               "Cataluña",
  "10", "C. Valenciana",          "Comunitat Valenciana",
  "11", "Extremadura",            "Extremadura",
  "12", "Galicia",                "Galicia",
  "13", "C. de Madrid",           "Madrid, Comunidad de",
  "14", "Región de Murcia",       "Murcia, Región de",
  "15", "Navarra",                "Navarra, Comunidad Foral de",
  "16", "País Vasco",             "País Vasco",
  "17", "La Rioja",               "Rioja, La"
)
stopifnot(nrow(ccaa_ref) == 17, !anyDuplicated(ccaa_ref$cod))

# --- 1. Salarios (EAES) -------------------------------------------------------

leer_parquet <- function(path) {
  if (requireNamespace("arrow", quietly = TRUE)) return(as.data.frame(arrow::read_parquet(path)))
  if (requireNamespace("nanoparquet", quietly = TRUE)) return(as.data.frame(nanoparquet::read_parquet(path)))
  NULL
}

# 1a. 2008-2023, extracción de Vivienda (tabla INE 28191 tal cual)
sal_raw <- readRDS(ruta("Vivienda", "1_extraccion", "salario_mediano.rds"))
partes  <- strsplit(sal_raw$Nombre, ".", fixed = TRUE)

sal_viv <- tibble(
  sexo        = trimws(vapply(partes, `[`, "", 1)),
  nombre_ine  = trimws(vapply(partes, `[`, "", 2)),
  estadistico = trimws(vapply(partes, `[`, "", 4)),
  anio        = as.integer(sal_raw$Anyo),
  salario     = as.numeric(sal_raw$Valor)
) |>
  filter(estadistico %in% c("50", "Media")) |>
  mutate(
    estadistico = if_else(estadistico == "50", "mediana", "media"),
    sexo = recode(sexo, "Total" = "total", "Hombres" = "hombres", "Mujeres" = "mujeres")
  )

stopifnot(all(unique(sal_raw$T3_Unidad) == "Euros"))
nombres_sin_map <- setdiff(unique(sal_viv$nombre_ine), c(ccaa_ref$nombre_ine, "Total Nacional"))
if (length(nombres_sin_map) > 0) stop("Territorios EAES sin mapear: ", paste(nombres_sin_map, collapse = ", "))

sal_viv <- sal_viv |>
  left_join(select(ccaa_ref, cod, nombre_ine), by = "nombre_ine") |>
  mutate(cod = if_else(nombre_ine == "Total Nacional", "00", cod)) |>
  select(cod, anio, sexo, estadistico, salario)

# 1b. 2024, extracción de Empleo (misma tabla INE, extraída más tarde)
ruta_parquet <- ruta("Empleo", "2_transformacion", "intermedio", "eaes_ganancia_ccaa_limpio.parquet")
emp <- leer_parquet(ruta_parquet)

normalizar_empleo <- function(d) {
  d |>
    filter(estadistico %in% c("Mediana", "Media")) |>
    transmute(
      cod         = sprintf("%02d", as.integer(territorio_cod)),
      anio        = as.integer(anyo),
      sexo        = recode(genero, "Ambos géneros" = "total", "Hombres" = "hombres", "Mujeres" = "mujeres"),
      estadistico = if_else(estadistico == "Mediana", "mediana", "media"),
      salario     = as.numeric(valor)
    )
}

if (!is.null(emp)) {
  sal_emp <- normalizar_empleo(emp)
  # Control: en los años comunes las dos extracciones deben ser idénticas
  control <- inner_join(sal_viv, sal_emp, by = c("cod", "anio", "sexo", "estadistico"))
  dif_max <- max(abs(control$salario.x - control$salario.y))
  message(sprintf("Control EAES Vivienda vs Empleo: %d valores comunes, diferencia máxima %.2f €",
                  nrow(control), dif_max))
  if (dif_max > 0.01) stop("Las extracciones de la EAES de Vivienda y Empleo no coinciden.")
  fuente_2024 <- "parquet de Empleo"
} else {
  message("Sin lector de parquet (instala 'arrow' o 'nanoparquet'): se usa el extracto CSV de 2024.")
  sal_emp <- read_csv(file.path(dir_script, "datos", "eaes_2024_extracto_empleo.csv"),
                      col_types = cols(territorio_cod = col_character(), .default = col_guess())) |>
    normalizar_empleo()
  fuente_2024 <- "extracto CSV del parquet de Empleo"
}

salarios <- bind_rows(
  sal_viv,
  anti_join(sal_emp, sal_viv, by = c("cod", "anio", "sexo", "estadistico"))
) |>
  arrange(cod, sexo, estadistico, anio)

stopifnot(!anyDuplicated(salarios[c("cod", "anio", "sexo", "estadistico")]))
message(sprintf("EAES: %d-%d (2024 desde %s)", min(salarios$anio), max(salarios$anio), fuente_2024))

# --- 2. Alquiler (Idealista) --------------------------------------------------

# El scraper (fuentes/scrapings/alquiler_historico_ccaa/transform/cleaner.py,
# _parse_spanish_decimal) elimina todo lo que no sea dígito, coma o punto de
# "15,6 €/m2" y conserva el «2» de «m2»: guarda 15,62. Idealista publica los
# precios con un decimal, así que todos los valores acaban en 2 en las
# centésimas. Se comprueba antes de corregir: si el scraper se arregla y deja
# de pasar, no se corrige nada; si hay mezcla, se para.
corregir_precio_idealista <- function(x) {
  centesimas <- round(x * 100) %% 10
  if (all(centesimas == 2)) {
    message(sprintf("Idealista: %d precios con el sufijo «2» de «m2»; se restan 0,02 €/m².", length(x)))
    return(round(x - 0.02, 1))
  }
  if (all(round(x * 10, 6) == round(x * 10))) return(x)  # ya con un decimal
  stop("Precios de Idealista con decimales inesperados: revisar el parseo antes de seguir.")
}

alq_mensual <- readRDS(ruta("Vivienda", "1_extraccion", "precio_alquiler_mensual.rds")) |>
  transmute(
    cod   = if_else(codigo_ccaa == "26", "17", codigo_ccaa),   # La Rioja
    fecha = as.Date(periodo),
    precio_m2 = corregir_precio_idealista(as.numeric(precio_alquiler_m2))
  ) |>
  filter(cod %in% ccaa_ref$cod) |>                              # fuera Ceuta y Melilla
  distinct()

stopifnot(!anyDuplicated(alq_mensual[c("cod", "fecha")]))

stopifnot(CRITERIO_ANIO_INCOMPLETO %in% c("ultimo_mes", "media_meses"))
alq_anual <- alq_mensual |>
  mutate(anio = as.integer(format(fecha, "%Y"))) |>
  group_by(cod, anio) |>
  summarise(
    n_meses       = n(),
    fecha_ultima  = max(fecha),
    precio_media  = mean(precio_m2),
    precio_ultimo = precio_m2[which.max(fecha)],
    .groups = "drop"
  ) |>
  mutate(
    usa_ultimo = n_meses < 12 & CRITERIO_ANIO_INCOMPLETO == "ultimo_mes",
    precio_m2  = if_else(usa_ultimo, precio_ultimo, precio_media),
    criterio_precio = case_when(
      n_meses == 12 ~ "media anual (12 meses)",
      usa_ultimo    ~ sprintf("último precio disponible (%s de %s)",
                              MESES_ES[as.integer(format(fecha_ultima, "%m"))], format(fecha_ultima, "%Y")),
      TRUE          ~ sprintf("media de %d meses", n_meses)
    )
  ) |>
  select(-usa_ultimo)

alq_anual_completo <- filter(alq_anual, n_meses == 12)

# --- 3. Esfuerzo --------------------------------------------------------------

esfuerzo <- salarios |>
  filter(cod != "00") |>
  inner_join(alq_anual_completo, by = c("cod", "anio")) |>
  left_join(select(ccaa_ref, cod, ccaa), by = "cod") |>
  mutate(
    alquiler_mensual = precio_m2 * SUPERFICIE_M2,
    salario_mensual  = salario / PAGAS,
    esfuerzo_pct     = alquiler_mensual / salario_mensual * 100
  ) |>
  select(cod, ccaa, anio, sexo, estadistico, precio_m2, alquiler_mensual,
         salario_anual = salario, salario_mensual, esfuerzo_pct) |>
  arrange(cod, sexo, estadistico, anio)

# Panel comparable: años en los que las 17 CCAA tienen dato
anios_panel <- esfuerzo |>
  filter(sexo == "total", estadistico == "mediana") |>
  count(anio) |>
  filter(n == 17) |>
  pull(anio)
message(sprintf("Panel completo de 17 CCAA: %d-%d", min(anios_panel), max(anios_panel)))
stopifnot(all(diff(anios_panel) == 1))

ANIO_FIN <- max(anios_panel)

principal <- esfuerzo |> filter(sexo == "total", estadistico == "mediana")

# 3a. Serie de Canarias con posición y referencias del panel
contexto <- principal |>
  filter(anio %in% anios_panel) |>
  group_by(anio) |>
  mutate(posicion = min_rank(desc(esfuerzo_pct))) |>   # 1 = mayor esfuerzo
  summarise(
    mediana_ccaa = median(esfuerzo_pct),
    minimo_ccaa  = min(esfuerzo_pct),
    maximo_ccaa  = max(esfuerzo_pct),
    ccaa_maximo  = ccaa[which.max(esfuerzo_pct)],
    posicion_canarias = posicion[cod == "05"],
    .groups = "drop"
  )

serie_canarias <- principal |>
  filter(cod == "05") |>
  left_join(contexto, by = "anio") |>
  mutate(dif_pp_vs_mediana_ccaa = esfuerzo_pct - mediana_ccaa)

# 3b. Ranking del último año
ranking_fin <- principal |>
  filter(anio == ANIO_FIN) |>
  mutate(posicion = min_rank(desc(esfuerzo_pct))) |>
  arrange(posicion)

# 3c. Descomposición del cambio: alquiler frente a salario.
#     ln(E1/E0) = ln(A1/A0) - ln(S1/S0)  (identidad exacta)
descomponer <- function(datos, a0, a1) {
  datos |>
    filter(anio %in% c(a0, a1)) |>
    select(cod, ccaa, anio, precio_m2, salario_anual, esfuerzo_pct) |>
    pivot_wider(names_from = anio, values_from = c(precio_m2, salario_anual, esfuerzo_pct)) |>
    transmute(
      cod, ccaa, periodo = paste0(a0, "-", a1),
      esfuerzo_ini = .data[[paste0("esfuerzo_pct_", a0)]],
      esfuerzo_fin = .data[[paste0("esfuerzo_pct_", a1)]],
      cambio_pp    = esfuerzo_fin - esfuerzo_ini,
      var_alquiler_pct = (.data[[paste0("precio_m2_", a1)]] / .data[[paste0("precio_m2_", a0)]] - 1) * 100,
      var_salario_pct  = (.data[[paste0("salario_anual_", a1)]] / .data[[paste0("salario_anual_", a0)]] - 1) * 100
    ) |>
    filter(!is.na(cambio_pp))
}

anio_ini_canarias <- min(principal$anio[principal$cod == "05"])
canarias_principal <- filter(principal, cod == "05")
anio_min_canarias <- canarias_principal$anio[which.min(canarias_principal$esfuerzo_pct)]
descomp <- bind_rows(
  descomponer(canarias_principal, anio_min_canarias, ANIO_FIN),
  descomponer(principal, anios_panel[1], ANIO_FIN),
  descomponer(principal, ANIO_BASE, ANIO_FIN),
  descomponer(principal, 2019, ANIO_FIN),
  descomponer(filter(principal, cod == "05"), anio_ini_canarias, ANIO_FIN)
) |>
  arrange(periodo, desc(cambio_pp))

# 3d. Sensibilidad: salario medio en lugar de mediano
sensibilidad <- esfuerzo |>
  filter(sexo == "total", anio %in% anios_panel) |>
  group_by(anio, estadistico) |>
  mutate(posicion = min_rank(desc(esfuerzo_pct))) |>
  ungroup() |>
  filter(cod == "05") |>
  select(anio, estadistico, esfuerzo_pct, posicion) |>
  pivot_wider(names_from = estadistico, values_from = c(esfuerzo_pct, posicion))

# 3e. Canarias por sexo (salario mediano de mujeres y de hombres)
canarias_sexo <- esfuerzo |>
  filter(cod == "05", estadistico == "mediana") |>
  select(anio, sexo, esfuerzo_pct) |>
  pivot_wider(names_from = sexo, values_from = esfuerzo_pct) |>
  mutate(brecha_pp = mujeres - hombres)

# 3f. Alquiler posterior al último salario disponible (sin calcular esfuerzo)
alquiler_reciente_canarias <- alq_anual |>
  filter(cod == "05", anio >= ANIO_FIN) |>
  mutate(alquiler_mensual_80m2 = precio_m2 * SUPERFICIE_M2,
         var_vs_anio_anterior_pct = (precio_m2 / lag(precio_m2) - 1) * 100)

# 3g. Diferencia con lo que hoy publica el pipeline de Vivienda (Canarias, total)
pipeline <- readRDS(ruta("Vivienda", "3_modelado", "salario_destinado.rds")) |>
  filter(ccaa == "Canarias", genero == "total") |>
  select(anio = periodo, origen_pipeline = origen, esfuerzo_pipeline = salario_destinado) |>
  full_join(select(serie_canarias, anio, esfuerzo_este_analisis = esfuerzo_pct), by = "anio") |>
  mutate(diferencia_pp = esfuerzo_pipeline - esfuerzo_este_analisis) |>
  arrange(anio)

# 3h. Estimación 2025-2026 con el salario PROYECTADO por el modelo del pipeline.
#     La EAES real llega a ANIO_FIN (2024). El pipeline de Vivienda proyectó
#     2024-2026 desde 2023 porque su extracción no incluye 2024; al combinar su
#     2025 con el 2024 real, el salario de varias CCAA BAJA (Madrid, País Vasco,
#     Navarra...) y su esfuerzo se infla. Por eso se reentrena el MISMO modelo
#     (project_series() de 3_modelado/modelado.R, algoritmo elegido por el
#     pipeline, misma semilla) con la EAES real hasta ANIO_FIN. Las proyecciones
#     que publica hoy la web se conservan en la salida 10 para comparar.
ANIOS_EST <- seq.int(ANIO_FIN + 1L, max(alq_anual$anio))   # años con alquiler pero sin EAES
stopifnot(length(ANIOS_EST) >= 1)

ccaa_pipeline <- c(
  "Andalucía" = "01", "Aragón" = "02", "Principado de Asturias" = "03", "Islas Baleares" = "04",
  "Canarias" = "05", "Cantabria" = "06", "Castilla y León" = "07", "Castilla-La Mancha" = "08",
  "Cataluña" = "09", "Comunidad Valenciana" = "10", "Extremadura" = "11", "Galicia" = "12",
  "Comunidad de Madrid" = "13", "Región de Murcia" = "14", "Comunidad Foral de Navarra" = "15",
  "País Vasco" = "16", "La Rioja" = "17"
)
PIPE_SUPERFICIE <- 80  # constantes del pipeline (R/pipeline_utils.R: superficie_ref_m2, pagas_anio)
PIPE_PAGAS      <- 12

# Funciones del pipeline. modelado.R carga prophet al inicio aunque RF no lo usa:
# se evalúa sin esa línea para no exigir el paquete.
suppressPackageStartupMessages(library(glue))
source(ruta("Vivienda", "R", "ccaa_dictionary.R"), encoding = "UTF-8")
source(ruta("Vivienda", "R", "pipeline_utils.R"), encoding = "UTF-8")
src_modelado <- readLines(ruta("Vivienda", "3_modelado", "modelado.R"), encoding = "UTF-8")
eval(parse(text = src_modelado[!grepl("library\\(prophet\\)", src_modelado)], encoding = "UTF-8"))

sel <- readRDS(ruta("Vivienda", "3_modelado", "seleccion_algoritmo_proyeccion.rds"))
ALGORITMO <- sel$selected_algorithm
if (ALGORITMO %in% c("XGBoost", "Prophet") && !requireNamespace(tolower(ALGORITMO), quietly = TRUE)) {
  stop("El pipeline eligió ", ALGORITMO, " y el paquete no está instalado.")
}

# (a) Proyección guardada por el pipeline (la que publica la web). El salario no
#     se guarda aparte, pero se recupera exactamente invirtiendo su fórmula.
pip_guardado <- readRDS(ruta("Vivienda", "3_modelado", "salario_destinado.rds")) |>
  left_join(select(readRDS(ruta("Vivienda", "3_modelado", "precio_alquiler.rds")),
                   ccaa, periodo, precio_pipeline = precio_alquiler),
            by = c("ccaa", "periodo")) |>
  transmute(
    nombre_pipeline = ccaa, cod = unname(ccaa_pipeline[ccaa]), anio = as.integer(periodo), sexo = genero, origen,
    salario_anual = precio_pipeline * PIPE_SUPERFICIE / (salario_destinado / 100) * PIPE_PAGAS
  )
if (anyNA(pip_guardado$cod)) stop("CCAA del pipeline sin mapear.")

ctrl_pip <- inner_join(filter(pip_guardado, origen == "real"),
                       filter(salarios, estadistico == "mediana"), by = c("cod", "anio", "sexo"))
dif_pip <- max(abs(ctrl_pip$salario_anual - ctrl_pip$salario))
message(sprintf("Control salario recuperado del pipeline vs EAES: %d valores, diferencia máxima %.2g €",
                nrow(ctrl_pip), dif_pip))
if (dif_pip > 0.01) stop("No se recupera la EAES a partir del pipeline.")

# (b) Reproducción: el modelo con los mismos datos (hasta 2023) debe dar lo guardado
sal_pipeline_in <- readRDS(ruta("Vivienda", "2_transformacion", "salario_mediano.rds"))
repro <- project_series(sal_pipeline_in, "salario_mediano", max(ANIOS_EST), ALGORITMO) |>
  filter(origen == "proyeccion") |>
  inner_join(filter(pip_guardado, origen == "proyeccion"),
             by = c("ccaa" = "nombre_pipeline", "periodo" = "anio", "genero" = "sexo"))
dif_repro <- abs(repro$salario_mediano / repro$salario_anual - 1)
message(sprintf("Reproducción de la proyección guardada (%s): %d valores, diferencia media %.2f %%, máxima %.2f %%",
                ALGORITMO, nrow(repro), mean(dif_repro) * 100, max(dif_repro) * 100))
if (max(dif_repro) > 0.02) warning("La reproducción del modelo difiere más de un 2 %: revisar versiones de paquetes.")

# (c) Reentrenado con la EAES real hasta ANIO_FIN
sal_pipeline_act <- salarios |>
  filter(estadistico == "mediana", cod != "00") |>
  transmute(ccaa = names(ccaa_pipeline)[match(cod, ccaa_pipeline)], periodo = anio,
            genero = sexo, salario_mediano = salario)
stopifnot(!anyNA(sal_pipeline_act$ccaa))
proy <- project_series(sal_pipeline_act, "salario_mediano", max(ANIOS_EST), ALGORITMO) |>
  filter(origen == "proyeccion", periodo %in% ANIOS_EST) |>
  transmute(cod = unname(ccaa_pipeline[ccaa]), anio = as.integer(periodo), sexo = genero,
            salario_anual = salario_mediano)
stopifnot(nrow(proy) == 17 * 3 * length(ANIOS_EST))

# Error de validación del algoritmo para el salario (margen orientativo)
metricas <- read_csv2(ruta("Vivienda", "3_modelado", "seleccion_algoritmo_proyeccion_variables.csv"),
                      show_col_types = FALSE, locale = locale(decimal_mark = ",", grouping_mark = "."))
err <- metricas |> filter(variable == "salario_mediano", algoritmo == ALGORITMO)
stopifnot(nrow(err) == 1)
ERR_SAL <- err$nmae
message(sprintf("Proyección salarial: %s reentrenado hasta %d | error medio de validación %.0f € (%.1f %%)",
                ALGORITMO, ANIO_FIN, err$mae, ERR_SAL * 100))

alq_est <- alq_anual |> filter(anio %in% ANIOS_EST)
# El primer año estimado debe tener los 12 meses; el último puede estar incompleto
# Solo el último año puede estar incompleto
if (any(alq_est$n_meses[alq_est$anio < max(ANIOS_EST)] != 12)) stop("Hay años intermedios con el alquiler incompleto.")
criterio_ultimo <- unique(alq_est$criterio_precio[alq_est$anio == max(ANIOS_EST)])
if (length(criterio_ultimo) != 1) {
  warning("Las CCAA no tienen el mismo último mes en ", max(ANIOS_EST), ": cada una usa el suyo (ver criterio_precio).")
  criterio_ultimo <- "último precio disponible de cada CCAA"
}
ultimo_incompleto <- all(alq_est$n_meses[alq_est$anio == max(ANIOS_EST)] < 12)
message(sprintf("Alquiler de %d: %s", max(ANIOS_EST), criterio_ultimo))

estimacion <- proy |>
  inner_join(select(alq_est, cod, anio, n_meses_alquiler = n_meses, criterio_precio, precio_m2), by = c("cod", "anio")) |>
  left_join(select(ccaa_ref, cod, ccaa), by = "cod") |>
  mutate(
    estadistico      = "mediana",
    alquiler_mensual = precio_m2 * SUPERFICIE_M2,
    salario_mensual  = salario_anual / PAGAS,
    esfuerzo_pct     = alquiler_mensual / salario_mensual * 100,
    # Si el salario real se desvía ±ERR_SAL de la proyección:
    esfuerzo_min     = esfuerzo_pct / (1 + ERR_SAL),
    esfuerzo_max     = esfuerzo_pct / (1 - ERR_SAL),
    origen = if_else(n_meses_alquiler == 12,
                     "estimación: salario proyectado",
                     paste0("estimación: salario proyectado, alquiler ", criterio_precio))
  )
stopifnot(nrow(filter(estimacion, sexo == "total")) == 17 * length(ANIOS_EST))

esfuerzo_ext <- bind_rows(mutate(esfuerzo, origen = "real"), estimacion) |>
  arrange(cod, sexo, estadistico, anio)
principal_ext <- esfuerzo_ext |> filter(sexo == "total", estadistico == "mediana")

contexto_est <- principal_ext |>
  filter(anio %in% ANIOS_EST) |>
  group_by(anio) |>
  mutate(posicion = min_rank(desc(esfuerzo_pct))) |>
  summarise(
    mediana_ccaa = median(esfuerzo_pct), minimo_ccaa = min(esfuerzo_pct), maximo_ccaa = max(esfuerzo_pct),
    ccaa_maximo = ccaa[which.max(esfuerzo_pct)], posicion_canarias = posicion[cod == "05"],
    .groups = "drop"
  )

serie_canarias_ext <- bind_rows(
  mutate(serie_canarias, origen = "real"),
  principal_ext |>
    filter(cod == "05", anio %in% ANIOS_EST) |>
    left_join(contexto_est, by = "anio") |>
    mutate(dif_pp_vs_mediana_ccaa = esfuerzo_pct - mediana_ccaa)
) |>
  arrange(anio)

ranking_est <- principal_ext |>
  filter(anio %in% ANIOS_EST) |>
  group_by(anio) |>
  mutate(posicion = min_rank(desc(esfuerzo_pct))) |>
  ungroup() |>
  arrange(anio, posicion) |>
  select(anio, posicion, cod, ccaa, origen, precio_m2, n_meses_alquiler, criterio_precio, alquiler_mensual,
         salario_anual, salario_mensual, esfuerzo_pct, esfuerzo_min, esfuerzo_max)

canarias_sexo <- esfuerzo_ext |>
  filter(cod == "05", estadistico == "mediana") |>
  mutate(origen = if_else(origen == "real", "real", "estimación")) |>
  select(anio, origen, sexo, esfuerzo_pct) |>
  pivot_wider(names_from = sexo, values_from = esfuerzo_pct) |>
  mutate(brecha_pp = mujeres - hombres)

# Contraste: esfuerzo con la proyección que publica hoy la web (desde 2023)
contraste_proyecciones <- pip_guardado |>
  filter(origen == "proyeccion", anio %in% ANIOS_EST, sexo == "total") |>
  select(cod, anio, salario_web = salario_anual) |>
  left_join(filter(estimacion, sexo == "total") |>
              select(cod, ccaa, anio, precio_m2, salario_reentrenado = salario_anual, esfuerzo_reentrenado = esfuerzo_pct),
            by = c("cod", "anio")) |>
  left_join(filter(salarios, estadistico == "mediana", sexo == "total", anio == ANIO_FIN) |>
              select(cod, salario_real_ultimo = salario), by = "cod") |>
  mutate(
    esfuerzo_salario_web = precio_m2 * SUPERFICIE_M2 / (salario_web / PAGAS) * 100,
    var_salario_web_vs_real_ultimo_pct = (salario_web / salario_real_ultimo - 1) * 100,
    var_salario_reentrenado_vs_real_ultimo_pct = (salario_reentrenado / salario_real_ultimo - 1) * 100
  ) |>
  group_by(anio) |>
  mutate(posicion_reentrenado = min_rank(desc(esfuerzo_reentrenado)),
         posicion_salario_web = min_rank(desc(esfuerzo_salario_web))) |>
  ungroup() |>
  arrange(anio, posicion_reentrenado)

pipeline <- pipeline |>
  select(-esfuerzo_este_analisis, -diferencia_pp) |>
  left_join(select(serie_canarias_ext, anio, origen_este_analisis = origen,
                   esfuerzo_este_analisis = esfuerzo_pct), by = "anio") |>
  mutate(diferencia_pp = esfuerzo_pipeline - esfuerzo_este_analisis)

# 3i. Esfuerzo con el Salario Mínimo Interprofesional (SMI)
#     Cuantías del BOE (datos/smi_boe.csv, un Real Decreto por año). El SMI es
#     una cuantía legal: no hay que estimarlo, así que con él todos los años
#     con alquiler son observados, incluido el año en curso.
#     - SMI anual = cuantía mensual × 14 pagas, ponderando los meses de vigencia
#       (en 2021: 950 € de enero a agosto y 965 € desde el 1 de septiembre).
#     - Indicador principal: SMI anual / 12 (igual que con la EAES, comparable).
#     - Complementario: SMI anual / 14 = nómina ordinaria de un mes sin paga extra.
smi_tramos <- read_csv(file.path(dir_script, "datos", "smi_boe.csv"), show_col_types = FALSE,
                       col_types = cols(desde = col_date(), hasta = col_date(), .default = col_guess()))
smi <- smi_tramos |>
  mutate(meses = (as.integer(format(hasta, "%Y")) - as.integer(format(desde, "%Y"))) * 12 +
                 as.integer(format(hasta, "%m")) - as.integer(format(desde, "%m")) + 1) |>
  group_by(anio) |>
  summarise(
    meses_cubiertos = sum(meses),
    smi_anual = sum(smi_mes * 14 * meses / 12),
    smi_mes_vigente_fin = smi_mes[which.max(hasta)],
    norma = paste(unique(norma), collapse = " + "),
    boe   = paste(unique(boe), collapse = " + "),
    .groups = "drop"
  )
if (any(smi$meses_cubiertos != 12)) stop("Algún año del SMI no cubre los 12 meses.")
if (anyDuplicated(smi$anio) || any(diff(smi$anio) != 1)) stop("La serie del SMI tiene huecos.")

# Control con las cuantías anuales que fijan los propios Reales Decretos
smi_anual_boe <- c(`2013` = 9034.20, `2016` = 9172.80, `2018` = 10302.60, `2019` = 12600,
                   `2022` = 14000, `2023` = 15120, `2024` = 15876, `2025` = 16576, `2026` = 17094)
ctrl_smi <- smi$smi_anual[match(as.integer(names(smi_anual_boe)), smi$anio)] - smi_anual_boe
if (any(abs(ctrl_smi) > 0.01)) stop("El SMI anual calculado no coincide con el del BOE.")
message(sprintf("SMI: %d-%d (%d años) | control con el cómputo anual del BOE: OK",
                min(smi$anio), max(smi$anio), nrow(smi)))

smi <- smi |>
  mutate(smi_mensual_prorrateado = smi_anual / 12,
         smi_nomina_ordinaria    = smi_anual / 14)

# Alquiler: años completos (media de 12 meses) y el año en curso (criterio_precio)
anio_alq_max <- max(alq_anual$anio)
esfuerzo_smi <- alq_anual |>
  filter(n_meses == 12 | anio == anio_alq_max) |>
  inner_join(smi, by = "anio") |>
  left_join(select(ccaa_ref, cod, ccaa), by = "cod") |>
  mutate(
    alquiler_mensual        = precio_m2 * SUPERFICIE_M2,
    esfuerzo_smi_pct        = alquiler_mensual / smi_mensual_prorrateado * 100,
    esfuerzo_smi_nomina_pct = alquiler_mensual / smi_nomina_ordinaria * 100,
    alquiler_supera_nomina  = alquiler_mensual > smi_nomina_ordinaria
  ) |>
  select(cod, ccaa, anio, precio_m2, criterio_precio, alquiler_mensual, smi_anual,
         smi_mensual_prorrateado, smi_nomina_ordinaria, esfuerzo_smi_pct,
         esfuerzo_smi_nomina_pct, alquiler_supera_nomina, norma, boe) |>
  arrange(cod, anio)

anios_panel_smi <- esfuerzo_smi |> count(anio) |> filter(n == 17) |> pull(anio)
ANIO_FIN_SMI <- max(anios_panel_smi)

contexto_smi <- esfuerzo_smi |>
  filter(anio %in% anios_panel_smi) |>
  group_by(anio) |>
  mutate(posicion = min_rank(desc(esfuerzo_smi_pct))) |>
  summarise(mediana_ccaa_smi = median(esfuerzo_smi_pct), minimo_ccaa_smi = min(esfuerzo_smi_pct),
            maximo_ccaa_smi = max(esfuerzo_smi_pct), posicion_canarias_smi = posicion[cod == "05"],
            n_ccaa_supera_nomina = sum(alquiler_supera_nomina), .groups = "drop")

# Serie de Canarias: SMI frente a salario mediano (real o estimado)
smi_canarias <- esfuerzo_smi |>
  filter(cod == "05") |>
  left_join(contexto_smi, by = "anio") |>
  left_join(select(serie_canarias_ext, anio, salario_anual_mediano = salario_anual,
                   esfuerzo_salario_mediano_pct = esfuerzo_pct, origen_salario_mediano = origen),
            by = "anio") |>
  mutate(smi_sobre_salario_mediano_pct = smi_anual / salario_anual_mediano * 100) |>
  select(-norma, -boe)

ranking_smi <- esfuerzo_smi |>
  filter(anio == ANIO_FIN_SMI) |>
  mutate(posicion = min_rank(desc(esfuerzo_smi_pct))) |>
  arrange(posicion)

# Peso del SMI sobre el salario mediano por CCAA en el último año con EAES real
smi_vs_mediana <- salarios |>
  filter(estadistico == "mediana", sexo == "total", anio == ANIO_FIN, cod != "00") |>
  left_join(select(ccaa_ref, cod, ccaa), by = "cod") |>
  mutate(smi_anual = smi$smi_anual[smi$anio == ANIO_FIN],
         smi_sobre_salario_mediano_pct = smi_anual / salario * 100) |>
  arrange(desc(smi_sobre_salario_mediano_pct)) |>
  select(cod, ccaa, anio, salario_mediano = salario, smi_anual, smi_sobre_salario_mediano_pct)

# --- 4. Exportación -----------------------------------------------------------

exportar <- function(df, nombre) {
  write_excel_csv2(mutate(df, across(where(is.double), ~ round(.x, 2))),
                   file.path(dir_salida, nombre), na = "")
}

exportar(esfuerzo_ext,               "01_esfuerzo_ccaa_anual_completo.csv")
exportar(serie_canarias_ext,         "02_serie_canarias_vs_ccaa.csv")
exportar(ranking_fin,                sprintf("03_ranking_ccaa_%d.csv", ANIO_FIN))
exportar(descomp,                    "04_descomposicion_alquiler_salario.csv")
exportar(sensibilidad,               "05_sensibilidad_media_vs_mediana_canarias.csv")
exportar(canarias_sexo,              "06_canarias_por_sexo.csv")
exportar(alquiler_reciente_canarias, "07_alquiler_canarias_posterior_eaes.csv")
exportar(pipeline,                   "08_contraste_pipeline_vivienda.csv")
exportar(contraste_proyecciones,     "10_contraste_proyeccion_web_vs_reentrenada.csv")
exportar(esfuerzo_smi,               "11_esfuerzo_smi_ccaa.csv")
exportar(smi_canarias,               "12_smi_canarias_serie.csv")
exportar(ranking_smi,                sprintf("13_ranking_smi_%d.csv", ANIO_FIN_SMI))
exportar(smi_vs_mediana,             sprintf("14_smi_sobre_salario_mediano_%d.csv", ANIO_FIN))
exportar(ranking_est,                sprintf("09_ranking_estimado_%d_%d.csv", min(ANIOS_EST), max(ANIOS_EST)))

# --- 5. Gráficos (paleta ODESOCAN) --------------------------------------------

col <- list(teal = "#00C8B4", teal_dark = "#009E8E", navy = "#0D1B2A", navy_mid = "#1A2F45",
            red = "#FF4757", muted = "#6B8CA5", grid = "#EEF3F8", gris = "#C9D6E2")

nota_fuente <- paste0(
  "Fuente: elaboración de ODESOCAN · Canarias en Datos a partir de Idealista (precio de oferta del alquiler, €/m²)\n",
  "e INE, Encuesta Anual de Estructura Salarial (ganancia bruta anual mediana).\n",
  "Esfuerzo = alquiler mensual de una vivienda de ", SUPERFICIE_M2,
  " m² / salario bruto anual mediano entre 12 × 100."
)

pct <- function(x, acc = 1) paste0(format(round(x, acc), decimal.mark = ",", nsmall = acc), " %")

nota_estimacion <- sprintf(paste0(
  "%d-%d: estimación con el salario mediano proyectado por el modelo del pipeline de Vivienda (%s, reentrenado con la EAES %d);\n",
  "barras = ±%s, error medio de ese modelo en validación.%s"),
  min(ANIOS_EST), max(ANIOS_EST), ALGORITMO, ANIO_FIN, pct(ERR_SAL * 100),
  if (!ultimo_incompleto) "" else sprintf(" Alquiler de %d: %s.", max(ANIOS_EST), criterio_ultimo))

tema <- theme_minimal(base_family = FUENTE_GRAF, base_size = 11) +
  theme(
    plot.title         = element_text(face = "bold", colour = col$navy_mid, size = 15),
    plot.subtitle      = element_text(colour = col$navy_mid, size = 10.5, margin = margin(b = 10)),
    plot.caption       = element_text(colour = col$muted, size = 7.8, hjust = 0, lineheight = 1.15),
    plot.caption.position = "plot", plot.title.position = "plot",
    axis.text          = element_text(colour = col$muted),
    axis.title         = element_text(colour = col$muted, size = 9.5),
    panel.grid.major   = element_line(colour = col$grid),
    panel.grid.minor   = element_blank(),
    legend.position    = "top", legend.justification = "left",
    legend.text        = element_text(colour = col$navy_mid),
    plot.background    = element_rect(fill = "white", colour = NA),
    plot.margin        = margin(16, 20, 12, 16)
  )


guardar <- function(p, nombre, w = 9, h = 5.6) {
  ggsave(file.path(dir_salida, nombre), p, width = w, height = h, dpi = 200, bg = "white")
}

# G1. Evolución: Canarias frente al rango y la mediana de las CCAA (real + estimación)
ANIO_ULT  <- max(ANIOS_EST)
meses_txt <- ""   # el criterio del alquiler del último año va en la nota al pie
g1_datos  <- serie_canarias_ext |> mutate(est = origen != "real")
g1_real   <- filter(g1_datos, !est)
g1_est    <- filter(g1_datos, est | anio == ANIO_FIN)          # enlaza con el último año real
g1_lab    <- filter(g1_datos, anio %in% c(min(anio), ANIO_BASE, ANIO_FIN, ANIO_ULT))
g1 <- ggplot(g1_datos, aes(anio)) +
  annotate("rect", xmin = ANIO_FIN + 0.5, xmax = Inf, ymin = -Inf, ymax = Inf, fill = "#F5F8FA") +
  geom_ribbon(data = filter(g1_real, !is.na(minimo_ccaa)),
              aes(ymin = minimo_ccaa, ymax = maximo_ccaa, fill = "Rango entre CCAA (mín.–máx.)")) +
  geom_ribbon(data = filter(g1_est, !is.na(minimo_ccaa)),
              aes(ymin = minimo_ccaa, ymax = maximo_ccaa, fill = "Rango entre CCAA (mín.–máx.)"), alpha = .55) +
  geom_line(data = filter(g1_real, !is.na(mediana_ccaa)),
            aes(y = mediana_ccaa, colour = "Mediana de las 17 CCAA"), linewidth = 0.9, linetype = "22") +
  geom_line(data = g1_est, aes(y = mediana_ccaa, colour = "Mediana de las 17 CCAA"),
            linewidth = 0.9, linetype = "22", alpha = .5) +
  geom_line(data = g1_real, aes(y = esfuerzo_pct, colour = "Canarias"), linewidth = 1.4) +
  geom_line(data = g1_est, aes(y = esfuerzo_pct, colour = "Canarias"), linewidth = 1.2, linetype = "42") +
  geom_errorbar(data = filter(g1_datos, est), aes(ymin = esfuerzo_min, ymax = esfuerzo_max),
                width = 0.18, colour = col$teal_dark, linewidth = 0.5) +
  geom_point(data = g1_real, aes(y = esfuerzo_pct, colour = "Canarias"), size = 1.8) +
  geom_point(data = filter(g1_datos, est), aes(y = esfuerzo_pct), shape = 21, size = 2.3,
             stroke = 1.1, colour = col$teal, fill = "white") +
  geom_text(data = g1_lab, aes(y = if_else(est, esfuerzo_max, esfuerzo_pct),
                               label = paste0(if_else(est, "~", ""), pct(esfuerzo_pct))),
            vjust = -0.9, size = 3.3, colour = col$teal_dark, fontface = "bold", family = FUENTE_GRAF) +
  annotate("text", x = ANIO_FIN + 0.6, y = 3, label = "Estimación", hjust = 0, size = 3.1,
           colour = col$muted, family = FUENTE_GRAF, fontface = "italic") +
  scale_colour_manual(NULL, values = c("Canarias" = col$teal, "Mediana de las 17 CCAA" = col$navy)) +
  scale_fill_manual(NULL, values = c("Rango entre CCAA (mín.–máx.)" = "#E4EDF5")) +
  scale_x_continuous(breaks = seq(2008, ANIO_ULT, 2)) +
  scale_y_continuous(labels = function(x) paste0(x, " %"), limits = c(0, NA),
                     expand = expansion(mult = c(0, .08))) +
  labs(
    title = sprintf("Alquilar 80 m² en Canarias: %s del salario mediano en %d (real)\ny ~%s en %d (estimado)",
                    pct(g1_datos$esfuerzo_pct[g1_datos$anio == ANIO_FIN]), ANIO_FIN,
                    pct(g1_datos$esfuerzo_pct[g1_datos$anio == ANIO_ULT]), ANIO_ULT),
    subtitle = sprintf("Porcentaje del salario bruto mensual mediano.\nReal: Canarias %d-%d, resto de CCAA %d-%d. Estimado: %d-%d%s",
                       min(g1_datos$anio), ANIO_FIN, anios_panel[1], ANIO_FIN, min(ANIOS_EST), ANIO_ULT, meses_txt),
    x = NULL, y = "% del salario bruto mensual",
    caption = paste0(nota_fuente, "\n", nota_estimacion)
  ) +
  guides(colour = guide_legend(order = 1), fill = guide_legend(order = 2)) +
  tema + theme(plot.title = element_text(size = 13.5))
guardar(g1, "g1_evolucion_canarias_vs_ccaa.png", h = 6)

# G2. Ranking del último año
mediana_fin <- median(ranking_fin$esfuerzo_pct)
g2 <- ggplot(ranking_fin, aes(esfuerzo_pct, reorder(ccaa, esfuerzo_pct), fill = cod == "05")) +
  geom_col(width = 0.72) +
  geom_text(aes(label = pct(esfuerzo_pct)), hjust = -0.15, size = 3.2, family = FUENTE_GRAF,
            colour = col$navy_mid) +
  scale_fill_manual(values = c(`TRUE` = col$teal, `FALSE` = col$gris), guide = "none") +
  scale_x_continuous(labels = function(x) paste0(x, " %"), expand = expansion(mult = c(0, .12))) +
  labs(
    title = sprintf("Esfuerzo para pagar el alquiler por comunidad autónoma, %d", ANIO_FIN),
    subtitle = paste0("Porcentaje del salario bruto mensual mediano necesario para alquilar una vivienda de 80 m². ",
                      "Mediana de las 17 CCAA: ", pct(mediana_fin)),
    x = NULL, y = NULL, caption = nota_fuente
  ) +
  tema + theme(panel.grid.major.y = element_blank())
guardar(g2, sprintf("g2_ranking_ccaa_%d.png", ANIO_FIN), h = 6.4)

# G3. Canarias: índice del alquiler y del salario (base 2015 = 100), real + estimación
g3_datos <- principal_ext |>
  filter(cod == "05") |>
  mutate(Alquiler = precio_m2 / precio_m2[anio == ANIO_BASE] * 100,
         `Salario mediano` = salario_anual / salario_anual[anio == ANIO_BASE] * 100,
         est = origen != "real") |>
  select(anio, est, Alquiler, `Salario mediano`) |>
  pivot_longer(c(Alquiler, `Salario mediano`), names_to = "serie", values_to = "indice")
g3_real <- filter(g3_datos, !est)
g3_est  <- filter(g3_datos, est | anio == ANIO_FIN)
g3_fin  <- function(a) g3_datos$indice[g3_datos$anio == ANIO_FIN & g3_datos$serie == a]
g3 <- ggplot(g3_datos, aes(anio, indice, colour = serie)) +
  annotate("rect", xmin = ANIO_FIN + 0.5, xmax = Inf, ymin = -Inf, ymax = Inf, fill = "#F5F8FA") +
  geom_hline(yintercept = 100, colour = col$muted, linewidth = 0.4) +
  geom_line(data = g3_real, linewidth = 1.3) +
  geom_line(data = g3_est, linewidth = 1.1, linetype = "42") +
  geom_point(data = g3_real, size = 1.7) +
  geom_point(data = filter(g3_datos, est), shape = 21, fill = "white", size = 2.2, stroke = 1) +
  geom_text(data = filter(g3_datos, anio %in% c(ANIO_FIN, ANIO_ULT)),
            aes(label = paste0(if_else(est, "~", ""), format(round(indice), decimal.mark = ","))),
            vjust = -1, size = 3.3, fontface = "bold", family = FUENTE_GRAF, show.legend = FALSE) +
  annotate("text", x = ANIO_FIN + 0.6, y = 92, label = "Estimación", hjust = 0, size = 3.1,
           colour = col$muted, family = FUENTE_GRAF, fontface = "italic") +
  scale_colour_manual(NULL, values = c("Alquiler" = col$red, "Salario mediano" = col$navy)) +
  scale_x_continuous(breaks = seq(2008, ANIO_ULT, 2), expand = expansion(mult = c(.02, .04))) +
  scale_y_continuous(expand = expansion(mult = c(.03, .1))) +
  labs(
    title = sprintf("Canarias, %d-%d: el alquiler %s y el salario mediano sube un %s", ANIO_BASE, ANIO_FIN,
                    if (g3_fin("Alquiler") >= 200) "se duplica" else "sube mucho más",
                    pct(g3_fin("Salario mediano") - 100, 0)),
    subtitle = sprintf("Índice %d = 100. Precio de oferta del alquiler (€/m²) y ganancia bruta anual mediana, euros corrientes. %d-%d estimado",
                       ANIO_BASE, min(ANIOS_EST), ANIO_ULT),
    x = NULL, y = sprintf("Índice (%d = 100)", ANIO_BASE),
    caption = paste0("Fuente: elaboración de ODESOCAN · Canarias en Datos a partir de Idealista e INE (Encuesta Anual de Estructura Salarial).\n",
                     "El índice del alquiler usa el precio medio anual de oferta (€/m²); el del salario, la ganancia bruta anual mediana.\n",
                     sprintf("%d-%d: salario proyectado por el modelo del pipeline de Vivienda (%s, reentrenado con la EAES %d).\n%s", min(ANIOS_EST), ANIO_ULT,
                             ALGORITMO, ANIO_FIN,
                             if (!ultimo_incompleto) "" else sprintf("Alquiler de %d: %s.", ANIO_ULT, criterio_ultimo)))
  ) +
  tema
guardar(g3, "g3_indice_alquiler_salario_canarias.png")

# G4. Cambio del esfuerzo por CCAA entre el año base y el último año
g4_datos <- descomp |>
  filter(periodo == paste0(ANIO_BASE, "-", ANIO_FIN)) |>
  mutate(ccaa = if_else(cod == "05", "► Canarias", ccaa))
g4 <- ggplot(g4_datos, aes(y = reorder(ccaa, esfuerzo_fin))) +
  geom_segment(aes(x = esfuerzo_ini, xend = esfuerzo_fin, yend = reorder(ccaa, esfuerzo_fin),
                   linewidth = cod == "05"), colour = col$gris) +
  scale_linewidth_manual(values = c(`TRUE` = 3, `FALSE` = 1.6), guide = "none") +
  geom_point(aes(x = esfuerzo_ini, colour = as.character(ANIO_BASE)), size = 2.6) +
  geom_point(aes(x = esfuerzo_fin, colour = as.character(ANIO_FIN)), size = 3) +
  geom_text(aes(x = esfuerzo_fin, label = sprintf("%+.1f pp", cambio_pp) |> sub("\\.", ",", x = _)),
            hjust = -0.35, size = 3, colour = col$navy_mid, family = FUENTE_GRAF) +
  scale_colour_manual(NULL, values = setNames(c(col$gris, col$teal), c(ANIO_BASE, ANIO_FIN))) +
  scale_x_continuous(labels = function(x) paste0(x, " %"), expand = expansion(mult = c(.02, .12))) +
  labs(
    title = sprintf("Cambio del esfuerzo para pagar el alquiler, %d-%d", ANIO_BASE, ANIO_FIN),
    subtitle = "Porcentaje del salario bruto mensual mediano para alquilar 80 m²; puntos porcentuales de variación",
    x = NULL, y = NULL, caption = nota_fuente
  ) +
  tema +
  theme(panel.grid.major.y = element_blank())
guardar(g4, sprintf("g4_cambio_esfuerzo_%d_%d.png", ANIO_BASE, ANIO_FIN), h = 6.4)

# G5. Ranking estimado del último año
g5_datos <- filter(ranking_est, anio == ANIO_ULT)
g5 <- ggplot(g5_datos, aes(esfuerzo_pct, reorder(ccaa, esfuerzo_pct), fill = cod == "05")) +
  geom_col(width = 0.72, alpha = .85) +
  geom_errorbarh(aes(xmin = esfuerzo_min, xmax = esfuerzo_max), height = 0.25, colour = col$navy_mid,
                 linewidth = 0.4) +
  geom_text(aes(x = esfuerzo_max, label = paste0("~", pct(esfuerzo_pct))), hjust = -0.2, size = 3.1,
            family = FUENTE_GRAF, colour = col$navy_mid) +
  scale_fill_manual(values = c(`TRUE` = col$teal, `FALSE` = col$gris), guide = "none") +
  scale_x_continuous(labels = function(x) paste0(x, " %"), expand = expansion(mult = c(0, .14))) +
  labs(
    title = sprintf("Esfuerzo estimado para pagar el alquiler por comunidad autónoma, %d", ANIO_ULT),
    subtitle = paste0("Porcentaje del salario bruto mensual mediano (proyectado) para alquilar 80 m². ",
                      "Mediana de las 17 CCAA: ~", pct(median(g5_datos$esfuerzo_pct))),
    x = NULL, y = NULL, caption = paste0(nota_fuente, "\n", nota_estimacion)
  ) +
  tema + theme(panel.grid.major.y = element_blank())
guardar(g5, sprintf("g5_ranking_estimado_%d.png", ANIO_ULT), h = 6.6)

# G6. Canarias: esfuerzo con el SMI frente al esfuerzo con el salario mediano
nota_smi <- paste0(
  "Fuente: elaboración de ODESOCAN · Canarias en Datos a partir de Idealista (precio de oferta del alquiler, €/m²),\n",
  "BOE (Reales Decretos del SMI) e INE (Encuesta Anual de Estructura Salarial).\n",
  "Esfuerzo = alquiler mensual de 80 m² / (salario bruto anual / 12) × 100. SMI anual = 14 pagas.",
  if (!ultimo_incompleto) "" else sprintf("\nAlquiler de %d: %s.", anio_alq_max, criterio_ultimo))
g6_datos <- smi_canarias |>
  select(anio, `Con el SMI` = esfuerzo_smi_pct, `Con el salario mediano` = esfuerzo_salario_mediano_pct,
         origen_salario_mediano) |>
  pivot_longer(c(`Con el SMI`, `Con el salario mediano`), names_to = "serie", values_to = "esfuerzo") |>
  filter(!is.na(esfuerzo)) |>
  mutate(est = serie == "Con el salario mediano" & !is.na(origen_salario_mediano) & origen_salario_mediano != "real")
g6_fin <- filter(g6_datos, anio == max(anio))
g6 <- ggplot(g6_datos, aes(anio, esfuerzo, colour = serie)) +
  geom_hline(yintercept = 100, colour = col$red, linewidth = 0.5, linetype = "22") +
  annotate("text", x = min(g6_datos$anio) + 1, y = 102, hjust = 0, vjust = 0, size = 3, family = FUENTE_GRAF,
           colour = col$red, label = "100 % = el alquiler se lleva todo el salario") +
  geom_line(data = filter(g6_datos, !est), linewidth = 1.3) +
  geom_line(data = filter(g6_datos, serie == "Con el salario mediano", est | anio == ANIO_FIN),
            linewidth = 1.1, linetype = "42") +
  geom_point(data = filter(g6_datos, !est), size = 1.7) +
  geom_point(data = filter(g6_datos, est), shape = 21, fill = "white", size = 2.1, stroke = 1) +
  geom_text(data = g6_fin, aes(label = paste0(if_else(est, "~", ""), pct(esfuerzo))), hjust = -0.2,
            size = 3.3, fontface = "bold", family = FUENTE_GRAF, show.legend = FALSE) +
  scale_colour_manual(NULL, values = c("Con el SMI" = col$red, "Con el salario mediano" = col$teal)) +
  scale_x_continuous(breaks = seq(2008, max(g6_datos$anio), 2), expand = expansion(mult = c(.02, .1))) +
  scale_y_continuous(labels = function(x) paste0(x, " %"), limits = c(0, NA),
                     expand = expansion(mult = c(0, .06))) +
  labs(
    title = sprintf("Alquilar 80 m² en Canarias cuesta el %s del salario mínimo (%d)",
                    pct(smi_canarias$esfuerzo_smi_pct[smi_canarias$anio == max(smi_canarias$anio)]),
                    max(smi_canarias$anio)),
    subtitle = "Porcentaje del salario bruto mensual (anual / 12) necesario para alquilar 80 m² en Canarias.\nSalario mediano: línea discontinua = estimación (salario proyectado)",
    x = NULL, y = "% del salario bruto mensual", caption = nota_smi
  ) +
  tema
guardar(g6, "g6_canarias_smi_vs_salario_mediano.png", h = 5.9)

# G7. Ranking por CCAA con el SMI (último año)
g7 <- ggplot(ranking_smi, aes(esfuerzo_smi_pct, reorder(ccaa, esfuerzo_smi_pct), fill = cod == "05")) +
  geom_col(width = 0.72) +
  geom_vline(xintercept = 100, colour = col$red, linetype = "22", linewidth = 0.5) +
  geom_text(aes(label = pct(esfuerzo_smi_pct)), hjust = -0.15, size = 3.2, family = FUENTE_GRAF,
            colour = col$navy_mid) +
  scale_fill_manual(values = c(`TRUE` = col$teal, `FALSE` = col$gris), guide = "none") +
  scale_x_continuous(labels = function(x) paste0(x, " %"), expand = expansion(mult = c(0, .12))) +
  labs(
    title = sprintf("Esfuerzo para pagar el alquiler con el salario mínimo, %d", ANIO_FIN_SMI),
    subtitle = sprintf("Porcentaje del SMI (%s €/año, 14 pagas, prorrateado en 12 meses) para alquilar 80 m². Mediana de las 17 CCAA: %s",
                       format(smi$smi_anual[smi$anio == ANIO_FIN_SMI], big.mark = ".", decimal.mark = ","),
                       pct(median(ranking_smi$esfuerzo_smi_pct))),
    x = NULL, y = NULL,
    caption = paste0(
      "Fuente: elaboración de ODESOCAN · Canarias en Datos a partir de Idealista (precio de oferta del alquiler, €/m²)\n",
      "y BOE (Reales Decretos del SMI). Esfuerzo = alquiler mensual de 80 m² / (SMI anual / 12) × 100.",
      if (!ultimo_incompleto) "" else sprintf("\nAlquiler de %d: %s.", anio_alq_max, criterio_ultimo))
  ) +
  tema + theme(panel.grid.major.y = element_blank(), plot.subtitle = element_text(size = 9.5))
guardar(g7, sprintf("g7_ranking_smi_%d.png", ANIO_FIN_SMI), h = 6.6)

# --- 6. Resumen en consola ----------------------------------------------------

fin <- filter(serie_canarias, anio == ANIO_FIN)
message("\n==== RESUMEN ====")
message(sprintf("Canarias %d: alquiler 80 m² = %.0f €/mes | salario bruto mensual mediano = %.0f € | esfuerzo = %.1f %%",
                ANIO_FIN, fin$alquiler_mensual, fin$salario_mensual, fin$esfuerzo_pct))
message(sprintf("Mediana de las 17 CCAA: %.1f %% | Canarias: posición %d de 17 (1 = mayor esfuerzo) | diferencia %+.1f pp",
                fin$mediana_ccaa, fin$posicion_canarias, fin$dif_pp_vs_mediana_ccaa))
for (a in ANIOS_EST) {
  e <- filter(serie_canarias_ext, anio == a)
  message(sprintf("Canarias %d (estimación): alquiler 80 m² = %.0f €/mes | salario mensual proyectado = %.0f € | esfuerzo ~%.1f %% (%.1f-%.1f) | posición %d | mediana CCAA %.1f %%",
                  a, e$alquiler_mensual, e$salario_mensual, e$esfuerzo_pct, e$esfuerzo_min, e$esfuerzo_max,
                  e$posicion_canarias, e$mediana_ccaa))
}
for (a in c(2008L, 2018L, 2019L, ANIO_FIN, ANIO_FIN_SMI)) {
  e <- filter(smi_canarias, anio == a)
  if (nrow(e) == 1) message(sprintf("SMI Canarias %d: alquiler %.0f € | SMI/12 %.0f € | esfuerzo %.1f %% | nómina ordinaria %.0f € (%.1f %%) | posición %s | mediana CCAA %s",
                                    a, e$alquiler_mensual, e$smi_mensual_prorrateado, e$esfuerzo_smi_pct,
                                    e$smi_nomina_ordinaria, e$esfuerzo_smi_nomina_pct,
                                    ifelse(is.na(e$posicion_canarias_smi), "-", e$posicion_canarias_smi),
                                    ifelse(is.na(e$mediana_ccaa_smi), "-", sprintf("%.1f %%", e$mediana_ccaa_smi))))
}
message("Salidas en: ", dir_salida)
