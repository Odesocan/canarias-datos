# Esfuerzo salarial para pagar el alquiler: Canarias frente al resto de comunidades autónomas, 2008-2026

**ODESOCAN · Observatorio de Derechos Sociales de Canarias** · Análisis temático de vivienda · Presupuestos 2027 · Diciembre de 2026

> **Resumen.** En 2024, alquilar una vivienda de 80 m² en Canarias costaba de media **1.101 € al mes** a precio de oferta. Esa cantidad equivale al **64,0 %** del salario bruto mensual mediano en las islas (1.719 €). Canarias es la **segunda comunidad con mayor esfuerzo**, solo por detrás de Illes Balears (68,7 %), y está **27,0 puntos por encima** de la mediana de las 17 CCAA (37,0 %). Entre 2015 y 2024 es la comunidad donde **más ha subido el esfuerzo (+26,3 pp)**: el precio del alquiler se ha duplicado (+105,9 %) y el salario mediano ha subido un 21,2 %.
>
> **Estimación 2025-2026.** Con el salario proyectado, el esfuerzo en Canarias sería de **~65,9 % en 2025** y **~66,7 % en 2026**, con el último precio disponible, de marzo de 2026 (margen orientativo de 63,1 % a 69,7 %). Es decir, se mantendría en máximos, unos 27-28 puntos por encima de la mediana de las CCAA. Canarias aparece 3.ª, tras Illes Balears y Madrid, pero con Madrid está dentro del margen de error. **Son estimaciones, no datos observados**: el salario real de 2025 y 2026 aún no se ha publicado (ver apartado 2.7).
>
> **Con el salario mínimo (SMI).** Una persona que cobra el SMI necesita en 2026 el **87,6 %** de su salario bruto mensual para alquilar 80 m² en Canarias. El alquiler (1.248 €) ya **supera la nómina ordinaria del SMI** (1.221 €). Son datos observados: el SMI lo fija el BOE. Con el SMI Canarias está 4.ª de 17, porque al ser una cuantía igual en todo el país solo cuenta el precio. Pero el SMI pesa más en Canarias que en ninguna otra comunidad: equivale al **76,9 % del salario mediano canario** (ver apartado 2.8).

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

### 2.7. Estimación 2025-2026 (`09_ranking_estimado_2025_2026.csv`, gráficos `g1`, `g3` y `g5`)

**Qué es real y qué es estimado.** El alquiler de 2025 es real: media de los 12 meses. Para 2026 se usa el **último precio disponible** (marzo de 2026: 15,6 €/m²). Es el mismo criterio que aplica el pipeline al año en curso (`prepare_price_monthly_proxy`). El script lo toma automáticamente de la extracción más reciente, de modo que al actualizarla cambia el mes de referencia. El parámetro `CRITERIO_ANIO_INCOMPLETO` permite usar en su lugar la media de los meses publicados. El salario de 2025 y 2026 **no se ha publicado todavía**, así que se usa una **proyección**.

**De dónde sale el salario proyectado.** Del modelo que usa Canarias en Datos (`3_modelado/modelado.R`, función `project_series`): Random Forest con semilla fija, elegido por el pipeline frente a ARIMA, ETS, Prophet y XGBoost. Este análisis no publica la proyección que muestra hoy la web, sino que **reentrena el mismo modelo con la EAES real de 2024**. El motivo:

- El pipeline proyectó 2024-2026 desde 2023, porque su extracción no incluye 2024.
- Si su 2025 se combina con el 2024 real, el salario **baja** en varias comunidades: Madrid −2,0 %, Navarra −2,4 %, País Vasco −4,4 %, Aragón −0,8 % y Cataluña −0,2 %. En 2024 esas mismas comunidades subieron entre un 4,4 % y un 7,4 %.
- Esa bajada no observada inflaría su esfuerzo y alteraría el ranking. Con la proyección de la web, Canarias saldría 4.ª en 2025, por detrás de Cataluña (`10_contraste_proyeccion_web_vs_reentrenada.csv`).

**Controles del modelo.**

