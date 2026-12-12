suppressPackageStartupMessages({
  require_packages(c("dplyr", "glue", "purrr", "tibble", "tidyr"))
  library(dplyr)
  library(glue)
  library(purrr)
  library(tibble)
  library(tidyr)
})

# ----------------------------------------------------------------------------
# Inventario de algoritmos disponibles
# ----------------------------------------------------------------------------

projection_algorithms <- function() {
  algorithms <- character(0)
  if (requireNamespace("forecast", quietly = TRUE)) {
    algorithms <- c(algorithms, "ARIMA", "ETS")
  }
  if (requireNamespace("prophet", quietly = TRUE)) {
    algorithms <- c(algorithms, "Prophet")
  }
  if (requireNamespace("ranger", quietly = TRUE)) {
    algorithms <- c(algorithms, "RF")
  }
  if (requireNamespace("xgboost", quietly = TRUE)) {
    algorithms <- c(algorithms, "XGBoost")
  }
  if (length(algorithms) == 0) {
    stop("No hay algoritmos de proyección disponibles. Instala forecast, prophet, ranger o xgboost.", call. = FALSE)
  }
  algorithms
}

# ----------------------------------------------------------------------------
# Preparación de datos
# ----------------------------------------------------------------------------

prepare_model_input <- function(df, value_col) {
  group_cols <- intersect(c("ccaa", "genero"), names(df))
  df |>
    dplyr::mutate(
      periodo = as.integer(.data$periodo),
      value = as.numeric(.data[[value_col]])
    ) |>
    dplyr::filter(!is.na(.data$periodo), !is.na(.data$value)) |>
    dplyr::arrange(dplyr::across(dplyr::all_of(group_cols)), .data$periodo)
}

entity_key <- function(data, group_cols) {
  if (length(group_cols) == 0) {
    return(rep("serie", nrow(data)))
  }
  do.call(paste, c(data[group_cols], sep = " | "))
}

build_global_features <- function(prepared, group_cols) {
  prepared |>
    dplyr::mutate(.entity = entity_key(dplyr::pick(dplyr::all_of(group_cols)), group_cols)) |>
    dplyr::group_by(.data$.entity) |>
    dplyr::arrange(.data$periodo, .by_group = TRUE) |>
    dplyr::mutate(
      lag_1 = dplyr::lag(.data$value, 1),
      lag_2 = dplyr::lag(.data$value, 2),
      media_hist = dplyr::lag(dplyr::cummean(.data$value)),
      entity_id = factor(.data$.entity, levels = sort(unique(.data$.entity))),
      entity_id_int = as.integer(.data$entity_id)
    ) |>
    dplyr::ungroup() |>
    dplyr::filter(!is.na(.data$lag_1), !is.na(.data$lag_2), !is.na(.data$media_hist))
}

xgb_matrix <- function(data) {
  cols <- c("periodo", "lag_1", "lag_2", "media_hist", "entity_id_int")
  matrix(
    as.double(c(data$periodo, data$lag_1, data$lag_2, data$media_hist, data$entity_id_int)),
    nrow = nrow(data),
    ncol = length(cols),
    byrow = FALSE,
    dimnames = list(NULL, cols)
  )
}

# ----------------------------------------------------------------------------
# Fit + predicción por algoritmo
# ----------------------------------------------------------------------------

fit_predict_algorithm <- function(train_df, algorithm, h) {
  if (nrow(train_df) < 4 || h <= 0) {
    return(rep(NA_real_, h))
  }

  if (algorithm %in% c("ARIMA", "ETS")) {
    ts_obj <- stats::ts(train_df$value, start = min(train_df$periodo), frequency = 1)
    model <- tryCatch({
      if (identical(algorithm, "ARIMA")) {
        forecast::auto.arima(ts_obj, stepwise = TRUE, approximation = TRUE)
      } else {
        forecast::ets(ts_obj)
      }
    }, error = function(e) NULL)
    if (is.null(model)) return(rep(NA_real_, h))
    return(tryCatch(
      as.numeric(forecast::forecast(model, h = h)$mean),
      error = function(e) rep(NA_real_, h)
    ))
  }

  if (identical(algorithm, "Prophet")) {
    prophet_input <- tibble::tibble(
      ds = as.Date(sprintf("%d-01-01", train_df$periodo)),
      y = train_df$value
    )
    model <- tryCatch({
      suppressWarnings(suppressMessages(prophet::prophet(
        prophet_input,
        yearly.seasonality = FALSE,
        weekly.seasonality = FALSE,
        daily.seasonality = FALSE,
        n.changepoints = max(0, min(10, nrow(prophet_input) - 2))
      )))
    }, error = function(e) NULL)
    if (is.null(model)) return(rep(NA_real_, h))
    forecast <- tryCatch({
      future <- prophet::make_future_dataframe(model, periods = h, freq = "year")
      stats::predict(model, future)
    }, error = function(e) NULL)
    return(if (is.null(forecast)) rep(NA_real_, h) else as.numeric(tail(forecast$yhat, h)))
  }

  stop(sprintf("Algoritmo no soportado: %s", algorithm), call. = FALSE)
}

