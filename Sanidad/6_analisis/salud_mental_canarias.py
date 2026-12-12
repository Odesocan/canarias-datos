"""Salud mental: posición de Canarias distinguiendo dato oficial y estimación ODESOCAN.

Lee la tabla de carga del área de Salud mental (17 CCAA, total) y genera:
  - salud_mental_canarias.csv : Canarias, media, rango y puesto por año, con su origen
        origen = "oficial"   -> INCLASNS (Ministerio de Sanidad), hasta 2023
        origen = "estimacion"-> proyección ODESOCAN 2024-2026 (ARIMA, elegido por
                                validación cruzada temporal frente a ETS, Prophet, RF, XGBoost)
  - salud_mental_canarias.png : 3 paneles, tramo estimado sombreado y en trazo discontinuo
Puesto 1 = valor más alto (mayor prevalencia registrada o mayor consumo).
Uso: python Sanidad/6_analisis/salud_mental_canarias.py
"""
from pathlib import Path
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

AQUI = Path(__file__).resolve().parent
SM = AQUI.parent.parent / "Salud mental"
VERDE, GRIS, BANDA, TINTA = "#0e9f6e", "#6b7280", "#e5e7eb", "#12211b"
VARS = {
    "t_mental": ("Población con trastorno mental registrado", "% (BDCAP, INCLASNS 1365)"),
    "antidep_ajustado": ("Consumo de antidepresivos", "DHD (INCLASNS 5930)"),
    "hipno_ajustado": ("Consumo de hipnóticos y sedantes", "DHD (INCLASNS 5920)"),
}

d = pd.read_csv(SM / "4_carga/ced_saludmental.csv", sep=";", decimal=",")
d = d[d.genero == "total"]
ori = d.groupby("periodo").origen.first().map({"real": "oficial", "proyeccion": "estimacion"})

filas = []
for col in VARS:
    p = d.pivot_table(index="periodo", columns="ccaa", values=col).dropna(how="all")
    filas.append(pd.DataFrame({
        "indicador": col, "periodo": p.index, "origen": ori.reindex(p.index).values,
        "canarias": p["Canarias"].values, "media_ccaa": p.mean(axis=1).values,
        "min_ccaa": p.min(axis=1).values, "max_ccaa": p.max(axis=1).values,
        "puesto": p.rank(axis=1, ascending=False, method="min")["Canarias"].values,
        "n_ccaa": p.notna().sum(axis=1).values}))
tab = pd.concat(filas, ignore_index=True)
tab.round(3).to_csv(AQUI / "salud_mental_canarias.csv", index=False)

plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 9,
                     "axes.edgecolor": "#d1d5db", "xtick.color": GRIS, "ytick.color": GRIS})
fig, axes = plt.subplots(1, 3, figsize=(13, 4))
for ax, (col, (tit, uni)) in zip(axes, VARS.items()):
    t = tab[tab.indicador == col]
    r = t[t.origen == "oficial"]
    e = t[t.periodo >= r.periodo.max()]  # incluye el último año oficial para enlazar
    ax.axvspan(r.periodo.max() + 0.5, t.periodo.max() + 0.5, color="#f3f4f6", lw=0)
    ax.fill_between(t.periodo, t.min_ccaa, t.max_ccaa, color=BANDA, lw=0, alpha=0.9,
                    label="Rango CCAA")
    ax.plot(r.periodo, r.media_ccaa, color=GRIS, lw=1.6, ls="--", label="Media CCAA")
    ax.plot(e.periodo, e.media_ccaa, color=GRIS, lw=1.2, ls=":")
    ax.plot(r.periodo, r.canarias, color=VERDE, lw=2.2, marker="o", ms=3.5,
            label="Canarias (dato oficial)")
    ax.plot(e.periodo, e.canarias, color=VERDE, lw=1.8, ls=(0, (3, 2)))
    ax.plot(e.periodo[1:], e.canarias[1:], color=VERDE, lw=1.8, ls=(0, (3, 2)), marker="o",
            ms=4, mfc="white", label="Canarias (estimación ODESOCAN)")
    ax.plot(r.periodo[-1:], r.canarias[-1:], "o", color=VERDE, ms=3.5, zorder=5)
    for row, dy in ((r.iloc[-1], 9), (t.iloc[-1], 9)):
        ax.annotate(f"{int(row.puesto)}.ª", (row.periodo, row.canarias), xytext=(0, dy),
                    textcoords="offset points", ha="center", fontsize=8.5,
                    fontweight="bold", color=TINTA)
    ax.text(r.periodo.max() + 0.7, 0.03, "Estimación\nARIMA", transform=ax.get_xaxis_transform(),
            fontsize=7.2, color=GRIS, va="bottom")
    ax.set_title(f"{tit}\n{uni}", fontsize=9.5, color=TINTA, loc="left")
    ax.set_xticks([2010, 2014, 2018, 2022, 2026]); ax.set_xlim(2009.5, 2026.8)
    ax.grid(axis="y", color="#f0f0f0"); ax.spines[["top", "right"]].set_visible(False)
h, l = axes[1].get_legend_handles_labels()
order = [2, 3, 1, 0]  # Canarias oficial, estimación, media, rango
fig.legend([h[i] for i in order], [l[i] for i in order], loc="upper center", ncol=4,
           frameon=False, fontsize=9, bbox_to_anchor=(0.5, 1.03))
fig.text(0.01, -0.05, "Puesto entre 17 CCAA de mayor a menor valor (1.ª = el más alto), en el último "
         "año oficial (2023) y en la estimación 2026. DHD: dosis diarias definidas por 1.000 hab. y día.\n"
         "Fuentes: Ministerio de Sanidad, INCLASNS (BDCAP; consumo farmacéutico del SNS). "
         "Estimaciones 2024-2026: ODESOCAN, Canarias en Datos (ARIMA, validación cruzada temporal).",
         fontsize=7.5, color=GRIS)
fig.tight_layout(rect=(0, 0, 1, 0.93))
fig.savefig(AQUI / "salud_mental_canarias.png", dpi=200, bbox_inches="tight")
print(tab[tab.periodo.isin([2013, 2023, 2026])].round(2).to_string())