1. El salario que usa la web se recupera exactamente invirtiendo su fórmula. En los 795 valores reales, la diferencia máxima con la EAES es de 7·10⁻¹² €.
2. Con los mismos datos que el pipeline (hasta 2023), el modelo ejecutado aquí reproduce las proyecciones guardadas con una diferencia media del 0,17 % y máxima del 0,98 %. La diferencia probablemente se debe a la versión de `ranger`.
3. En la validación del pipeline (últimos 3 años reservados, 17 CCAA × 3 sexos), el error absoluto medio de RF en el salario fue de **952 €, un 4,3 %**. Este dato se usa como **margen orientativo** (±4,3 % del salario). No es un intervalo de confianza.

**Resultados para Canarias.**

| Año | Alquiler 80 m² | Salario mensual mediano | Esfuerzo | Margen orientativo | Posición | Mediana CCAA |
|---|---|---|---|---|---|---|
| 2024 (real) | 1.100,67 € | 1.719,32 € | 64,0 % | — | 2.ª | 37,0 % |
| 2025 (estimado) | 1.186,00 € | 1.800,90 € (proyectado, +4,7 %) | **~65,9 %** | 63,1-68,8 % | 3.ª | 38,0 % |
| 2026 (estimado; alquiler de marzo) | 1.248,00 € | 1.871,59 € (proyectado, +3,9 %) | **~66,7 %** | 63,9-69,7 % | 3.ª | 38,9 % |

**Lectura.**

- **El esfuerzo seguiría en máximos.** El alquiler crece un 7,8 % en 2025, por encima del 4,7 % proyectado para el salario.
- **El cambio de posición se debe a Madrid y viene del alquiler, que es dato real.** En 2025 el precio de oferta sube un 12,6 % en Madrid, frente al 7,8 % de Canarias y el 6,9 % de Illes Balears.
- **No se puede afirmar que Canarias esté por detrás de Madrid.** Su diferencia en 2025 es de 1,8 pp (~67,6 % frente a ~65,9 %), menor que el margen de error, así que no es concluyente. Lo robusto es que Canarias sigue en el grupo de cabeza con Illes Balears, Madrid y Cataluña, en torno al 60-70 %, muy por encima del resto.

**Por sexo (estimado).** Con el salario mediano proyectado de cada sexo, el esfuerzo de las mujeres en Canarias sería de ~69,7 % en 2025 y ~72,0 % en 2026; el de los hombres, de ~65,4 % y ~65,9 %. **Es el resultado más frágil**: combina dos proyecciones independientes, y la brecha estimada (4,2 pp en 2025 y 6,0 pp en 2026) invierte la tendencia observada: la brecha real bajó de 6,6 pp en 2018 a 2,9 pp en 2024. No conviene publicarlo hasta tener el dato real.

**Cautelas específicas.**

- **El precio de 2026 es un solo mes.** El último precio disponible (marzo) no es una media anual y puede recoger estacionalidad, así que no es del todo comparable con los años anteriores. Con la media de enero a marzo (15,43 €/m²) el esfuerzo de Canarias en 2026 sería del ~66,0 %.
- **Límite de Random Forest.** No proyecta valores por encima del máximo que ha visto al entrenar. Por eso País Vasco, con el salario más alto, sale con −0,4 % en 2025, y su esfuerzo estimado puede estar algo sobrevalorado. En Canarias, con el salario más bajo, no hay ese límite.
- **Hay que sustituir la estimación por el dato real** cuando el INE publique la EAES 2025.

### 2.8. Esfuerzo con el Salario Mínimo Interprofesional (`11` a `14`, gráficos `g6` y `g7`)

**Indicador.** Es el mismo de los apartados anteriores, pero con el SMI en lugar del salario mediano:

```
esfuerzo SMI (%) = (precio €/m² × 80 m²) / (SMI anual / 12) × 100
```

- **SMI anual:** cuantía mensual × 14 pagas, tal como lo computan los propios Reales Decretos. En 2021 se ponderan los meses: 950 € de enero a agosto (prórroga del RD 231/2020) y 965 € desde el 1 de septiembre (RD 817/2021), lo que da 13.370 €/año.
- **Complementario:** el alquiler frente a la **nómina ordinaria** (SMI anual / 14), es decir, un mes sin paga extra.
- **Alquiler:** el mismo criterio que el resto del análisis (media anual; en 2026, último precio disponible).
- **Ventaja:** el SMI es una cuantía legal, no una estimación, así que **2025 y 2026 son datos observados**.