fit_global_algorithm <- function(train_df, algorithm) {
  if (nrow(train_df) < 10) return(NULL)

  if (identical(algorithm, "RF")) {
    return(tryCatch(
      ranger::ranger(
        value ~ periodo + lag_1 + lag_2 + media_hist + entity_id,
        data = train_df,
        num.trees = 500,
        seed = 42
      ),
      error = function(e) NULL
    ))
  }

  if (identical(algorithm, "XGBoost")) {
    return(tryCatch(
      xgboost::xgb.train(
        params = list(eta = 0.08, max_depth = 3, objective = "reg:squarederror"),
        data = xgboost::xgb.DMatrix(xgb_matrix(train_df), label = as.double(train_df$value)),
        nrounds = 120,
        verbose = 0
      ),
      error = function(e) NULL
    ))
  }

  stop(sprintf("Algoritmo global no soportado: %s", algorithm), call. = FALSE)
}

predict_global_algorithm <- function(model, newdata, algorithm) {
  if (is.null(model) || nrow(newdata) == 0) {
    return(rep(NA_real_, nrow(newdata)))
  }
  if (identical(algorithm, "RF")) {
    return(tryCatch(
      as.numeric(stats::predict(model, newdata)$predictions),
      error = function(e) rep(NA_real_, nrow(newdata))
    ))
  }
  if (identical(algorithm, "XGBoost")) {
    return(tryCatch(
      as.numeric(stats::predict(model, xgboost::xgb.DMatrix(xgb_matrix(newdata)))),
      error = function(e) rep(NA_real_, nrow(newdata))
    ))
  }
  stop(sprintf("Algoritmo global no soportado: %s", algorithm), call. = FALSE)
}

# ----------------------------------------------------------------------------
# Validación cruzada temporal (rolling origin) — más robusta que hold-out
# ----------------------------------------------------------------------------

# Para cada fold k = 1..K, entrenamos hasta T - K + (k-1) y validamos T - K + k.
# Devuelve una tibble con observado y predicho por (variable, algoritmo, fold,
# grupo, periodo).
temporal_cv_per_series <- function(prepared, value_col, algorithm, cv_folds, min_points) {
  group_cols <- intersect(c("ccaa", "genero"), names(prepared))

  prepared |>
    dplyr::group_by(dplyr::across(dplyr::all_of(group_cols))) |>
    dplyr::group_split() |>
    purrr::map_dfr(function(group_df) {
      periods <- sort(unique(group_df$periodo))
      if (length(periods) < min_points + cv_folds) {
        return(tibble::tibble())
      }

      results <- list()
      for (k in seq_len(cv_folds)) {
        target <- periods[length(periods) - cv_folds + k]
        train_df <- dplyr::filter(group_df, .data$periodo < target)
        test_df  <- dplyr::filter(group_df, .data$periodo == target)
        if (nrow(test_df) == 0 || nrow(train_df) < min_points) next
        pred <- fit_predict_algorithm(train_df, algorithm, h = 1L)[[1]]
        row <- tibble::tibble(
          variable = value_col,
          algoritmo = algorithm,
          fold = k,
          periodo = target,
          observado = test_df$value[[1]],
          predicho = pred
        )
        for (gc in group_cols) row[[gc]] <- group_df[[gc]][[1]]
        results[[length(results) + 1L]] <- row
      }

      dplyr::bind_rows(results)
    })
}

