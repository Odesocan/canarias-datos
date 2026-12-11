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

alq_anual <- alq_mensual |>
  mutate(anio = as.integer(format(fecha, "%Y"))) |>
  group_by(cod, anio) |>
  summarise(n_meses = n(), precio_m2 = mean(precio_m2), .groups = "drop")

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

# --- 4. Exportación -----------------------------------------------------------

exportar <- function(df, nombre) {
  write_excel_csv2(mutate(df, across(where(is.double), ~ round(.x, 2))),
                   file.path(dir_salida, nombre), na = "")
}

exportar(esfuerzo,                   "01_esfuerzo_ccaa_anual_completo.csv")
exportar(serie_canarias,             "02_serie_canarias_vs_ccaa.csv")
exportar(ranking_fin,                sprintf("03_ranking_ccaa_%d.csv", ANIO_FIN))
exportar(descomp,                    "04_descomposicion_alquiler_salario.csv")
exportar(sensibilidad,               "05_sensibilidad_media_vs_mediana_canarias.csv")
exportar(canarias_sexo,              "06_canarias_por_sexo.csv")
exportar(alquiler_reciente_canarias, "07_alquiler_canarias_posterior_eaes.csv")
exportar(pipeline,                   "08_contraste_pipeline_vivienda.csv")

# --- 5. Gráficos (paleta ODESOCAN) --------------------------------------------

col <- list(teal = "#00C8B4", teal_dark = "#009E8E", navy = "#0D1B2A", navy_mid = "#1A2F45",
            red = "#FF4757", muted = "#6B8CA5", grid = "#EEF3F8", gris = "#C9D6E2")

nota_fuente <- paste0(
  "Fuente: elaboración de ODESOCAN · Canarias en Datos a partir de Idealista (precio de oferta del alquiler, €/m²)\n",
  "e INE, Encuesta Anual de Estructura Salarial (ganancia bruta anual mediana).\n",
  "Esfuerzo = alquiler mensual de una vivienda de ", SUPERFICIE_M2,
  " m² / salario bruto anual mediano entre 12 × 100."
)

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

pct <- function(x, acc = 1) paste0(format(round(x, acc), decimal.mark = ",", nsmall = acc), " %")

guardar <- function(p, nombre, w = 9, h = 5.6) {
  ggsave(file.path(dir_salida, nombre), p, width = w, height = h, dpi = 200, bg = "white")
}

# G1. Evolución: Canarias frente al rango y la mediana de las CCAA
g1_datos <- serie_canarias
g1 <- ggplot(g1_datos, aes(anio)) +
  geom_ribbon(data = filter(g1_datos, !is.na(minimo_ccaa)),
              aes(ymin = minimo_ccaa, ymax = maximo_ccaa, fill = "Rango entre CCAA (mín.–máx.)"),
              alpha = 1) +
  geom_line(data = filter(g1_datos, !is.na(mediana_ccaa)),
            aes(y = mediana_ccaa, colour = "Mediana de las 17 CCAA"), linewidth = 0.9, linetype = "22") +
  geom_line(aes(y = esfuerzo_pct, colour = "Canarias"), linewidth = 1.4) +
  geom_point(aes(y = esfuerzo_pct, colour = "Canarias"), size = 1.8) +
  geom_text(data = filter(g1_datos, anio %in% c(min(anio), ANIO_BASE, ANIO_FIN)),
            aes(y = esfuerzo_pct, label = pct(esfuerzo_pct)), vjust = -1, size = 3.3,
            colour = col$teal_dark, fontface = "bold", family = FUENTE_GRAF) +
  scale_colour_manual(NULL, values = c("Canarias" = col$teal, "Mediana de las 17 CCAA" = col$navy)) +
  scale_fill_manual(NULL, values = c("Rango entre CCAA (mín.–máx.)" = "#E4EDF5")) +
  scale_x_continuous(breaks = seq(2008, ANIO_FIN, 2)) +
  scale_y_continuous(labels = function(x) paste0(x, " %"), limits = c(0, NA),
                     expand = expansion(mult = c(0, .08))) +
  labs(
    title = sprintf("En %d, alquilar 80 m² en Canarias costaba el %s del salario mediano", ANIO_FIN,
                    pct(g1_datos$esfuerzo_pct[g1_datos$anio == ANIO_FIN])),
    subtitle = sprintf("Porcentaje del salario bruto mensual mediano necesario para alquilar 80 m². Canarias, %d-%d; resto de CCAA, %d-%d",
                       min(g1_datos$anio), ANIO_FIN, anios_panel[1], ANIO_FIN),
    x = NULL, y = "% del salario bruto mensual", caption = nota_fuente
  ) +
  guides(colour = guide_legend(order = 1), fill = guide_legend(order = 2)) +
  tema
