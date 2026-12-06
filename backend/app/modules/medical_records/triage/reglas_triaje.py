from typing import List
import unicodedata

TIEMPOS_ATENCION = {
    1: 0,
    2: 10,
    3: 30,
    4: 120,
    5: 240
}

COLORES = {
    1: "Rojo",
    2: "Naranja",
    3: "Amarillo",
    4: "Verde",
    5: "Azul"
}

DESCRIPCIONES = {
    1: "Inmediato - Riesgo vital",
    2: "Muy urgente - Riesgo vital potencial",
    3: "Urgente - Necesita atención rápida",
    4: "Normal - Urgencia menor",
    5: "No urgente - Puede posponerse"
}


def _normalizar(texto: str) -> str:
    if not texto:
        return ""
    nfkd = unicodedata.normalize("NFKD", texto)
    sin_diacriticos = "".join(c for c in nfkd if not unicodedata.combining(c))
    return " ".join(sin_diacriticos.lower().split())


def calcular_nivel_manchester(motivo: str, dolor: int, tiempo: str, signos: List[str]) -> int:
    """Calcula el nivel de prioridad Manchester (1-5) usando reglas básicas normalizadas."""
    signos_norm = [_normalizar(s) for s in (signos or [])]
    tiempo_norm = _normalizar(tiempo)

    # Nivel 1 (Rojo): riesgo vital inmediato
    for s in signos_norm:
        if (
            (("dificultad" in s or "esfuerzo" in s) and "respirar" in s)
            or "dolor fuerte en el pecho" in s
            or "sangrado abundante" in s
            or "sangrado profuso" in s
            or "perdida de fuerza" in s
            or "paralisis" in s
            or "golpe fuerte en la cabeza" in s
            or "perdida de conocimiento" in s
        ):
            return 1

    # Nivel 2 (Naranja): muy urgente
    if dolor >= 9 or any(
        p in s
        for s in signos_norm
        for p in ("confusion", "desorientacion", "mareos fuertes", "hablar raro")
    ):
        return 2

    # Nivel 3 (Amarillo): urgente
    if dolor >= 7 or any(
        (
            "fiebre" in s
            and (">39" in s or "no baja con medicamentos" in s or "resistente a antitermicos" in s)
        )
        or "vomitos constantes" in s
        or "no poder tomar liquidos" in s
        for s in signos_norm
    ):
        return 3

    # Nivel 4 (Verde): urgencia menor
    if dolor >= 4 or tiempo_norm in {
        "<2 horas",
        "menos de 2 horas",
        "hoy/pocas horas",
        "hoy / pocas horas",
    }:
        return 4

    # Nivel 5 (Azul): no urgente
    return 5