temporal_cv_global <- function(prepared, value_col, algorithm, cv_folds, min_points) {
  group_cols <- intersect(c("ccaa", "genero"), names(prepared))
  features <- build_global_features(prepared, group_cols)
  if (nrow(features) == 0) return(tibble::tibble())

  all_periods <- sort(unique(features$periodo))
  if (length(all_periods) < min_points + cv_folds) return(tibble::tibble())

  results <- list()
  for (k in seq_len(cv_folds)) {
    target <- all_periods[length(all_periods) - cv_folds + k]
    train <- dplyr::filter(features, .data$periodo < target)
    test  <- dplyr::filter(features, .data$periodo == target)
    if (nrow(test) == 0 || nrow(train) < 10) next
    model <- fit_global_algorithm(train, algorithm)
    preds <- predict_global_algorithm(model, test, algorithm)
    row <- test |>
      dplyr::transmute(
        dplyr::across(dplyr::all_of(group_cols)),
        variable = value_col,
        algoritmo = algorithm,
        fold = k,
        periodo = .data$periodo,
        observado = .data$value,
        predicho = preds
      )
    results[[length(results) + 1L]] <- row
  }
  dplyr::bind_rows(results)
}

evaluate_with_temporal_cv <- function(tables, value_cols, cv_folds = 3L, min_points = 5L) {
  algorithms <- projection_algorithms()

  predictions <- purrr::imap_dfr(
    tables,
    function(df, value_col) {
      prepared <- prepare_model_input(df, value_col)
      if (nrow(prepared) == 0) return(tibble::tibble())
      purrr::map_dfr(algorithms, function(algorithm) {
        if (algorithm %in% c("RF", "XGBoost")) {
          temporal_cv_global(prepared, value_col, algorithm, cv_folds, min_points)
        } else {
          temporal_cv_per_series(prepared, value_col, algorithm, cv_folds, min_points)
        }
      })
    }
  )

  if (nrow(predictions) == 0) {
    fallback <- if ("ETS" %in% algorithms) "ETS" else algorithms[[1]]
    log_event("WARN", glue("No se pudieron validar algoritmos; se usará {fallback}"))
    return(list(selected_algorithm = fallback, metrics = tibble::tibble(), predictions = predictions))
  }

  variable_metrics <- predictions |>
    dplyr::filter(!is.na(.data$observado), !is.na(.data$predicho)) |>
    dplyr::group_by(.data$variable, .data$algoritmo) |>
    dplyr::summarise(
      n_valid = dplyr::n(),
      mae = mean(abs(.data$observado - .data$predicho), na.rm = TRUE),
      scale = mean(abs(.data$observado), na.rm = TRUE),
      nmae = dplyr::if_else(is.na(.data$scale) | .data$scale == 0, .data$mae, .data$mae / .data$scale),
      .groups = "drop"
    )

  expected <- predictions |>
    dplyr::filter(!is.na(.data$observado)) |>
    dplyr::group_by(.data$variable, .data$algoritmo) |>
    dplyr::summarise(n_expected = dplyr::n(), .groups = "drop")

  variable_metrics <- expected |>
    dplyr::left_join(variable_metrics, by = c("variable", "algoritmo")) |>
    dplyr::mutate(
      n_valid = tidyr::replace_na(.data$n_valid, 0L),
      cobertura = dplyr::if_else(.data$n_expected > 0, .data$n_valid / .data$n_expected, 0),
      candidato_variable = .data$cobertura >= 0.70 & !is.na(.data$nmae)
    )

  global_metrics <- variable_metrics |>
    dplyr::group_by(.data$algoritmo) |>
    dplyr::summarise(
      variables_evaluadas = dplyr::n_distinct(.data$variable),
      variables_validas = sum(.data$candidato_variable, na.rm = TRUE),
      cobertura_media = mean(.data$cobertura, na.rm = TRUE),
      error_global = mean(.data$nmae[.data$candidato_variable], na.rm = TRUE),
      candidato_global = .data$variables_validas == .data$variables_evaluadas & !is.na(.data$error_global),
      .groups = "drop"
    ) |>
    dplyr::arrange(.data$error_global)

  if (any(global_metrics$candidato_global, na.rm = TRUE)) {
    selected <- global_metrics |>
      dplyr::filter(.data$candidato_global) |>
      dplyr::slice_min(.data$error_global, n = 1, with_ties = FALSE) |>
      dplyr::pull(.data$algoritmo)
  } else {
    selected <- global_metrics |>
      dplyr::arrange(dplyr::desc(.data$variables_validas), .data$error_global) |>
      dplyr::slice(1) |>
      dplyr::pull(.data$algoritmo)
    log_event("WARN", glue("Ningún algoritmo cubrió todas las variables; se usa {selected} por mejor cobertura/error."))
  }

  log_event("INFO", glue("CV temporal: {cv_folds} folds, métrica = NMAE global"))
  print(global_metrics)
  log_event("OK", glue("Algoritmo seleccionado: {selected}"))

  list(
    selected_algorithm = selected,
    metrics = global_metrics,
    variable_metrics = variable_metrics,
    predictions = predictions
  )
}