**Fuente del SMI.** Un Real Decreto por año, publicado en el BOE (`datos/smi_boe.csv`, con la referencia de cada norma). El script comprueba el SMI anual calculado contra el cómputo anual que fijan los propios decretos en 2013, 2016, 2018, 2019 y 2022-2026, y coincide en todos.

**Canarias** (`12_smi_canarias_serie.csv`)

| Año | Alquiler 80 m² | SMI mensual (anual / 12) | Esfuerzo con el SMI | Frente a la nómina ordinaria | Posición (17 CCAA) | Mediana CCAA |
|---|---|---|---|---|---|---|
| 2008 | 706,67 € | 700,00 € | **101,0 %** | 117,8 % | — | — (panel desde 2011) |
| 2013 | 510,67 € | 752,85 € | 67,8 % (mínimo) | 79,1 % | 6.ª | 65,2 % |
| 2018 | 736,67 € | 858,55 € | 85,8 % | 100,1 % | 5.ª | 65,5 % |
| 2019 | 785,33 € | 1.050,00 € | 74,8 % | 87,3 % | 5.ª | 55,7 % |
| 2021 | 790,00 € | 1.114,17 € | 70,9 % | 82,7 % | 5.ª | 56,5 % |
| 2024 | 1.100,67 € | 1.323,00 € | 83,2 % | 97,1 % | 5.ª | 61,2 % |
| 2025 | 1.186,00 € | 1.381,33 € | 85,9 % | 100,2 % | 4.ª | 61,5 % |
| 2026 (alquiler de marzo) | 1.248,00 € | 1.424,50 € | **87,6 %** | **102,2 %** | 4.ª | 60,1 % |

Serie completa en `12_smi_canarias_serie.csv`.

**Lectura.**

1. **Para quien cobra el SMI, el alquiler de 80 m² en Canarias ya cuesta más que una nómina ordinaria.** En 2026 son 1.248 € frente a 1.221 €. En 2025 estaban prácticamente igualados (1.186 € frente a 1.184 €). En 2026 ocurre lo mismo en otras tres comunidades: Madrid, Illes Balears y Cataluña.
2. **Las subidas del SMI frenaron el esfuerzo, pero el alquiler se ha comido el efecto.**
   - La subida de 2019 (+22,3 %) bajó el esfuerzo del 85,8 % al 74,8 %.
   - Desde 2021 (70,9 %), el esfuerzo no ha dejado de subir hasta el 87,6 % de 2026.
   - Entre 2019 y 2024, con años completos en ambos extremos, el SMI anual sube un 26,0 % y el alquiler un 40,2 %.
3. **Con el SMI, Canarias es 4.ª (2026) o 5.ª (2024), no 2.ª.**
   - El SMI es igual en todo el país, así que la posición depende solo del precio del alquiler. En 2026 el de Canarias (15,6 €/m²) es más bajo que los de Madrid, Illes Balears y Cataluña.
   - En 2024 País Vasco (83,8 %) quedaba justo por encima de Canarias (83,2 %); en 2026 Canarias lo supera (87,6 % frente a 85,4 %).
   - La 2.ª posición con el salario mediano se debe a que Canarias tiene los salarios más bajos, no los alquileres más caros.
4. **En Canarias el SMI está más cerca del salario típico que en ninguna otra comunidad** (`14_smi_sobre_salario_mediano_2024.csv`). En 2024 el SMI equivale al **76,9 % del salario mediano canario**, el porcentaje más alto de las 17 comunidades; en País Vasco es el 49,7 %. Por eso el SMI es aquí una referencia especialmente relevante: la distancia entre «salario mínimo» y «salario típico» es la menor de España.

**Cautelas.**

- **El SMI corresponde a una jornada completa.** Quien trabaja a tiempo parcial cobra la parte proporcional y su esfuerzo es mayor.
- **Es salario bruto, como en el resto del análisis.**
- **2027 no se calcula.** El SMI de 2027 ya está fijado (1.286 €/mes, RD 1013/2026: +5,3 %), pero aún no hay precio del alquiler de 2027. Para que el esfuerzo de una persona con el SMI no aumentara en 2027, el alquiler tendría que subir menos de un 5,3 % respecto al precio con el que se compare. Esto es una identidad aritmética, no una previsión.

