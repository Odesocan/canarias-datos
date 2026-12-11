"""Tests del parseo numérico de transform/cleaner.py."""

import pytest

from transform.cleaner import HistoricoCleaner

parse_precio = HistoricoCleaner._parse_spanish_decimal
parse_pct = HistoricoCleaner._parse_percentage


@pytest.mark.parametrize(
    "raw, esperado",
    [
        # Casos del bug: el «2» de «m2» se pegaba al número.
        ("15,6 €/m2", 15.6),
        ("10 €/m2", 10.0),
        ("1.234,5 €/m²", 1234.5),
        # Variantes de formato.
        ("9,8 €/m2", 9.8),
        ("21,3 €/m²", 21.3),
        ("12,5", 12.5),
        ("12.5", 12.5),
        ("1.234,56", 1234.56),
        ("  7,0 € / m2 ", 7.0),
    ],
)
def test_precio_m2(raw, esperado):
    assert parse_precio(raw) == pytest.approx(esperado)


@pytest.mark.parametrize("raw", ["-", "--", "n.d.", "N/A", "", None, "€/m2"])
def test_precio_m2_nulos(raw):
    assert parse_precio(raw) is None


def test_precio_m2_entero_no_cae_fuera_de_rango():
    """Un precio entero no debe multiplicarse por 10 al leer la unidad."""
    valor = parse_precio("10 €/m2")
    assert 2 <= valor <= 60


@pytest.mark.parametrize(
    "raw, esperado",
    [
        # Formatos que publica Idealista (con espacio tras el signo).
        ("+ 1,3 %", 1.3),
        ("- 0,5 %", -0.5),
        ("0,0 %", 0.0),
        ("+ 12,5 %", 12.5),
        ("- 10,2 %", -10.2),
        # Formatos del docstring.
        ("1,2%", 1.2),
        ("-0,5%", -0.5),
        ("1.2%", 1.2),
    ],
)
def test_porcentaje(raw, esperado):
    assert parse_pct(raw) == pytest.approx(esperado)


@pytest.mark.parametrize("raw", ["-", "n.d.", "", None])
def test_porcentaje_nulos(raw):
    assert parse_pct(raw) is None


def test_clean_extremo_a_extremo():
    registros = [
        {
            "mes_raw": "Marzo 2026",
            "precio_m2_raw": "15,6 €/m2",
            "variacion_mensual_raw": "+ 1,3 %",
            "variacion_trimestral_raw": "- 0,4 %",
            "variacion_anual_raw": "n.d.",
            "comunidad": "Canarias",
            "codigo_ccaa": "05",
            "fecha_extraccion": "2026-04-22T13:40:48+00:00",
        },
        {
            "mes_raw": "Febrero 2026",
            "precio_m2_raw": "10 €/m2",
            "variacion_mensual_raw": "0,0 %",
            "variacion_trimestral_raw": "+ 2,1 %",
            "variacion_anual_raw": "+ 7,5 %",
            "comunidad": "Canarias",
            "codigo_ccaa": "05",
            "fecha_extraccion": "2026-04-22T13:40:48+00:00",
        },
    ]
    df = HistoricoCleaner().clean(registros)
    assert df["precio_m2"].tolist() == pytest.approx([15.6, 10.0])
    assert df["variacion_mensual"].tolist() == pytest.approx([1.3, 0.0])
    assert df["variacion_trimestral"].tolist() == pytest.approx([-0.4, 2.1])