# ----------------------------------------------------------------------------
# Proyección: real + proyectado hasta horizon_year
# ----------------------------------------------------------------------------

project_global_series <- function(df, value_col, target_year, algorithm, min_points = 5L) {
  group_cols <- intersect(c("ccaa", "genero"), names(df))
  prepared <- prepare_model_input(df, value_col)

  actual <- prepared |>
    dplyr::mutate(origen = "real") |>
    dplyr::select(dplyr::all_of(group_cols), "periodo", "origen", "value")

  features <- build_global_features(prepared, group_cols)
  model <- fit_global_algorithm(features, algorithm)
  entity_levels <- if (nrow(features) > 0) levels(features$entity_id) else character(0)

  projected <- prepared |>
    dplyr::group_by(dplyr::across(dplyr::all_of(group_cols))) |>
    dplyr::group_split() |>
    purrr::map_dfr(function(group_df) {
      if (is.null(model) || dplyr::n_distinct(group_df$periodo) < min_points) return(tibble::tibble())
      group_df <- dplyr::arrange(group_df, .data$periodo)
      last_period <- max(group_df$periodo, na.rm = TRUE)
      if (last_period >= target_year) return(tibble::tibble())

      entity <- entity_key(group_df[1, group_cols, drop = FALSE], group_cols)[[1]]
      entity_int <- match(entity, entity_levels)
      if (is.na(entity_int)) return(tibble::tibble())

      vals_hist <- group_df$value
      future_periods <- seq.int(last_period + 1L, target_year)
      rows <- list()
      for (period in future_periods) {
        n <- length(vals_hist)
        if (n < 2) next
        newdata <- tibble::tibble(
          periodo = period,
          lag_1 = vals_hist[[n]],
          lag_2 = vals_hist[[n - 1L]],
          media_hist = mean(vals_hist, na.rm = TRUE),
          entity_id = factor(entity, levels = entity_levels),
          entity_id_int = entity_int
        )
        pred <- predict_global_algorithm(model, newdata, algorithm)[[1]]
        if (is.na(pred)) next
        row <- tibble::tibble(periodo = period, origen = "proyeccion", value = pred)
        for (gc in group_cols) row[[gc]] <- group_df[[gc]][[1]]
        rows[[length(rows) + 1L]] <- row |>
          dplyr::select(dplyr::all_of(group_cols), "periodo", "origen", "value")
        vals_hist <- c(vals_hist, pred)
      }
      dplyr::bind_rows(rows)
    })

  dplyr::bind_rows(actual, projected) |>
    dplyr::arrange(dplyr::across(dplyr::all_of(group_cols)), .data$periodo, .data$origen) |>
    dplyr::rename(!!value_col := value)
}

project_series <- function(df, value_col, target_year, algorithm, min_points = 5L) {
  group_cols <- intersect(c("ccaa", "genero"), names(df))

  if (algorithm %in% c("RF", "XGBoost")) {
    return(project_global_series(df, value_col, target_year, algorithm, min_points))
  }

  prepared <- prepare_model_input(df, value_col)

  actual <- prepared |>
    dplyr::mutate(origen = "real") |>
    dplyr::select(dplyr::all_of(group_cols), "periodo", "origen", "value")

  projected <- prepared |>
    dplyr::group_by(dplyr::across(dplyr::all_of(group_cols))) |>
    dplyr::group_split() |>
    purrr::map_dfr(function(group_df) {
      if (dplyr::n_distinct(group_df$periodo) < min_points) return(tibble::tibble())
      last_period <- max(group_df$periodo, na.rm = TRUE)
      if (last_period >= target_year) return(tibble::tibble())
      future_periods <- seq.int(last_period + 1L, target_year)
      preds <- fit_predict_algorithm(group_df, algorithm, length(future_periods))
      future_rows <- tibble::tibble(
        periodo = future_periods,
        origen = "proyeccion",
        value = as.numeric(preds)
      ) |>
        dplyr::filter(!is.na(.data$value))
      for (gc in group_cols) future_rows[[gc]] <- group_df[[gc]][[1]]
      future_rows |>
        dplyr::select(dplyr::all_of(group_cols), "periodo", "origen", "value")
    })

  dplyr::bind_rows(actual, projected) |>
    dplyr::arrange(dplyr::across(dplyr::all_of(group_cols)), .data$periodo, .data$origen) |>
    dplyr::rename(!!value_col := value)
}

