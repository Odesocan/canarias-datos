# precio_venta: agregado provincia → CCAA independiente de la plataforma

Fecha: 2026-12-11 · Área: Vivienda · Indicador afectado: `precio_venta` (€/m²)

## Qué pasaba

`precio_venta` llega por provincia (`1_extraccion/precio_venta_historico.rds` y
`precio_venta_mensual.rds`, fuente `legacy_bootstrap`) y se agrega a CCAA con una
media simple en `prepare_price_locations()` → `normalize_provincia_name()` /
`province_to_ccaa()` (`R/pipeline_utils.R`).

Las provincias de entrada ya vienen en ASCII («Almeria Provincia»). El fallo
estaba en el segundo paso: `normalize_provincia_name()` devuelve el nombre
canónico con tilde («Almería») y `province_to_ccaa()` lo vuelve a pasar por
`normalize_key()`, que usaba `iconv(x, from = "", to = "ASCII//TRANSLIT")`.
El resultado de ese `iconv` depende de la plataforma y del locale:

| Entorno | `iconv("Almería", "", "ASCII//TRANSLIT")` | ¿Casa con `"almeria"`? |
|---|---|---|
| Linux, glibc, locale UTF-8 | `Almeria` | sí |
| macOS (libiconv) | `Almer'ia` → clave `almer ia` | no |
| Linux, locale `C` / `POSIX` | `NA` | no |
| Linux, locale Latin-1 | `Almer?a` | no |

La provincia que no casaba quedaba con `ccaa = NA` y desaparecía sin aviso en el
filtro `ccaa %in% official_ccaa_levels()`, así que la media autonómica se hacía
con menos provincias. Con locale `C` era peor: las claves NA de
`R/ccaa_dictionary.R` colapsaban en `duplicated()` y `official_ccaa_levels()`
devolvía 14 CCAA en vez de 17.

## Qué serie estaba versionada

La serie versionada hasta ahora (268 filas) se reproduce **exactamente**
(`identical() == TRUE`) emulando el `iconv` de macOS, en el que solo se pierden
las provincias cuya tilde o eñe no va en la primera letra («Ávila» y «Álava» sí
casaban: `'Avila` → `avila`). Provincias que faltaban en la media:

| CCAA | Provincias excluidas |
|---|---|
| Andalucía | Almería, Cádiz, Córdoba, Jaén, Málaga (5 de 8) |
| Castilla y León | León |
| Comunidad Valenciana | Castellón |
| Extremadura | Cáceres |
| Galicia | A Coruña |

Es decir, lo versionado era un efecto del fallo, no una decisión metodológica:
p. ej. Andalucía 2008 = 881 €/m² era el dato de una sola provincia.

## Decisión

Se adopta la serie con **todas** las provincias (la que ya daba Linux con locale
UTF-8). Pendiente de validación por el equipo; si se prefiriera otra, basta con
revertir los cuatro ficheros de datos de este cambio.

## Cambios en el código

- `R/ccaa_dictionary.R`: nueva `ced_ascii_fold()`, que usa
  `stringi::stri_trans_general(x, "Latin-ASCII")` (stringi lleva su propio ICU,
  así que da lo mismo en Linux, macOS y Windows) tras normalizar la marca de
  codificación de la cadena. La usan `ced_normalize_text_key()` y
  `normalize_key()`. `ced_ccaa_lookup_table()` falla si alguna clave sale NA o vacía.
- `R/pipeline_utils.R`: `normalize_key()` usa `ced_ascii_fold()`.
  `prepare_price_locations()` **falla** si alguna provincia queda sin CCAA, en
  vez de descartarla en silencio.
- `tests/test_normalize_key.R`: comprueba el plegado, las 17 CCAA, que las 52
  provincias de ambos RDS casan y que el agregado coincide con
  `2_transformacion/precio_venta.rds`. Pasa con locale `C`, `POSIX`, `C.UTF-8`,
  `es_ES.UTF-8` y `es_ES.ISO-8859-1`; con el código anterior falla en `C` y Latin-1.
- `.github/workflows/vivienda-normalize-key.yml`: ejecuta esa prueba en
  `ubuntu-latest` (C.UTF-8 y C), `macos-latest` y `windows-latest`.
- `.github/workflows/vivienda-pipeline.yml`: `LANG=C.UTF-8` y `LC_ALL=C.UTF-8`.

