# Esfuerzo salarial para pagar el alquiler: Canarias frente al resto de comunidades autónomas, 2008-2024

**ODESOCAN · Observatorio de Derechos Sociales de Canarias** · Análisis temático de vivienda · Presupuestos 2027 · Diciembre de 2026

> **Resumen.** En 2024, alquilar una vivienda de 80 m² en Canarias costaba de media **1.101 € al mes** a precio de oferta. Esa cantidad equivale al **64,0 %** del salario bruto mensual mediano en las islas (1.719 €). Canarias es la **segunda comunidad con mayor esfuerzo**, solo por detrás de Illes Balears (68,7 %), y está **27,0 puntos por encima** de la mediana de las 17 CCAA (37,0 %). Entre 2015 y 2024 es la comunidad donde **más ha subido el esfuerzo (+26,3 pp)**: el precio del alquiler se ha duplicado (+105,9 %) y el salario mediano ha subido un 21,2 %.

Todas las cifras proceden de `salidas/` y las genera `esfuerzo_alquiler_ccaa.R`.

---

## 1. Indicador

```
esfuerzo (%) = (precio de oferta €/m²·mes × 80 m²) / (ganancia bruta anual mediana / 12) × 100
```

Es la misma definición que usan el pipeline de Vivienda (`3_modelado/modelado.R`, `salario_destinado`) y el de Empleo (`2_transformacion/config.py`, indicador 11): vivienda de referencia de 80 m² y salario anual prorrateado en 12 meses. Mide qué parte de su salario bruto tendría que dedicar al alquiler una persona asalariada con salario mediano si viviera sola en una vivienda de 80 m² al precio medio de oferta de su comunidad.

| Elemento | Fuente | Detalle |
|---|---|---|
| Precio del alquiler | Idealista, informe de precios por CCAA | €/m² al mes, precio de **oferta**. Media anual de los 12 meses; los años incompletos se descartan |
| Salario | INE, Encuesta Anual de Estructura Salarial (EAES), tabla 28191 | Ganancia **bruta** anual por trabajador. Indicador principal: **mediana**; sensibilidad: media |
| Cobertura | — | Canarias 2008-2024; comparación entre las 17 CCAA 2011-2024 (primer año con los 12 meses de alquiler en todas). Ceuta y Melilla no figuran en la EAES |

## 2. Resultados

### 2.1. Canarias, 2024

| Concepto | Valor |
|---|---|
| Precio medio de oferta | 13,76 €/m² |
| Alquiler de 80 m² | 1.100,67 €/mes |
| Salario bruto anual mediano | 20.631,84 € (1.719,32 €/mes) |
| **Esfuerzo** | **64,0 %** |
| Posición entre 17 CCAA (1 = mayor esfuerzo) | 2.ª |
| Mediana de las 17 CCAA | 37,0 % |
| Diferencia con la mediana | +27,0 pp |

### 2.2. Ranking de 2024 (gráfico `g2`)

Illes Balears 68,7 % · **Canarias 64,0 %** · C. de Madrid 61,2 % · Cataluña 60,5 % · Andalucía 50,1 % · C. Valenciana 46,4 % · Cantabria 44,4 % · País Vasco 41,7 % · Galicia 37,0 % · Región de Murcia 36,0 % · Asturias 35,5 % · Aragón 35,1 % · Castilla y León 34,6 % · Navarra 33,1 % · La Rioja 31,4 % · Extremadura 31,2 % · Castilla-La Mancha 30,7 %.

El precio por m² de Canarias (13,76 €) está por debajo del de Illes Balears (17,86 €), Madrid (17,88 €), Cataluña (17,11 €) y País Vasco (13,87 €). La posición de Canarias se explica sobre todo por el salario: el mediano canario (20.631,84 €) es el **más bajo de las 17 CCAA**. País Vasco tiene un precio casi idéntico (13,87 €/m²), pero con un salario mediano de 31.912,13 € su esfuerzo es del 41,7 %.

### 2.3. Evolución en Canarias (gráficos `g1` y `g3`)

| Año | Precio €/m² | Alquiler 80 m² | Salario mensual mediano | Esfuerzo | Posición | Mediana CCAA |
|---|---|---|---|---|---|---|
| 2008 | 8,83 | 706,67 € | 1.310,44 € | 53,9 % | — | — |
| 2011 | 7,14 | 571,33 € | 1.373,97 € | 41,6 % | 5.ª | 35,4 % |
| 2013 | 6,38 | 510,67 € | 1.367,12 € | **37,4 %** (mínimo) | 5.ª | 31,4 % |
| 2015 | 6,68 | 534,67 € | 1.418,76 € | 37,7 % | 4.ª | 29,2 % |
| 2019 | 9,82 | 785,33 € | 1.448,26 € | 54,2 % | 4.ª | 34,6 % |
| 2021 | 9,88 | 790,00 € | 1.514,98 € | 52,2 % | 3.ª | 34,3 % |
| 2022 | 10,87 | 869,33 € | 1.601,18 € | 54,3 % | **1.ª** | 34,5 % |
| 2023 | 12,37 | 989,33 € | 1.650,33 € | 60,0 % | 2.ª | 34,8 % |
| 2024 | 13,76 | 1.100,67 € | 1.719,32 € | **64,0 %** (máximo) | 2.ª | 37,0 % |