guardar(g1, "g1_evolucion_canarias_vs_ccaa.png")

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

# G3. Canarias: índice del alquiler y del salario (base 2015 = 100)
g3_datos <- principal |>
  filter(cod == "05") |>
  mutate(Alquiler = precio_m2 / precio_m2[anio == ANIO_BASE] * 100,
         `Salario mediano` = salario_anual / salario_anual[anio == ANIO_BASE] * 100) |>
  select(anio, Alquiler, `Salario mediano`) |>
  pivot_longer(-anio, names_to = "serie", values_to = "indice")
g3 <- ggplot(g3_datos, aes(anio, indice, colour = serie)) +
  geom_hline(yintercept = 100, colour = col$muted, linewidth = 0.4) +
  geom_line(linewidth = 1.3) +
  geom_point(size = 1.7) +
  geom_text(data = filter(g3_datos, anio == ANIO_FIN),
            aes(label = format(round(indice), decimal.mark = ",")), hjust = -0.4, size = 3.4,
            fontface = "bold", family = FUENTE_GRAF, show.legend = FALSE) +
  scale_colour_manual(NULL, values = c("Alquiler" = col$red, "Salario mediano" = col$navy)) +
  scale_x_continuous(breaks = seq(2008, ANIO_FIN, 2), expand = expansion(mult = c(.02, .06))) +
  labs(
    title = sprintf("Canarias, %d-%d: el alquiler %s y el salario mediano sube un %s", ANIO_BASE, ANIO_FIN,
                    if (max(g3_datos$indice[g3_datos$serie == "Alquiler" & g3_datos$anio == ANIO_FIN]) >= 200)
                      "se duplica" else "sube mucho más",
                    pct(g3_datos$indice[g3_datos$serie == "Salario mediano" & g3_datos$anio == ANIO_FIN] - 100, 0)),
    subtitle = sprintf("Índice %d = 100. Precio de oferta del alquiler (€/m²) y ganancia bruta anual mediana, en euros corrientes",
                       ANIO_BASE),
    x = NULL, y = sprintf("Índice (%d = 100)", ANIO_BASE),
    caption = "Fuente: elaboración de ODESOCAN · Canarias en Datos a partir de Idealista e INE (Encuesta Anual de Estructura Salarial).\nEl índice del alquiler usa el precio medio anual de oferta (€/m²); el del salario, la ganancia bruta anual mediana."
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

# --- 6. Resumen en consola ----------------------------------------------------

fin <- filter(serie_canarias, anio == ANIO_FIN)
message("\n==== RESUMEN ====")
message(sprintf("Canarias %d: alquiler 80 m² = %.0f €/mes | salario bruto mensual mediano = %.0f € | esfuerzo = %.1f %%",
                ANIO_FIN, fin$alquiler_mensual, fin$salario_mensual, fin$esfuerzo_pct))
message(sprintf("Mediana de las 17 CCAA: %.1f %% | Canarias: posición %d de 17 (1 = mayor esfuerzo) | diferencia %+.1f pp",
                fin$mediana_ccaa, fin$posicion_canarias, fin$dif_pp_vs_mediana_ccaa))
message("Salidas en: ", dir_salida)