# ----------------------------------------------------------------------------
# Reconciliación por sexo de las proyecciones
# ----------------------------------------------------------------------------
#
# Problema. Cada serie (ccaa × genero) se proyecta por separado, de modo que
# hombres y mujeres proyectados no tienen por qué agregarse al total
# proyectado. En los años oficiales sí cuadran por construcción
# (2_transformacion): el total de t_mental es la media ponderada por censo de
# hombres y mujeres, y la DHD por sexo se imputa a partir del total. Sin este
# paso, en Canarias 2026 hombres + mujeres quedaba un 4 % por debajo del total
# en antidep_anual_total y un 7 % por encima en hipno_anual_total.
#
# Coherencia exigida, en "masa" = valor × población:
#   - censo:   pob_total = pob_h + pob_m
#   - tasas:   total × (pob_h + pob_m) = h × pob_h + m × pob_m
#              (t_mental, antidep_ajustado, hipno_ajustado, suicidios)
#
# Regla por terna (ccaa, periodo, variable), sin tocar nunca un dato real:
#   1. Las tres cifras reales           -> no se modifica nada.
#   2. Total proyectado y ambos sexos   -> agregación (bottom-up): el total se
#      reales                              recalcula a partir de los sexos.
#   3. Resto de casos (total real o     -> reparto (top-down): se conserva el
#      proyectado con algún sexo           total y se reparte su masa entre los
#      proyectado)                         sexos proyectados.
#        - Ambos sexos proyectados: se reparte según la cuota de cada sexo.
#            · censo, t_mental, suicidios: cuota proyectada,
#              h × pob_h / (h × pob_h + m × pob_m) (equivale a reescalar h y m
#              por el mismo factor, así que la razón m/h y la brecha_rel que
#              resultaba de la proyección se conservan).
#            · antidep_ajustado, hipno_ajustado: la DHD por sexo no se observa
#              nunca; en los años oficiales se imputa con la razón de la
#              prevalencia, razon = t_mental_m / t_mental_h
#              (impute_gender_with_ratio, 2_transformacion). Se aplica la misma
#              fórmula con la t_mental ya reconciliada del año:
#                h = total × (pob_h + pob_m) / (pob_h + razon × pob_m),
#                m = razon × h
#              Así el método es idéntico en años oficiales y proyectados y se
#              evita arrastrar series por sexo planas (paseo aleatorio en
#              ARIMA) que solo son proyecciones de una imputación. Si no hay
#              razón para ese año, se usa la cuota proyectada.
#        - Un solo sexo proyectado: absorbe la diferencia total − sexo real.
#
# Orden: censo primero (es el peso de todo lo demás), después t_mental y
# suicidios, y por último los fármacos, que usan la razón de t_mental ya
# reconciliada. Las variables derivadas (n_personas_tm, antidep_anual_total,
# hipno_anual_total, n_suicidios, brecha_rel) se recalculan después, en
# run_modelado(), sobre los valores reconciliados.
# ----------------------------------------------------------------------------

is_real_origen <- function(x) !is.na(x) & x == "real"

