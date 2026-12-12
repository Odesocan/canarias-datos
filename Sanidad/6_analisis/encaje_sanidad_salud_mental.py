"""Encaje entre el sistema sanitario y la salud mental (17 CCAA, solo datos oficiales).

Cruza la tabla global de Sanidad con la de Salud mental en los años con dato oficial
común y genera:
  - encaje_correlaciones.csv : Spearman (2019 y 2023) entre variables del sistema y de
        salud mental, con p-valor por permutación (n = 17; asociación ecológica, no causal)
  - encaje_canarias.csv      : personas con trastorno mental registrado por médico/a de AP,
        y consumo observado frente al esperado según la dotación de medicina de AP
  - encaje_sanidad_salud_mental.png : 3 paneles (2023)
Uso: python Sanidad/6_analisis/encaje_sanidad_salud_mental.py
"""
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

AQUI = Path(__file__).resolve().parent
RAIZ = AQUI.parent.parent
VERDE, GRIS, CLARO, TINTA = "#0e9f6e", "#6b7280", "#c7cbd1", "#12211b"
rng = np.random.default_rng(2026)

s = pd.read_csv(RAIZ / "Sanidad/4_carga/global_sanidad.csv", sep=";", decimal=",")
s = s[(s.origen == "real") & ~s.ccaa.isin(["Ceuta", "Melilla"])].copy()
s["gasto_pc"] = s.imp_sanidad_eur / s.poblacion_total
m = pd.read_csv(RAIZ / "Salud mental/4_carga/ced_saludmental.csv", sep=";", decimal=",")
m = m[(m.genero == "total") & (m.origen == "real")].copy()
m["ratio_hipno_antidep"] = m.hipno_ajustado / m.antidep_ajustado
d = s.merge(m[["ccaa", "periodo", "t_mental", "antidep_ajustado", "hipno_ajustado",
               "ratio_hipno_antidep"]], on=["ccaa", "periodo"])
# Personas con trastorno mental registrado por cada profesional de medicina de AP
d["tm_por_medico_ap"] = d.t_mental * 10 / d.med_ap

SIS = ["espera_ae", "gasto_pc", "pct_pib_sanidad", "med_ap", "enf_ap", "med_ae",
       "mort_evitable_idx"]
SM = ["t_mental", "antidep_ajustado", "hipno_ajustado", "ratio_hipno_antidep"]


def spearman_perm(a, b, n_perm=20000):
    a, b = pd.Series(a).rank().values, pd.Series(b).rank().values
    r = np.corrcoef(a, b)[0, 1]
    null = np.array([np.corrcoef(a, rng.permutation(b))[0, 1] for _ in range(n_perm)])
    return r, (np.abs(null) >= abs(r)).mean()


filas = []
for anio in (2019, 2023):
    x = d[d.periodo == anio]
    for a in SIS:
        for b in SM:
            xx = x[[a, b]].dropna()
            r, p = spearman_perm(xx[a], xx[b])
            filas.append({"anio": anio, "sistema": a, "salud_mental": b, "rho": r,
                          "p_perm": p, "n": len(xx)})
cor = pd.DataFrame(filas)
cor.round(3).to_csv(AQUI / "encaje_correlaciones.csv", index=False)

x = d[d.periodo == 2023].set_index("ccaa")
esperado = {}
for v in ("antidep_ajustado", "hipno_ajustado"):
    coef = np.polyfit(x.med_ap, x[v], 1)
    esperado[v] = (coef, np.polyval(coef, x.med_ap["Canarias"]))
can = d[d.ccaa == "Canarias"][["periodo", "med_ap", "t_mental", "tm_por_medico_ap"]].copy()
can["tm_por_medico_ap_media"] = can.periodo.map(d.groupby("periodo").tm_por_medico_ap.mean())
can["puesto"] = can.periodo.map(
    d.assign(r=d.groupby("periodo").tm_por_medico_ap.rank(ascending=False, method="min"))
     .query("ccaa == 'Canarias'").set_index("periodo").r)
