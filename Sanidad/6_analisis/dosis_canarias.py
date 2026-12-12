"""Dosis de antidepresivos e hipnosedantes dispensadas en Canarias por año, día, hora y minuto.

Unidad: dosis diaria definida (DDD). A partir de la DHD (DDD por 1.000 hab. y día):
    DDD/día = DHD / 1000 × población;  DDD/año = DDD/día × días del año;
    DDD/hora = DDD/día / 24;  DDD/minuto = DDD/hora / 60.
"Personas en tratamiento diario equivalente" = DDD/día (una DDD por persona y día).

Origen de cada cifra:
  - 2023: total oficial (INCLASNS 5930/5920); reparto por sexo derivado por ODESOCAN.
  - 2024-2026: estimación ODESOCAN (ARIMA). Como el pipeline proyecta por separado el total
    y cada sexo, y hombres + mujeres no suman exactamente el total, el reparto por sexo se
    reconcilia de arriba abajo: se conserva el total proyectado y se reparte con el peso
    proyectado de cada sexo.
Uso: python Sanidad/6_analisis/dosis_canarias.py
"""
from pathlib import Path
import calendar
import pandas as pd

AQUI = Path(__file__).resolve().parent
SM = AQUI.parent.parent / "Salud mental"

d = pd.read_csv(SM / "4_carga/ced_saludmental.csv", sep=";", decimal=",")
c = d[(d.ccaa == "Canarias") & (d.periodo >= 2023)].copy()

filas = []
for anio, g in c.groupby("periodo"):
    dias = 366 if calendar.isleap(anio) else 365
    g = g.set_index("genero")
    origen_total = "oficial" if g.loc["total", "origen"] == "real" else "estimacion"
    for farm, col in (("antidepresivos", "antidep_ajustado"), ("hipnosedantes", "hipno_ajustado")):
        dia_total = g.loc["total", col] / 1000 * g.loc["total", "censo"]
        dia_sexo = {s: g.loc[s, col] / 1000 * g.loc[s, "censo"] for s in ("mujeres", "hombres")}
        suma = sum(dia_sexo.values())
        for sexo in ("total", "mujeres", "hombres"):
            dia = dia_total if sexo == "total" else dia_total * dia_sexo[sexo] / suma
            filas.append({
                "anio": anio, "farmaco": farm, "sexo": sexo,
                "origen": origen_total if sexo == "total" else
                          ("derivado_odesocan" if origen_total == "oficial" else "estimacion"),
                "dhd": dia / g.loc[sexo, "censo"] * 1000,
                "ddd_anio": dia * dias, "ddd_dia": dia, "ddd_hora": dia / 24,
                "ddd_minuto": dia / 1440,
                "pct_poblacion_trat_diario": dia / g.loc[sexo, "censo"] * 100,
                "desajuste_suma_sexos_pct": (suma / dia_total - 1) * 100,
            })
    filas.append({"anio": anio, "farmaco": "prevalencia", "sexo": "brecha",
                  "origen": "estimacion" if origen_total == "estimacion" else "derivado_odesocan",
                  "brecha_rel_prevalencia": g.loc["total", "brecha_rel"],
                  "razon_m_h_prevalencia": g.loc["mujeres", "t_mental"] / g.loc["hombres", "t_mental"]})
out = pd.DataFrame(filas)
out.round(2).to_csv(AQUI / "dosis_canarias.csv", index=False)
with pd.option_context("display.width", 250, "display.float_format", "{:,.1f}".format):
    print(out.to_string())