# Núcleo del reparto, en masas. share_h_override permite imponer la cuota de
# hombres (p. ej. la derivada de la razón de t_mental) donde no sea NA.
reconcile_masses <- function(m_total, m_hombres, m_mujeres,
                             real_total, real_hombres, real_mujeres,
                             share_h_override = NULL) {
  completa <- !is.na(m_total) & !is.na(m_hombres) & !is.na(m_mujeres)
  todo_real <- real_total & real_hombres & real_mujeres
  agregar <- completa & !todo_real & !real_total & real_hombres & real_mujeres
  repartir <- completa & !todo_real & !agregar
  ambos_proy <- repartir & !real_hombres & !real_mujeres
  solo_h_proy <- repartir & !real_hombres & real_mujeres
  solo_m_proy <- repartir & real_hombres & !real_mujeres

  suma_sexos <- m_hombres + m_mujeres
  share_h <- dplyr::if_else(!is.na(suma_sexos) & suma_sexos > 0, m_hombres / suma_sexos, NA_real_)
  if (!is.null(share_h_override)) {
    share_h <- dplyr::coalesce(share_h_override, share_h)
  }

  list(
    total = dplyr::if_else(agregar, suma_sexos, m_total),
    hombres = dplyr::case_when(
      ambos_proy ~ m_total * share_h,
      solo_h_proy ~ m_total - m_mujeres,
      TRUE ~ m_hombres
    ),
    mujeres = dplyr::case_when(
      ambos_proy ~ m_total * (1 - share_h),
      solo_m_proy ~ m_total - m_hombres,
      TRUE ~ m_mujeres
    ),
    ajustada = agregar | repartir,
    agregar = agregar,
    repartir = repartir
  )
}

# Devuelve `data` con los valores de la variable sustituidos en las ternas
# ajustadas. `nuevos` es la tabla ancha con val_total / val_hombres /
# val_mujeres ya reconciliados.
write_back_by_genero <- function(data, nuevos, value_col) {
  long <- nuevos |>
    dplyr::select("ccaa", "periodo", "val_total", "val_hombres", "val_mujeres") |>
    tidyr::pivot_longer(
      c("val_total", "val_hombres", "val_mujeres"),
      names_to = "genero",
      names_prefix = "val_",
      values_to = ".nuevo"
    ) |>
    dplyr::filter(!is.na(.data$.nuevo))

  data |>
    dplyr::left_join(long, by = c("ccaa", "periodo", "genero")) |>
    dplyr::mutate(!!value_col := dplyr::coalesce(.data$.nuevo, .data[[value_col]])) |>
    dplyr::select(-".nuevo")
}

log_reconciliation <- function(value_col, before_rel, res) {
  n_aj <- sum(res$ajustada, na.rm = TRUE)
  max_dev <- suppressWarnings(max(abs(before_rel[res$ajustada]), na.rm = TRUE))
  log_event(
    "INFO",
    sprintf(
      "Reconciliación %s: %s ternas ajustadas (%s reparto top-down, %s agregación) | desvío máx. previo = %s%%",
      value_col,
      n_aj,
      sum(res$repartir, na.rm = TRUE),
      sum(res$agregar, na.rm = TRUE),
      if (is.finite(max_dev)) format(round(100 * max_dev, 2), nsmall = 2) else "0"
    )
  )
}

reconcile_censo_by_sex <- function(data, value_col = "censo") {
  w <- pivot_by_genero(data, value_col, paste0(value_col, "_origen"))
  res <- reconcile_masses(
    w$val_total, w$val_hombres, w$val_mujeres,
    is_real_origen(w$org_total), is_real_origen(w$org_hombres), is_real_origen(w$org_mujeres)
  )
  log_reconciliation(value_col, (w$val_hombres + w$val_mujeres) / w$val_total - 1, res)

  nuevos <- w |>
    dplyr::mutate(
      val_total = dplyr::if_else(res$ajustada, res$total, NA_real_),
      val_hombres = dplyr::if_else(res$ajustada, res$hombres, NA_real_),
      val_mujeres = dplyr::if_else(res$ajustada, res$mujeres, NA_real_)
    )
  write_back_by_genero(data, nuevos, value_col)
}