can["antidep_esperado_2023"] = np.where(can.periodo == 2023, esperado["antidep_ajustado"][1], np.nan)
can["hipno_esperado_2023"] = np.where(can.periodo == 2023, esperado["hipno_ajustado"][1], np.nan)
can.round(2).to_csv(AQUI / "encaje_canarias.csv", index=False)

# ---------- figura ----------
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 9,
                     "axes.edgecolor": "#d1d5db", "xtick.color": GRIS, "ytick.color": GRIS})
fig, axes = plt.subplots(1, 3, figsize=(14, 4.6), gridspec_kw={"width_ratios": [1.15, 1, 1]})

ax = axes[0]
o = x.tm_por_medico_ap.sort_values()
cols = [VERDE if c == "Canarias" else CLARO for c in o.index]
ax.barh(range(len(o)), o.values, color=cols, height=0.72)
ax.set_yticks(range(len(o)), [c.replace("Comunidad Foral de ", "").replace("Comunidad ", "C. ")
                              .replace("Principado de ", "").replace("Región de ", "")
                              for c in o.index], fontsize=8)
ax.axvline(o.mean(), color=GRIS, ls="--", lw=1.3)
ax.text(o.mean() + 5, 0.2, f"Media {o.mean():.0f}", fontsize=7.5, color=GRIS)
ax.text(o["Canarias"] + 5, list(o.index).index("Canarias"), f"{o['Canarias']:.0f}",
        va="center", fontsize=8.5, fontweight="bold", color=TINTA)
ax.set_title("Personas con trastorno mental registrado\npor profesional de medicina de AP, 2023",
             fontsize=9.5, color=TINTA, loc="left")
ax.spines[["top", "right"]].set_visible(False); ax.tick_params(axis="y", length=0)

for ax, v, tit in ((axes[1], "antidep_ajustado", "Antidepresivos (DHD)"),
                   (axes[2], "hipno_ajustado", "Hipnóticos y sedantes (DHD)")):
    coef, pred = esperado[v]
    r = cor.query("anio == 2023 and sistema == 'med_ap' and salud_mental == @v").iloc[0]
    xs = np.linspace(x.med_ap.min() - 0.02, x.med_ap.max() + 0.02, 50)
    ax.plot(xs, np.polyval(coef, xs), color=GRIS, lw=1.3, ls="--")
    otros = x.drop("Canarias")
    ax.scatter(otros.med_ap, otros[v], s=34, color=CLARO, edgecolor="white", lw=1, zorder=3)
    ax.scatter([x.med_ap["Canarias"]], [x[v]["Canarias"]], s=60, color=VERDE,
               edgecolor="white", lw=1.5, zorder=4)
    ax.annotate(f"Canarias {x[v]['Canarias']:.1f}\n(esperado {pred:.1f})",
                (x.med_ap["Canarias"], x[v]["Canarias"]), xytext=(-10, 10), ha="right",
                textcoords="offset points", fontsize=8, color=TINTA, fontweight="bold")
    ax.set_title(f"{tit} y medicina de AP, 2023\n"
                 f"Spearman ρ = {r.rho:+.2f} (p = {r.p_perm:.2f}, n = 17)".replace(".", ","),
                 fontsize=9.5, color=TINTA, loc="left")
    ax.set_xlabel("Medicina de atención primaria por 1.000 hab.", color=GRIS)
    ax.grid(color="#f0f0f0"); ax.spines[["top", "right"]].set_visible(False)

fig.text(0.01, -0.04, "Solo datos oficiales (2023). Línea discontinua: ajuste lineal entre las 17 CCAA "
         "(valor esperado según la dotación de AP). Asociaciones ecológicas entre comunidades, no causales.\n"
         "Fuentes: Ministerio de Sanidad, INCLASNS 4060, 1365 (BDCAP), 5930 y 5920. Elaboración: ODESOCAN, "
         "Canarias en Datos.", fontsize=7.5, color=GRIS)
fig.tight_layout()
fig.savefig(AQUI / "encaje_sanidad_salud_mental.png", dpi=200, bbox_inches="tight")

piv = cor.pivot_table(index=["anio", "sistema"], columns="salud_mental", values="rho").round(2)
print(piv.to_string()); print(can.round(1).to_string())