## 3. Comprobaciones realizadas

1. **Unidades del salario.** La tabla INE 28191 está en euros anuales (`T3_Unidad = "Euros"`; mediana de Canarias en 2024: 20.631,84 €). Dividir entre 12 es correcto.
2. **Estadístico.** El código `"50"` de la tabla corresponde a la mediana (el percentil 50). Así lo etiqueta la extracción de Empleo de la misma tabla (`"Mediana"`).
3. **Coherencia entre extracciones.** La EAES descargada por Vivienda (2008-2023) y la descargada por Empleo (2010-2024) coinciden **al céntimo en los 4.536 valores comunes**. De Empleo solo se toma 2024.
4. **Precio anual.** La media anual del histórico del pipeline coincide con la media de los 12 meses de la serie mensual (verificado para Canarias, 2008-2025).
5. **Meses completos.** Las 17 CCAA no tienen ningún mes vacío dentro de su serie. Los primeros años incompletos se descartan: Aragón 2008, Extremadura 2009, La Rioja, Navarra y País Vasco 2010.
6. **Códigos territoriales.** Idealista asigna a La Rioja el código 26 (provincial) y el INE el 17. Se recodifica explícitamente; el cruce se hace por código y no por nombre.
7. **Cálculo manual de 2024:** 13,7583 €/m² × 80 = 1.100,67 €; 20.631,84 / 12 = 1.719,32 €; 1.100,67 / 1.719,32 = 64,02 %. ✓
8. **SMI.** Las cuantías salen del BOE: un Real Decreto por año, verificado uno a uno. El cómputo anual se contrasta con el que fijan los propios decretos (por ejemplo, 15.876 € en 2024 y 17.094 € en 2026). Cálculo manual de 2026: 1.221 € × 14 = 17.094 €; / 12 = 1.424,50 €; 1.248 / 1.424,50 = 87,6 %. ✓

## 4. Incidencias detectadas en los pipelines

**a) Error de parseo en el scraper de Idealista (afecta a todos los precios).** `fuentes/scrapings/alquiler_historico_ccaa/transform/cleaner.py`, función `_parse_spanish_decimal`: `re.sub(r"[^\d,.\-]", "", s)` aplicado a `"15,6 €/m2"` conserva el «2» de «m2» y guarda **15,62** en lugar de 15,6. Los 3.992 precios mensuales acaban en 2 en las centésimas, y en el JSON bruto se ve la cadena original (`"precio_m2_raw": "15,6 €/m2"`). Impacto: +0,02 €/m², unos +0,1 pp de esfuerzo. Este análisis lo corrige restando 0,02 y el script se detiene si el patrón cambia. Riesgo adicional: un precio entero (`"10 €/m2"` → `102`) quedaría fuera del filtro de rango 2-60 €/m². En los datos actuales no ha pasado (no faltan meses), pero conviene corregir el parser.

**b) Diferencias con lo que publica hoy el pipeline de Vivienda (`08_contraste_pipeline_vivienda.csv`).**
- 2008-2023: el pipeline da valores unos 0,1 pp más altos, por el error a).
- 2024: el pipeline lo marca como **proyección** (63,9 %) porque su extracción de la EAES llega a 2023. La EAES 2024 ya es real (Empleo la tiene): **64,0 %**.
- 2025-2026: el pipeline publica 66,1 % y 67,6 %, con salarios proyectados desde 2023. En 2026 usa el último precio disponible (marzo, 15,62 €/m², con el «2» sobrante). Este análisis aplica el mismo criterio de precio y estima ~65,9 % y ~66,7 % (apartado 2.7). La diferencia de 0,9 pp en 2026 se explica por completo por dos factores: el salario reentrenado con 2024 (+1,2 %) y el error del «2» (+0,1 %).
- Al proyectar desde 2023 sin la EAES 2024, el pipeline genera **caídas salariales en 2025** en Madrid, Navarra, País Vasco, Aragón y Cataluña respecto al 2024 real. Esto **cambia el ranking que publica la web**. Para corregirlo hay que actualizar la extracción de la EAES de Vivienda (tabla 28191) para que incluya 2024 y volver a ejecutar el modelado.