Serie completa: `salidas/02_serie_canarias_vs_ccaa.csv`.

Se distinguen tres fases:

1. **2008-2013, descenso.** El esfuerzo baja del 53,9 % al 37,4 % porque el precio de oferta cae un 27,7 % (de 8,83 a 6,38 €/m²) mientras el salario mediano solo sube un 4,3 %.
2. **2013/2015-2019, subida rápida.** El esfuerzo vuelve al 54,2 % en 2019. Entre 2015 y 2019 el alquiler sube un 47,0 % y el salario mediano un 2,1 %.
3. **2019-2024, nuevo máximo.** Tras una pausa en 2020-2021, el esfuerzo llega al 64,0 %, por encima del nivel de 2008. En 2022 Canarias fue la comunidad con mayor esfuerzo de España.

La distancia con la mediana de las CCAA pasa de +6,1 pp en 2011 a **+27,0 pp** en 2024.

### 2.4. Por qué sube: alquiler frente a salario (`04_descomposicion_alquiler_salario.csv`)

| Periodo (Canarias) | Esfuerzo inicial → final | Cambio | Variación del alquiler | Variación del salario mediano |
|---|---|---|---|---|
| 2008-2024 | 53,9 % → 64,0 % | +10,1 pp | +55,8 % | +31,2 % |
| 2013-2024 | 37,4 % → 64,0 % | +26,7 pp | +115,5 % | +25,8 % |
| 2015-2024 | 37,7 % → 64,0 % | +26,3 pp | +105,9 % | +21,2 % |
| 2019-2024 | 54,2 % → 64,0 % | +9,8 pp | +40,1 % | +18,7 % |

Comparación 2015-2024 entre CCAA (gráfico `g4`):

- Canarias registra la **mayor subida del esfuerzo** (+26,3 pp), por delante de Illes Balears (+25,4) y C. Valenciana (+18,4).
- Su salario mediano crece un 21,2 %, el segundo menor aumento tras Andalucía (+19,1 %). En Illes Balears sube un 34,1 % y en Madrid un 31,6 %.
- Su alquiler sube un 105,9 %, el tercer mayor aumento tras Illes Balears (+112,8 %) y C. Valenciana (+108,6 %).

### 2.5. Por sexo (`06_canarias_por_sexo.csv`)

Con el salario mediano de cada sexo, en 2024 el esfuerzo en Canarias es del **65,7 % para las mujeres** y del 62,8 % para los hombres (+2,9 pp). La brecha existe en todos los años de la serie, aunque se ha estrechado: era de 6,0 pp en 2008 y de 6,1 pp en 2015.

### 2.6. Sensibilidad: salario medio en lugar de mediano (`05_...csv`)

Con la ganancia **media**, que es el criterio de la sección Empleo, el esfuerzo en Canarias en 2024 es del **52,6 %** y la comunidad sigue en **2.ª posición**. El nivel cambia porque la media salarial es mayor que la mediana, pero la conclusión comparativa no. La mediana describe mejor a la persona asalariada típica, porque la media se ve arrastrada por los salarios altos.

### 2.7. Después de 2024

La EAES más reciente disponible en el repositorio es la de 2024, así que **no se calcula el esfuerzo de 2025 ni de 2026**: hacerlo exigiría suponer un salario. Para esos años solo hay dato de alquiler (`07_...csv`):

- 2025 (12 meses): 14,82 €/m² → 1.186 €/mes por 80 m², un **+7,8 %** sobre 2024.
- 2026 (enero-marzo, año incompleto): 15,43 €/m², 1.234,67 €/mes por 80 m². Es la media de tres meses y no es comparable con una media anual.

Para que el esfuerzo de 2025 no subiera, el salario mediano canario de 2025 tendría que crecer al menos un 7,8 %, lo mismo que el alquiler. Esto es una identidad aritmética, no una previsión.

## 3. Comprobaciones realizadas

1. **Unidades del salario.** La tabla INE 28191 está en euros anuales (`T3_Unidad = "Euros"`; mediana de Canarias en 2024: 20.631,84 €). Dividir entre 12 es correcto.
2. **Estadístico.** El código `"50"` de la tabla corresponde a la mediana (el percentil 50). Así lo etiqueta la extracción de Empleo de la misma tabla (`"Mediana"`).
3. **Coherencia entre extracciones.** La EAES descargada por Vivienda (2008-2023) y la descargada por Empleo (2010-2024) coinciden **al céntimo en los 4.536 valores comunes**. De Empleo solo se toma 2024.
4. **Precio anual.** La media anual del histórico del pipeline coincide con la media de los 12 meses de la serie mensual (verificado para Canarias, 2008-2025).
5. **Meses completos.** Las 17 CCAA no tienen ningún mes vacío dentro de su serie. Los primeros años incompletos se descartan: Aragón 2008, Extremadura 2009, La Rioja, Navarra y País Vasco 2010.
6. **Códigos territoriales.** Idealista asigna a La Rioja el código 26 (provincial) y el INE el 17. Se recodifica explícitamente; el cruce se hace por código y no por nombre.
7. **Cálculo manual de 2024:** 13,7583 €/m² × 80 = 1.100,67 €; 20.631,84 / 12 = 1.719,32 €; 1.100,67 / 1.719,32 = 64,02 %. ✓

