"""Posición de Canarias en cinco indicadores de derecho a la salud.

Lee la tabla global de Sanidad (solo valores reales, 17 CCAA sin Ceuta ni Melilla)
y el índice FADSP (CSV manual, fuente: prensa que cita los informes FADSP) y genera:
  - posicion_canarias.csv : valor, media, mínimo, máximo y puesto de Canarias por año
  - posicion_canarias.png : small multiples Canarias vs media y rango autonómico
Puesto 1 = situación más favorable al derecho (más gasto y personal, menos espera,
menos privatización).
Uso: python Sanidad/6_analisis/posicion_canarias.py
"""
from pathlib import Path
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

AQUI = Path(__file__).resolve().parent
SAN = AQUI.parent
VERDE, GRIS, BANDA, TINTA = "#0e9f6e", "#6b7280", "#e5e7eb", "#12211b"

VARS = {  # columna: (título, unidad, menor_es_mejor)
    "pct_pib_sanidad": ("Gasto sanitario público presupuestado", "% del PIB regional", False),
    "espera_ae": ("Espera para la 1.ª consulta especializada", "días", True),
    "enf_ap": ("Enfermería de atención primaria", "por 1.000 hab.", False),
    "med_ae": ("Medicina de atención especializada", "por 1.000 hab.", False),
}

d = pd.read_csv(SAN / "4_carga/global_sanidad.csv", sep=";", decimal=",")
d = d[(d.origen == "real") & ~d.ccaa.isin(["Ceuta", "Melilla"]) & (d.periodo >= 2012)]

filas = []
for col, (tit, uni, menor) in VARS.items():
    p = d.pivot_table(index="periodo", columns="ccaa", values=col).dropna(how="all")
    r = pd.DataFrame({
        "indicador": col, "periodo": p.index, "canarias": p["Canarias"].values,
        "media_ccaa": p.mean(axis=1).values, "min_ccaa": p.min(axis=1).values,
        "max_ccaa": p.max(axis=1).values,
        "puesto": p.rank(axis=1, ascending=menor, method="min")["Canarias"].values,
        "n_ccaa": p.notna().sum(axis=1).values,
    })
    filas.append(r)
tab = pd.concat(filas, ignore_index=True)

# Gasto por habitante: contexto del ratio sobre PIB (Canarias tiene el PIB pc más bajo)
d = d.assign(gasto_pc=d.imp_sanidad_eur / d.poblacion_total)
p = d.pivot_table(index="periodo", columns="ccaa", values="gasto_pc").dropna(how="all")
tab = pd.concat([tab, pd.DataFrame({
    "indicador": "gasto_pc", "periodo": p.index, "canarias": p["Canarias"].values,
    "media_ccaa": p.mean(axis=1).values, "min_ccaa": p.min(axis=1).values,
    "max_ccaa": p.max(axis=1).values,
    "puesto": p.rank(axis=1, ascending=False, method="min")["Canarias"].values,
    "n_ccaa": p.notna().sum(axis=1).values})], ignore_index=True)
tab.round(3).to_csv(AQUI / "posicion_canarias.csv", index=False)

# ---------- figura ----------
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 9,
                     "axes.edgecolor": "#d1d5db", "axes.labelcolor": TINTA,
                     "xtick.color": GRIS, "ytick.color": GRIS})
fig, axes = plt.subplots(1, 5, figsize=(16, 3.9))
for ax, (col, (tit, uni, menor)) in zip(axes, VARS.items()):
    t = tab[tab.indicador == col]
    ax.fill_between(t.periodo, t.min_ccaa, t.max_ccaa, color=BANDA, lw=0, label="Rango CCAA")
    ax.plot(t.periodo, t.media_ccaa, color=GRIS, lw=1.6, ls="--", label="Media CCAA")
    ax.plot(t.periodo, t.canarias, color=VERDE, lw=2.2, marker="o", ms=3.5, label="Canarias")
    u = t.iloc[-1]
    ax.annotate(f"{int(u.puesto)}.ª de {int(u.n_ccaa)}", (u.periodo, u.canarias),
                xytext=(0, 9), textcoords="offset points", ha="center", color=TINTA,
                fontsize=9, fontweight="bold")
    ax.set_title(f"{tit}\n{uni}" + ("  (menos es mejor)" if menor else ""),
                 fontsize=9.5, color=TINTA, loc="left")
    ax.grid(axis="y", color="#f0f0f0"); ax.spines[["top", "right"]].set_visible(False)
    ax.set_xlim(2011.5, 2025.5); ax.set_xticks([2012, 2015, 2018, 2021, 2024])
    if col == "enf_ap":
        ax.text(0.03, 0.03, "Saltos 2018-19 y 2023-24:\npendiente de verificar en SIAP",
                transform=ax.transAxes, va="bottom", fontsize=7.2, color=GRIS)

ax = axes[4]
f = pd.read_csv(AQUI / "fadsp_privatizacion.csv")
c = f[f.ccaa == "Canarias"]
c = c.sort_values("edicion")
ax.plot(c.edicion[:2], c.puntos[:2], color=VERDE, lw=1.4, ls=":")  # ediciones intermedias sin dato
ax.plot(c.edicion[1:], c.puntos[1:], color=VERDE, lw=2.2)
ax.plot(c.edicion, c.puntos, "o", color=VERDE, ms=5)
offs = {2014: (0, 9), 2024: (-14, 4), 2025: (0, 9), 2026: (14, 4)}
for _, r in c.iterrows():
    lab = f"{r.puntos:g}" + (f" ({int(r.posicion)}.ª)" if pd.notna(r.posicion) else "")
    ax.annotate(lab, (r.edicion, r.puntos), xytext=offs[r.edicion], textcoords="offset points",
                ha="center", fontsize=8.5, color=TINTA)
ax.plot([2026], [21.8], marker="_", ms=14, mew=2, color=GRIS)
ax.annotate("Media CCAA\n2026: 21,8", (2026, 21.8), xytext=(0, -24),
            textcoords="offset points", ha="center", fontsize=7.5, color=GRIS)
ax.text(2019, 15.2, "ediciones 2015-2023\nsin dato verificado", fontsize=7.2,
        color=GRIS, ha="center")
ax.set_title("Índice de privatización FADSP\npuntos (menos es mejor)", fontsize=9.5,
             color=TINTA, loc="left")
ax.set_ylim(14, 32); ax.set_xlim(2013, 2027.5)
ax.set_xticks([2014, 2018, 2022, 2026])
ax.grid(axis="y", color="#f0f0f0"); ax.spines[["top", "right"]].set_visible(False)

h, l = axes[0].get_legend_handles_labels()
fig.legend(h[::-1], l[::-1], loc="upper center", ncol=3, frameon=False, fontsize=9,
           bbox_to_anchor=(0.5, 1.02))
fig.text(0.01, -0.04, "Fuentes: Ministerio de Sanidad, INCLASNS (SISLE-SNS, SIAP, SIAE); "
         "presupuestos autonómicos y PIB regional (Canarias en Datos); FADSP, informes de "
         "privatización 2024-2026 según prensa. Puesto 1 = situación más favorable al derecho. "
         "Elaboración: ODESOCAN.", fontsize=7.5, color=GRIS)
fig.tight_layout(rect=(0, 0, 1, 0.94))
fig.savefig(AQUI / "posicion_canarias.png", dpi=200, bbox_inches="tight")
print(tab[tab.periodo.isin([2015, 2019, 2023, 2024, 2025])].round(2).to_string())