## Datos regenerados

Solo se ha recalculado `precio_venta`, a partir de los mismos RDS de extracción:

- `2_transformacion/precio_venta.rds`: 268 → 271 filas.
- `3_modelado/precio_venta.rds`: lo anterior con `origen = "real"` (el modelado no
  proyecta precio_venta).
- `4_carga/ced_vivienda_global.csv` y `.xlsx`: cambia únicamente la columna
  `precio_venta`. Se ha comprobado que las otras 8 columnas y las 493 filas
  (`ccaa`, `periodo`, `origen`) son idénticas. `ced_vivienda_gen.*` no incluye
  precio_venta y no cambia.

Para no alterar el resto de indicadores, la tabla global se reconstruyó con
`prepare_global_table()` sobre los RDS de `3_modelado` versionados más el nuevo
`precio_venta` (antes de sustituirlo, esa reconstrucción daba un CSV idéntico
byte a byte al versionado). El código anterior, ejecutado en Linux con locale
UTF-8, ya daba este mismo `precio_venta` (es lo que se observó con
`00_maestro.R --steps=transformacion,modelado,carga` en Ubuntu 24.04 con
`LANG=C.UTF-8`), así que la próxima ejecución del workflow no debería volver a
cambiarlo. Se ha comprobado también que el diccionario de CCAA genera las
mismas claves que antes y que `precio_alquiler` no cambia.

## Filas que cambian

Detalle fila a fila en
[`2026-12-11_precio_venta_filas_cambiadas.csv`](2026-12-11_precio_venta_filas_cambiadas.csv)
(valor anterior, nuevo, diferencia y nº de provincias con dato antes y ahora).

76 filas `origen = "real"`: 73 con valor corregido y 3 que antes no tenían dato.

| CCAA | Filas | De ellas nuevas | Periodos | Dif. absoluta media (€/m²) | Dif. máxima (€/m²) |
|---|---|---|---|---|---|
| Andalucía | 18 | 1 (2010) | 2008–2025 | 376,7 | 2.151,8 |
| Castilla y León | 14 | 0 | 2012–2025 | 26,5 | 68,7 |
| Comunidad Valenciana | 17 | 0 | 2008–2025 | 178,2 | 520,0 |
| Extremadura | 13 | 0 | 2012–2025 | 142,7 | 499,0 |
| Galicia | 14 | 2 (2009, 2013) | 2009–2025 | 49,5 | 154,3 |

Último dato (2025-07, serie mensual):

| CCAA | Antes | Ahora | Provincias antes → ahora |
|---|---|---|---|
| Andalucía | 2.079,67 | 2.122,25 | 3 → 8 |
| Castilla y León | 1.638,50 | 1.633,00 | 8 → 9 |
| Comunidad Valenciana | 2.484,50 | 2.195,67 | 2 → 3 |
| Extremadura | 1.298,00 | 1.361,00 | 1 → 2 |
| Galicia | 1.889,33 | 1.955,25 | 3 → 4 |

El resto de CCAA no cambia.

## Advertencia sobre la fuente

Al corregir el agregado se ve mejor un problema de la serie provincial
`legacy_bootstrap` que este cambio **no** resuelve: hasta 2017 no todas las
provincias tienen dato cada año (1 provincia en 2006, 31 en 2012, 52 desde 2018),
y hay valores atípicos (Granada 2013 = 4.000 €/m², Málaga 2014 = 6.111 €/m²).
Como la media autonómica es simple sobre las provincias con dato ese año, los
saltos interanuales de los primeros años reflejan en parte qué provincias
informan y no solo la evolución del precio.

## Otras áreas

`Salud mental/R/ccaa_dictionary.R`, `Sanidad/R/ccaa_dictionary.R`,
`Dependencia/utils/ccaa_dictionary.R`, `Dependencia/utils/pipeline_utils.R` y
`Presupuestos/R/ccaa_dictionary.R` usan el mismo `iconv(..., "ASCII//TRANSLIT")`.
No se han tocado en este cambio.

## Copias de los datos fuera del pipeline

- La web (`canarias-en-datos-web`) lee de Supabase: verá la serie corregida en la
  próxima carga con `--with-db=true`. Hasta entonces Supabase conserva la anterior.
- El prototipo `Vivienda/vivienda_storytelling_d3_divi.html` lleva incrustados los
  268 valores de la serie anterior. No se ha regenerado.
