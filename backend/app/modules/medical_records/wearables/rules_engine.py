"""Motor determinista de alertas tempranas RPM con cooldown anti-spam de 6 horas."""

from __future__ import annotations

from collections import defaultdict
from datetime import datetime, timedelta, timezone
from typing import Dict, List, Optional, Sequence, Tuple

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.modules.medical_records.wearables.models import (
    AlertaBiometrica,
    LecturaBiometrica,
    UmbralBiometricoPaciente,
)

COOLDOWN_ALERTA_HORAS = 6
_SLEEP_STAGE_TYPES = ("SLEEP_DEEP", "SLEEP_LIGHT", "SLEEP_REM")


def _ensure_utc(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _en_cooldown(
    db: Session,
    *,
    id_clinica: int,
    id_paciente: int,
    tipo_alerta: str,
    severidad: str,
    ahora_utc: datetime,
    generadas_en_lote: set[Tuple[str, str]],
) -> bool:
    if (tipo_alerta, severidad) in generadas_en_lote:
        return True

    limite = ahora_utc - timedelta(hours=COOLDOWN_ALERTA_HORAS)
    recientes = (
        db.execute(
            select(AlertaBiometrica.created_at)
            .where(
                AlertaBiometrica.id_clinica == id_clinica,
                AlertaBiometrica.id_paciente == id_paciente,
                AlertaBiometrica.tipo_alerta == tipo_alerta,
                AlertaBiometrica.severidad == severidad,
            )
            .order_by(AlertaBiometrica.created_at.desc())
            .limit(10)
        )
        .scalars()
        .all()
    )
    return any(_ensure_utc(ts) >= limite for ts in recientes if ts is not None)


def _evaluar_frecuencia_cardiaca(
    lecturas_nuevas: Sequence[LecturaBiometrica],
    umbral: UmbralBiometricoPaciente,
) -> List[Tuple[str, str, str, str, float, float, Optional[int]]]:
    """Evalúa lecturas HEART_RATE nuevas y retorna candidatos de alerta."""
    fc_lecturas = [l for l in lecturas_nuevas if l.tipo_metrica == "HEART_RATE"]
    if not fc_lecturas:
        return []

    candidatos: List[Tuple[str, str, str, str, float, float, Optional[int]]] = []

    bajas = [l for l in fc_lecturas if l.valor_numerico < umbral.fc_min_lpm]
    if bajas:
        peor = min(bajas, key=lambda x: x.valor_numerico)
        candidatos.append(
            (
                "BRADICARDIA",
                "CRITICA",
                f"Bradicardia detectada ({peor.valor_numerico:.0f} lpm)",
                (
                    f"Se registró frecuencia cardíaca de {peor.valor_numerico:.0f} lpm, "
                    f"por debajo del umbral mínimo clínico ({umbral.fc_min_lpm:.0f} lpm)."
                ),
                float(peor.valor_numerico),
                float(umbral.fc_min_lpm),
                peor.id_lectura,
            )
        )

    criticas = [l for l in fc_lecturas if l.valor_numerico >= umbral.fc_critica_max_lpm]
    if criticas:
        peor = max(criticas, key=lambda x: x.valor_numerico)
        candidatos.append(
            (
                "TAQUICARDIA",
                "CRITICA",
                f"Taquicardia crítica ({peor.valor_numerico:.0f} lpm)",
                (
                    f"Se registró frecuencia cardíaca crítica de {peor.valor_numerico:.0f} lpm, "
                    f"superando el umbral crítico ({umbral.fc_critica_max_lpm:.0f} lpm)."
                ),
                float(peor.valor_numerico),
                float(umbral.fc_critica_max_lpm),
                peor.id_lectura,
            )
        )
    else:
        advertencias = [l for l in fc_lecturas if l.valor_numerico > umbral.fc_max_lpm]
        if advertencias:
            peor = max(advertencias, key=lambda x: x.valor_numerico)
            candidatos.append(
                (
                    "TAQUICARDIA",
                    "ADVERTENCIA",
                    f"Frecuencia cardíaca elevada ({peor.valor_numerico:.0f} lpm)",
                    (
                        f"Se registró frecuencia cardíaca de {peor.valor_numerico:.0f} lpm, "
                        f"por encima del umbral esperado ({umbral.fc_max_lpm:.0f} lpm)."
                    ),
                    float(peor.valor_numerico),
                    float(umbral.fc_max_lpm),
                    peor.id_lectura,
                )
            )

    return candidatos


def _evaluar_deficit_sueno(
    db: Session,
    *,
    id_clinica: int,
    id_paciente: int,
    umbral: UmbralBiometricoPaciente,
    ahora_utc: datetime,
) -> Optional[Tuple[str, str, str, str, float, float, Optional[int]]]:
    """Detecta déficit sostenido en los últimos N días consecutivos con registro de sueño."""
    ventana_inicio = ahora_utc - timedelta(days=max(umbral.dias_sueno_bajo_consecutivos + 14, 21))
    filas = (
        db.execute(
            select(LecturaBiometrica)
            .where(
                LecturaBiometrica.id_clinica == id_clinica,
                LecturaBiometrica.id_paciente == id_paciente,
                LecturaBiometrica.tipo_metrica.in_(("SLEEP_DURATION", *_SLEEP_STAGE_TYPES)),
                LecturaBiometrica.fin_utc >= ventana_inicio,
            )
            .order_by(LecturaBiometrica.fin_utc.asc())
        )
        .scalars()
        .all()
    )
    if not filas:
        return None

    por_fecha_duracion: Dict[str, float] = defaultdict(float)
    por_fecha_etapas: Dict[str, float] = defaultdict(float)
    ultimo_id_por_fecha: Dict[str, int] = {}

    for fila in filas:
        fecha_key = _ensure_utc(fila.fin_utc).date().isoformat()
        ultimo_id_por_fecha[fecha_key] = fila.id_lectura
        if fila.tipo_metrica == "SLEEP_DURATION":
            por_fecha_duracion[fecha_key] += float(fila.valor_numerico)
        elif fila.tipo_metrica in _SLEEP_STAGE_TYPES:
            por_fecha_etapas[fecha_key] += float(fila.valor_numerico)

    totales_por_fecha: Dict[str, float] = {}
    for fecha_key in set(por_fecha_duracion.keys()) | set(por_fecha_etapas.keys()):
        if fecha_key in por_fecha_duracion:
            totales_por_fecha[fecha_key] = por_fecha_duracion[fecha_key]
        else:
            totales_por_fecha[fecha_key] = por_fecha_etapas[fecha_key]

    fechas_ordenadas = sorted(totales_por_fecha.keys())
    req = int(umbral.dias_sueno_bajo_consecutivos)
    if len(fechas_ordenadas) < req:
        return None

    ultimas_fechas = fechas_ordenadas[-req:]
    valores = [totales_por_fecha[f] for f in ultimas_fechas]
    if all(v < float(umbral.sueno_min_minutos) for v in valores):
        promedio = sum(valores) / len(valores)
        return (
            "DEFICIT_SUENO",
            "ADVERTENCIA",
            f"Déficit sostenido de sueño ({req} noches)",
            (
                f"Promedio de {promedio:.0f} min de sueño en las últimas {req} noches "
                f"con registro, por debajo del mínimo ({umbral.sueno_min_minutos} min)."
            ),
            round(promedio, 1),
            float(umbral.sueno_min_minutos),
            ultimo_id_por_fecha.get(ultimas_fechas[-1]),
        )
    return None


def evaluar_alertas_biometricas(
    db: Session,
    *,
    id_clinica: int,
    id_paciente: int,
    umbral: UmbralBiometricoPaciente,
    lecturas_nuevas: Sequence[LecturaBiometrica],
    ahora_utc: Optional[datetime] = None,
) -> List[AlertaBiometrica]:
    """Evalúa umbrales clínicos sobre lecturas nuevas y persiste alertas respetando cooldown."""
    if not lecturas_nuevas:
        return []

    ahora = _ensure_utc(ahora_utc or datetime.now(timezone.utc))
    candidatos = _evaluar_frecuencia_cardiaca(lecturas_nuevas, umbral)

    tiene_sueno_nuevo = any(
        l.tipo_metrica in ("SLEEP_DURATION", *_SLEEP_STAGE_TYPES) for l in lecturas_nuevas
    )
    if tiene_sueno_nuevo:
        alerta_sueno = _evaluar_deficit_sueno(
            db,
            id_clinica=id_clinica,
            id_paciente=id_paciente,
            umbral=umbral,
            ahora_utc=ahora,
        )
        if alerta_sueno is not None:
            candidatos.append(alerta_sueno)

    generadas: List[AlertaBiometrica] = []
    claves_en_lote: set[Tuple[str, str]] = set()

    for tipo_alerta, severidad, titulo, descripcion, valor, umbral_ref, id_lectura in candidatos:
        if _en_cooldown(
            db,
            id_clinica=id_clinica,
            id_paciente=id_paciente,
            tipo_alerta=tipo_alerta,
            severidad=severidad,
            ahora_utc=ahora,
            generadas_en_lote=claves_en_lote,
        ):
            continue

        alerta = AlertaBiometrica(
            id_clinica=id_clinica,
            id_paciente=id_paciente,
            id_lectura=id_lectura,
            tipo_alerta=tipo_alerta,
            severidad=severidad,
            estado="ACTIVA",
            titulo=titulo,
            descripcion=descripcion,
            valor_detectado=valor,
            umbral_referencia=umbral_ref,
            created_at=ahora,
        )
        db.add(alerta)
        db.flush()
        generadas.append(alerta)
        claves_en_lote.add((tipo_alerta, severidad))

    return generadas