## 4. Incidencias detectadas en los pipelines

**a) Error de parseo en el scraper de Idealista (afecta a todos los precios).** `fuentes/scrapings/alquiler_historico_ccaa/transform/cleaner.py`, función `_parse_spanish_decimal`: `re.sub(r"[^\d,.\-]", "", s)` aplicado a `"15,6 €/m2"` conserva el «2» de «m2» y guarda **15,62** en lugar de 15,6. Los 3.992 precios mensuales acaban en 2 en las centésimas, y en el JSON bruto se ve la cadena original (`"precio_m2_raw": "15,6 €/m2"`). Impacto: +0,02 €/m², unos +0,1 pp de esfuerzo. Este análisis lo corrige restando 0,02 y el script se detiene si el patrón cambia. Riesgo adicional: un precio entero (`"10 €/m2"` → `102`) quedaría fuera del filtro de rango 2-60 €/m². En los datos actuales no ha pasado (no faltan meses), pero conviene corregir el parser.

**b) Diferencias con lo que publica hoy el pipeline de Vivienda (`08_contraste_pipeline_vivienda.csv`).**
- 2008-2023: el pipeline da valores unos 0,1 pp más altos, por el error a).
- 2024: el pipeline lo marca como **proyección** (63,9 %) porque su extracción de la EAES llega a 2023. La EAES 2024 ya es real (Empleo la tiene): **64,0 %**.
- 2025-2026: el pipeline publica 66,1 % y 67,6 % con salarios proyectados. Para 2026 usa además el precio de un solo mes (marzo), no una media anual.

**c) Criterios distintos entre secciones.** Vivienda usa la mediana salarial y Empleo la media. Para Canarias en 2024 eso da 64,0 % frente a 52,6 % para el «mismo» indicador. Conviene unificar o etiquetar cada cifra.

## 5. Limitaciones

- **Precio de oferta, no de contrato.** Idealista recoge precios de anuncios, que pueden diferir de las rentas pactadas y de los contratos vigentes (más antiguos y a menudo más baratos).
- **Vivienda tipo de 80 m²**, que no tiene por qué coincidir con el tamaño real alquilado. El nivel del indicador depende de este supuesto; la comparación entre CCAA y años, no.
- **Salario bruto y de una sola persona.** No se descuentan IRPF ni cotizaciones, así que el esfuerzo sobre el salario neto sería mayor. Tampoco se considera la renta del hogar ni otros ingresos.
- **Media regional.** El precio es el promedio de Canarias; no recoge diferencias entre islas ni municipios.
- **Mediana de las 17 CCAA** es una mediana simple de comunidades, no un dato de España.
- Euros corrientes: el cociente no depende de la inflación, pero los índices del gráfico `g3` son nominales.

## 6. Ficheros

| Fichero | Contenido |
|---|---|
| `esfuerzo_alquiler_ccaa.R` | Script reproducible (`Rscript esfuerzo_alquiler_ccaa.R [ruta_canarias-datos]`) |
| `datos/eaes_2024_extracto_empleo.csv` | Respaldo de la EAES 2024 (mediana y media) del parquet de Empleo; solo se usa si no hay `arrow` ni `nanoparquet` |
| `salidas/01_esfuerzo_ccaa_anual_completo.csv` | Todas las CCAA, años, sexos y estadísticos |
| `salidas/02_serie_canarias_vs_ccaa.csv` | Serie de Canarias con mediana, mínimo, máximo y posición |
| `salidas/03_ranking_ccaa_2024.csv` | Ranking de 2024 |
| `salidas/04_descomposicion_alquiler_salario.csv` | Cambio del esfuerzo, del alquiler y del salario por periodo |
| `salidas/05_sensibilidad_media_vs_mediana_canarias.csv` | Mediana frente a media |
| `salidas/06_canarias_por_sexo.csv` | Canarias por sexo |
| `salidas/07_alquiler_canarias_posterior_eaes.csv` | Alquiler de 2025-2026 (sin esfuerzo) |
| `salidas/08_contraste_pipeline_vivienda.csv` | Comparación con `3_modelado/salario_destinado.rds` |
| `salidas/g1…g4*.png` | Gráficos con la paleta de ODESOCAN |

CSV con separador `;` y coma decimal (formato Excel en español).