**c) Criterios distintos entre secciones.** Vivienda usa la mediana salarial y Empleo la media. Para Canarias en 2024 eso da 64,0 % frente a 52,6 % para el «mismo» indicador. Conviene unificar o etiquetar cada cifra.

## 5. Limitaciones

- **Precio de oferta, no de contrato.** Idealista recoge precios de anuncios, que pueden diferir de las rentas pactadas y de los contratos vigentes (más antiguos y a menudo más baratos).
- **Vivienda tipo de 80 m²**, que no tiene por qué coincidir con el tamaño real alquilado. El nivel del indicador depende de este supuesto; la comparación entre CCAA y años, no.
- **Salario bruto y de una sola persona.** No se descuentan IRPF ni cotizaciones, así que el esfuerzo sobre el salario neto sería mayor. Tampoco se considera la renta del hogar ni otros ingresos.
- **Media regional.** El precio es el promedio de Canarias; no recoge diferencias entre islas ni municipios.
- **Mediana de las 17 CCAA** es una mediana simple de comunidades, no un dato de España.
- Euros corrientes: el cociente no depende de la inflación, pero los índices del gráfico `g3` son nominales.
- **2025-2026 son estimaciones**: el salario proyectado lleva un error medio del 4,3 % y el alquiler de 2026 es el de un solo mes (el último disponible). En los gráficos y tablas aparecen con «~», línea discontinua, fondo gris y la columna `origen`.

## 6. Ficheros

| Fichero | Contenido |
|---|---|
| `esfuerzo_alquiler_ccaa.R` | Script reproducible (`Rscript esfuerzo_alquiler_ccaa.R [ruta_canarias-datos]`). Usa las funciones del pipeline (`Vivienda/R/*.R`, `3_modelado/modelado.R`) y el paquete `ranger` |
| `datos/eaes_2024_extracto_empleo.csv` | Respaldo de la EAES 2024 (mediana y media) del parquet de Empleo; solo se usa si no hay `arrow` ni `nanoparquet` |
| `salidas/01_esfuerzo_ccaa_anual_completo.csv` | Todas las CCAA, años, sexos y estadísticos; la columna `origen` distingue lo real de lo estimado |
| `salidas/02_serie_canarias_vs_ccaa.csv` | Serie de Canarias 2008-2026 con mediana, mínimo, máximo, posición y margen de la estimación |
| `salidas/03_ranking_ccaa_2024.csv` | Ranking de 2024 |
| `salidas/04_descomposicion_alquiler_salario.csv` | Cambio del esfuerzo, del alquiler y del salario por periodo |
| `salidas/05_sensibilidad_media_vs_mediana_canarias.csv` | Mediana frente a media |
| `salidas/06_canarias_por_sexo.csv` | Canarias por sexo (2025-2026 estimado) |
| `salidas/07_alquiler_canarias_posterior_eaes.csv` | Alquiler de Canarias 2024-2026 y variación anual |
| `salidas/08_contraste_pipeline_vivienda.csv` | Comparación con `3_modelado/salario_destinado.rds` |
| `datos/smi_boe.csv` | SMI 2008-2027 por tramo de vigencia, con el Real Decreto y la referencia del BOE |
| `salidas/11_esfuerzo_smi_ccaa.csv` | Esfuerzo con el SMI, todas las CCAA y años (prorrateado y frente a la nómina ordinaria) |
| `salidas/12_smi_canarias_serie.csv` | Canarias: SMI frente a salario mediano, posición y mediana de las CCAA |
| `salidas/13_ranking_smi_2026.csv` | Ranking con el SMI, 2026 |
| `salidas/14_smi_sobre_salario_mediano_2024.csv` | Peso del SMI sobre el salario mediano por CCAA |
| `salidas/09_ranking_estimado_2025_2026.csv` | Ranking estimado de 2025 y 2026 con margen orientativo |
| `salidas/10_contraste_proyeccion_web_vs_reentrenada.csv` | Salario y esfuerzo con la proyección de la web frente a la reentrenada |
| `salidas/g1…g7*.png` | Gráficos con la paleta de ODESOCAN (g5: ranking estimado de 2026; g6: Canarias, SMI frente a salario mediano; g7: ranking con el SMI, 2026) |

CSV con separador `;` y coma decimal (formato Excel en español).