# Tasas ponderadas por población. `razon` (opcional): tabla ccaa, periodo,
# razon = m/h con la que repartir el total, como en impute_gender_with_ratio().
reconcile_rate_by_sex <- function(data, value_col, razon = NULL, census_col = "censo") {
  pob <- data |>
    dplyr::filter(.data$genero %in% c("hombres", "mujeres")) |>
    dplyr::select("ccaa", "periodo", "genero", pob = dplyr::all_of(census_col)) |>
    tidyr::pivot_wider(names_from = "genero", values_from = "pob", names_prefix = "pob_")

  w <- pivot_by_genero(data, value_col, paste0(value_col, "_origen")) |>
    dplyr::left_join(pob, by = c("ccaa", "periodo"))
  if (!is.null(razon)) {
    w <- dplyr::left_join(w, razon, by = c("ccaa", "periodo"))
  }

  pob_total <- w$pob_hombres + w$pob_mujeres
  m_total <- w$val_total * pob_total
  m_hombres <- w$val_hombres * w$pob_hombres
  m_mujeres <- w$val_mujeres * w$pob_mujeres

  share_h_override <- NULL
  if (!is.null(razon)) {
    share_h_override <- dplyr::if_else(
      !is.na(w$razon) & w$razon > 0,
      w$pob_hombres / (w$pob_hombres + w$razon * w$pob_mujeres),
      NA_real_
    )
  }

  res <- reconcile_masses(
    m_total, m_hombres, m_mujeres,
    is_real_origen(w$org_total), is_real_origen(w$org_hombres), is_real_origen(w$org_mujeres),
    share_h_override = share_h_override
  )
  log_reconciliation(value_col, (m_hombres + m_mujeres) / m_total - 1, res)

  nuevos <- w |>
    dplyr::mutate(
      val_total = dplyr::if_else(res$ajustada, res$total / pob_total, NA_real_),
      val_hombres = dplyr::if_else(res$ajustada, res$hombres / .data$pob_hombres, NA_real_),
      val_mujeres = dplyr::if_else(res$ajustada, res$mujeres / .data$pob_mujeres, NA_real_)
    )
  write_back_by_genero(data, nuevos, value_col)
}

razon_t_mental <- function(data) {
  data |>
    dplyr::filter(.data$genero %in% c("hombres", "mujeres")) |>
    dplyr::select("ccaa", "periodo", "genero", "t_mental") |>
    tidyr::pivot_wider(names_from = "genero", values_from = "t_mental") |>
    dplyr::transmute(
      ccaa = .data$ccaa,
      periodo = .data$periodo,
      razon = dplyr::if_else(
        !is.na(.data$hombres) & .data$hombres > 0 & !is.na(.data$mujeres),
        .data$mujeres / .data$hombres,
        NA_real_
      )
    )
}

reconcile_sex_projections <- function(data) {
  data <- reconcile_censo_by_sex(data, "censo")
  data <- reconcile_rate_by_sex(data, "t_mental")
  data <- reconcile_rate_by_sex(data, "suicidios")
  razon <- razon_t_mental(data)
  data <- reconcile_rate_by_sex(data, "antidep_ajustado", razon = razon)
  data <- reconcile_rate_by_sex(data, "hipno_ajustado", razon = razon)
  data
}

# Variables de recuento derivadas y la tasa de la que salen (para la QA).
sex_coherence_count_cols <- function() {
  c(
    n_personas_tm = "t_mental",
    antidep_anual_total = "antidep_ajustado",
    hipno_anual_total = "hipno_ajustado",
    n_suicidios = "suicidios"
  )
}

# ----------------------------------------------------------------------------
# Etiquetas (variables auxiliares para tooltip)
# ----------------------------------------------------------------------------

add_label_variables <- function(df) {
  df |>
    dplyr::mutate(
      n_personas_tm = dplyr::if_else(
        !is.na(.data$t_mental) & !is.na(.data$censo),
        round((.data$t_mental / 100) * .data$censo),
        NA_real_
      ),
      antidep_anual_total = dplyr::if_else(
        !is.na(.data$antidep_ajustado) & !is.na(.data$censo),
        round((.data$antidep_ajustado / 1000) * 365 * .data$censo),
        NA_real_
      ),
      hipno_anual_total = dplyr::if_else(
        !is.na(.data$hipno_ajustado) & !is.na(.data$censo),
        round((.data$hipno_ajustado / 1000) * 365 * .data$censo),
        NA_real_
      ),
      n_suicidios = dplyr::if_else(
        !is.na(.data$suicidios) & !is.na(.data$censo),
        round((.data$suicidios / 100000) * .data$censo),
        NA_real_
      )
    )
}

# ----------------------------------------------------------------------------
# Pipeline principal
# ----------------------------------------------------------------------------

run_modelado <- function(cfg) {
  log_event("INFO", "Iniciando modelado")

  ced_saludmental_real <- load_named_rds(cfg$transform_dir, c("ced_saludmental"))$ced_saludmental

  # Variables a proyectar (las primarias). brecha_rel se recalcula post-hoc.
  primary_vars <- c("t_mental", "antidep_ajustado", "hipno_ajustado", "suicidios", "censo")

  primary_tables <- purrr::set_names(primary_vars) |>
    purrr::map(function(v) {
      ced_saludmental_real |>
        dplyr::select(dplyr::all_of(c("ccaa", "periodo", "genero", v))) |>
        dplyr::filter(!is.na(.data[[v]]))
    })

  selection <- evaluate_with_temporal_cv(
    primary_tables,
    primary_vars,
    cv_folds = cfg$cv_folds,
    min_points = 5L
  )
  selected_algorithm <- selection$selected_algorithm
  target_year <- cfg$horizon_year

  projected <- purrr::imap(primary_tables, function(df, v) {
    out <- project_series(df, v, target_year, selected_algorithm)
    # Renombramos `origen` a `<v>_origen` para que cada variable conserve su
    # marca real/proyeccion sin colisionar al hacer full_join.
    dplyr::rename(out, !!paste0(v, "_origen") := "origen")
  })

  # Combinar por (ccaa, periodo, genero); origen global se deriva después.
  ced_modelado <- purrr::reduce(
    projected,
    function(left, right) {
      dplyr::full_join(left, right, by = c("ccaa", "periodo", "genero"))
    }
  )

  # Reconciliación por sexo: hombres/mujeres proyectados coherentes con el
  # total (ver sección "Reconciliación por sexo de las proyecciones"). Usa las
  # marcas `<v>_origen` para no tocar nunca un dato real.
  ced_modelado <- reconcile_sex_projections(ced_modelado)

  # `origen` global: "real" si todas las variables presentes son reales,
  # "proyeccion" si al menos una es proyectada.
  origen_cols <- paste0(primary_vars, "_origen")
  origen_present <- intersect(origen_cols, names(ced_modelado))

  ced_modelado$origen <- apply(
    ced_modelado[, origen_present, drop = FALSE],
    1,
    function(row) {
      vals <- row[!is.na(row)]
      if (length(vals) == 0) return(NA_character_)
      if (any(vals == "proyeccion")) return("proyeccion") else return("real")
    }
  )

  # Las marcas por variable (`<v>_origen`) se conservan en el RDS de modelado:
  # la QA de coherencia sexo-total las necesita (aquí y en 4_carga). La carga
  # las elimina antes de exportar el CSV/XLSX y escribir en Supabase.

  # Recalcular brecha_rel desde t_mental hombres/mujeres (en real + proyectado)
  brecha <- ced_modelado |>
    dplyr::filter(.data$genero %in% c("hombres", "mujeres")) |>
    dplyr::select("ccaa", "periodo", "origen", "genero", "t_mental") |>
    tidyr::pivot_wider(names_from = "genero", values_from = "t_mental") |>
    dplyr::mutate(
      brecha_rel = dplyr::if_else(
        !is.na(.data$mujeres) & .data$mujeres != 0,
        ((.data$mujeres - .data$hombres) / .data$mujeres) * 100,
        NA_real_
      )
    ) |>
    dplyr::select("ccaa", "periodo", "origen", "brecha_rel")

  ced_modelado <- ced_modelado |>
    dplyr::left_join(brecha, by = c("ccaa", "periodo", "origen")) |>
    add_label_variables() |>
    dplyr::arrange(.data$ccaa, .data$periodo, .data$genero, .data$origen)

  assert_unique_keys(ced_modelado, c("ccaa", "periodo", "genero", "origen"), "ced_saludmental modelado")
  assert_sex_total_coherence(
    ced_modelado,
    "ced_saludmental modelado",
    rate_cols = c("t_mental", "antidep_ajustado", "hipno_ajustado", "suicidios"),
    census_col = "censo",
    count_cols = sex_coherence_count_cols()
  )
  log_series_coverage(ced_modelado, "ced_saludmental modelado")

  save_named_rds(list(ced_saludmental = ced_modelado), cfg$model_dir)
  saveRDS(selection, file.path(cfg$model_dir, "seleccion_algoritmo_proyeccion.rds"))
  utils::write.csv2(selection$metrics,
                    file.path(cfg$model_dir, "seleccion_algoritmo_proyeccion_global.csv"),
                    row.names = FALSE)
  utils::write.csv2(selection$variable_metrics,
                    file.path(cfg$model_dir, "seleccion_algoritmo_proyeccion_variables.csv"),
                    row.names = FALSE)
  log_event("OK", glue("Modelado completado: algoritmo={selected_algorithm} | proyección hasta {target_year}"))

  invisible(list(ced_saludmental = ced_modelado))
}
