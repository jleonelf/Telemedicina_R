"""Servicios de negocio para Monitoreo Remoto Preventivo (RPM) con Wearables."""

from __future__ import annotations

from collections import defaultdict
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional, Tuple

from fastapi import HTTPException, status
from sqlalchemy import desc, select
from sqlalchemy.orm import Session

from app.core.audit import registrar_auditoria
from app.modules.appointments.models import Cita, Medico
from app.modules.auth.models import Usuario
from app.modules.communications.notificaciones.service import NotificacionService
from app.modules.medical_records.hce.models import Consulta
from app.modules.medical_records.hce.service import get_or_create_historia_by_paciente
from app.modules.medical_records.models import Paciente
from app.modules.medical_records.patient_profile.service import (
    get_patient_by_id,
    get_patient_by_user_id,
)
from app.modules.medical_records.wearables.models import (
    AlertaBiometrica,
    DispositivoWearablePaciente,
    LecturaBiometrica,
    UmbralBiometricoPaciente,
)
from app.modules.medical_records.wearables.rules_engine import (
    _ensure_utc,
    evaluar_alertas_biometricas,
)
from app.modules.medical_records.wearables.schemas import (
    AlertaBiometricaOut,
    AlertaEstadoUpdateRequest,
    ResumenBiometricoOut,
    SerieDiariaBiometricaOut,
    SerieHorariaFcOut,
    UmbralBiometricoOut,
    UmbralBiometricoUpdateRequest,
    WearableSyncRequest,
    WearableSyncResponse,
    WearableVinculacionOut,
    WearableVinculacionRequest,
)

_SLEEP_STAGE_TYPES = ("SLEEP_DEEP", "SLEEP_LIGHT", "SLEEP_REM")


def _ahora_utc() -> datetime:
    return datetime.now(timezone.utc)


def _resolve_clinica_id(current_user: Usuario, tenant_id: Optional[int]) -> int:
    if tenant_id is not None:
        return int(tenant_id)
    if getattr(current_user, "id_clinica", None) is not None:
        return int(current_user.id_clinica)
    return 1


def _resolve_patient_for_user(
    db: Session, current_user: Usuario, tenant_id: Optional[int]
) -> Tuple[Paciente, int]:
    clinica_id = _resolve_clinica_id(current_user, tenant_id)
    paciente = get_patient_by_user_id(
        db, current_user.id_usuario, tenant_id=clinica_id
    )
    if not paciente:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Perfil de paciente no encontrado en esta clínica",
        )
    return paciente, clinica_id


def _get_or_create_umbral(
    db: Session, id_clinica: int, id_paciente: int
) -> UmbralBiometricoPaciente:
    umbral = (
        db.execute(
            select(UmbralBiometricoPaciente).where(
                UmbralBiometricoPaciente.id_clinica == id_clinica,
                UmbralBiometricoPaciente.id_paciente == id_paciente,
            )
        )
        .scalars()
        .first()
    )
    if umbral:
        return umbral

    umbral = UmbralBiometricoPaciente(
        id_clinica=id_clinica,
        id_paciente=id_paciente,
    )
    db.add(umbral)
    db.flush()
    return umbral


def _get_latest_vinculacion(
    db: Session, id_clinica: int, id_paciente: int
) -> Optional[DispositivoWearablePaciente]:
    return (
        db.execute(
            select(DispositivoWearablePaciente)
            .where(
                DispositivoWearablePaciente.id_clinica == id_clinica,
                DispositivoWearablePaciente.id_paciente == id_paciente,
            )
            .order_by(desc(DispositivoWearablePaciente.id_dispositivo))
        )
        .scalars()
        .first()
    )


def _buscar_medico_tratante_usuario_id(
    db: Session, id_paciente: int, id_clinica: int
) -> Optional[int]:
    from app.modules.medical_records.hce.models import HistoriaClinica

    cita = (
        db.execute(
            select(Cita)
            .where(
                Cita.id_clinica == id_clinica,
                Cita.id_paciente == id_paciente,
            )
            .order_by(desc(Cita.fecha_cita), desc(Cita.id_cita))
        )
        .scalars()
        .first()
    )
    if cita and cita.id_medico:
        medico = db.get(Medico, cita.id_medico)
        if medico and medico.id_usuario:
            return int(medico.id_usuario)

    consulta = (
        db.execute(
            select(Consulta)
            .join(HistoriaClinica, Consulta.id_historia == HistoriaClinica.id_historia)
            .where(
                HistoriaClinica.id_clinica == id_clinica,
                HistoriaClinica.id_paciente == id_paciente,
            )
            .order_by(desc(Consulta.fecha_consulta), desc(Consulta.id_consulta))
        )
        .scalars()
        .first()
    )
    if consulta and consulta.id_medico:
        medico = db.get(Medico, consulta.id_medico)
        if medico and medico.id_usuario:
            return int(medico.id_usuario)
    return None


def obtener_mi_vinculacion(
    db: Session, current_user: Usuario, tenant_id: Optional[int]
) -> Optional[WearableVinculacionOut]:
    paciente, clinica_id = _resolve_patient_for_user(db, current_user, tenant_id)
    disp = _get_latest_vinculacion(db, clinica_id, paciente.id_paciente)
    if not disp:
        return None
    return WearableVinculacionOut.model_validate(disp)


def vincular_dispositivo(
    db: Session,
    *,
    current_user: Usuario,
    tenant_id: Optional[int],
    payload: WearableVinculacionRequest,
    ip_cliente: str = "0.0.0.0",
) -> WearableVinculacionOut:
    paciente, clinica_id = _resolve_patient_for_user(db, current_user, tenant_id)
    ahora = _ahora_utc()

    disp = _get_latest_vinculacion(db, clinica_id, paciente.id_paciente)
    datos_anteriores = None
    if disp is None:
        disp = DispositivoWearablePaciente(
            id_clinica=clinica_id,
            id_paciente=paciente.id_paciente,
            canal=payload.canal,
            modelo_dispositivo=payload.modelo_dispositivo,
            app_fuente_nombre=payload.app_fuente_nombre,
            consentimiento_otorgado=payload.consentimiento_otorgado,
            fecha_consentimiento=ahora,
            estado=payload.estado,
        )
        db.add(disp)
        db.flush()
    else:
        datos_anteriores = {
            "canal": disp.canal,
            "modelo_dispositivo": disp.modelo_dispositivo,
            "estado": disp.estado,
            "consentimiento_otorgado": disp.consentimiento_otorgado,
        }
        disp.canal = payload.canal
        disp.modelo_dispositivo = payload.modelo_dispositivo
        disp.app_fuente_nombre = payload.app_fuente_nombre
        disp.consentimiento_otorgado = payload.consentimiento_otorgado
        disp.fecha_consentimiento = ahora
        disp.estado = payload.estado
        db.flush()

    _get_or_create_umbral(db, clinica_id, paciente.id_paciente)

    registrar_auditoria(
        db,
        id_usuario=current_user.id_usuario,
        id_clinica=clinica_id,
        tabla_afectada="dispositivos_wearable_paciente",
        registro_id=disp.id_dispositivo,
        accion="WEARABLE_VINCULAR" if payload.estado == "ACTIVO" else "WEARABLE_DESVINCULAR",
        descripcion=(
            f"Paciente {paciente.id_paciente} actualizó wearable "
            f"{payload.modelo_dispositivo} ({payload.canal}) a {payload.estado}"
        ),
        datos_anteriores=datos_anteriores,
        datos_nuevos={
            "canal": disp.canal,
            "modelo_dispositivo": disp.modelo_dispositivo,
            "app_fuente_nombre": disp.app_fuente_nombre,
            "consentimiento_otorgado": disp.consentimiento_otorgado,
            "estado": disp.estado,
        },
        direccion_ip=ip_cliente,
    )

    db.commit()
    db.refresh(disp)
    return WearableVinculacionOut.model_validate(disp)


def sincronizar_lecturas(
    db: Session,
    *,
    current_user: Usuario,
    tenant_id: Optional[int],
    payload: WearableSyncRequest,
) -> WearableSyncResponse:
    paciente, clinica_id = _resolve_patient_for_user(db, current_user, tenant_id)
    ahora = _ahora_utc()

    disp = _get_latest_vinculacion(db, clinica_id, paciente.id_paciente)
    if disp is None:
        disp = DispositivoWearablePaciente(
            id_clinica=clinica_id,
            id_paciente=paciente.id_paciente,
            canal=payload.canal,
            modelo_dispositivo=payload.modelo_dispositivo,
            app_fuente_nombre=payload.app_fuente_nombre,
            consentimiento_otorgado=True,
            fecha_consentimiento=ahora,
            estado="ACTIVO",
            ultima_sincronizacion_utc=ahora,
        )
        db.add(disp)
        db.flush()
    else:
        disp.modelo_dispositivo = payload.modelo_dispositivo
        if payload.app_fuente_nombre is not None:
            disp.app_fuente_nombre = payload.app_fuente_nombre
        disp.ultima_sincronizacion_utc = ahora
        if disp.estado != "ACTIVO":
            disp.estado = "ACTIVO"
        db.flush()

    historia = get_or_create_historia_by_paciente(
        db, paciente.id_paciente, tenant_id=clinica_id
    )
    umbral = _get_or_create_umbral(db, clinica_id, paciente.id_paciente)

    # Deduplicación dentro del lote y contra base de datos (idempotencia estricta)
    inicios = [_ensure_utc(item.inicio_utc) for item in payload.lecturas]
    min_inicio = min(inicios) - timedelta(seconds=1)
    max_inicio = max(inicios) + timedelta(seconds=1)
    tipos_lote = list({item.tipo_metrica for item in payload.lecturas})

    existentes_db = (
        db.execute(
            select(
                LecturaBiometrica.tipo_metrica,
                LecturaBiometrica.inicio_utc,
                LecturaBiometrica.fin_utc,
                LecturaBiometrica.fuente_canal,
            ).where(
                LecturaBiometrica.id_clinica == clinica_id,
                LecturaBiometrica.id_paciente == paciente.id_paciente,
                LecturaBiometrica.tipo_metrica.in_(tipos_lote),
                LecturaBiometrica.inicio_utc >= min_inicio,
                LecturaBiometrica.inicio_utc <= max_inicio,
            )
        )
        .all()
    )

    claves_existentes = {
        (row[0], _ensure_utc(row[1]), _ensure_utc(row[2]), row[3])
        for row in existentes_db
    }

    nuevas: List[LecturaBiometrica] = []
    duplicadas = 0
    for item in payload.lecturas:
        inicio_u = _ensure_utc(item.inicio_utc)
        fin_u = _ensure_utc(item.fin_utc)
        clave = (item.tipo_metrica, inicio_u, fin_u, item.fuente_canal)
        if clave in claves_existentes:
            duplicadas += 1
            continue
        claves_existentes.add(clave)
        lectura = LecturaBiometrica(
            id_clinica=clinica_id,
            id_paciente=paciente.id_paciente,
            id_historia=historia.id_historia,
            id_dispositivo=disp.id_dispositivo,
            tipo_metrica=item.tipo_metrica,
            valor_numerico=float(item.valor_numerico),
            unidad=item.unidad,
            inicio_utc=inicio_u,
            fin_utc=fin_u,
            fuente_canal=item.fuente_canal,
            origen_paquete=item.origen_paquete,
        )
        db.add(lectura)
        nuevas.append(lectura)

    db.flush()

    alertas_nuevas = evaluar_alertas_biometricas(
        db,
        id_clinica=clinica_id,
        id_paciente=paciente.id_paciente,
        umbral=umbral,
        lecturas_nuevas=nuevas,
        ahora_utc=ahora,
    )

    if alertas_nuevas:
        notif_service = NotificacionService(db)
        medico_uid = None
        for alerta in alertas_nuevas:
            notif_pac = notif_service.emitir_notificacion(
                id_usuario=current_user.id_usuario,
                tipo="ALERTA_BIOMETRICA",
                titulo=alerta.titulo,
                mensaje=alerta.descripcion,
                id_clinica=clinica_id,
                canal_objetivo="MULTI",
                recurso_tipo="WEARABLE_ALERTA",
                recurso_id=str(alerta.id_alerta),
                enlace_accion="/mi-salud",
                idempotency_key=f"wearable-alerta-pac-{clinica_id}-{alerta.id_alerta}",
                payload_extra={
                    "id_paciente": paciente.id_paciente,
                    "tipo_alerta": alerta.tipo_alerta,
                    "severidad": alerta.severidad,
                    "valor_detectado": alerta.valor_detectado,
                },
            )
            alerta.id_notificacion = notif_pac.id_notificacion

            if alerta.severidad == "CRITICA":
                if medico_uid is None:
                    medico_uid = _buscar_medico_tratante_usuario_id(
                        db, paciente.id_paciente, clinica_id
                    )
                if medico_uid and medico_uid != current_user.id_usuario:
                    notif_service.emitir_notificacion(
                        id_usuario=medico_uid,
                        tipo="ALERTA_BIOMETRICA",
                        titulo=f"[{paciente.nombres} {paciente.apellidos}] {alerta.titulo}",
                        mensaje=alerta.descripcion,
                        id_clinica=clinica_id,
                        canal_objetivo="MULTI",
                        recurso_tipo="WEARABLE_ALERTA",
                        recurso_id=str(paciente.id_paciente),
                        enlace_accion=f"/admin/pacientes/{paciente.id_paciente}/hce",
                        idempotency_key=(
                            f"wearable-alerta-med-{clinica_id}-{alerta.id_alerta}-{medico_uid}"
                        ),
                        payload_extra={
                            "id_paciente": paciente.id_paciente,
                            "id_alerta": alerta.id_alerta,
                            "tipo_alerta": alerta.tipo_alerta,
                            "severidad": alerta.severidad,
                            "valor_detectado": alerta.valor_detectado,
                        },
                    )
        db.flush()

    db.commit()
    for alerta in alertas_nuevas:
        db.refresh(alerta)

    return WearableSyncResponse(
        insertadas=len(nuevas),
        duplicadas=duplicadas,
        total_recibidas=len(payload.lecturas),
        alertas_generadas=[AlertaBiometricaOut.model_validate(a) for a in alertas_nuevas],
        ultima_sincronizacion_utc=ahora,
    )


def _construir_resumen(
    db: Session, *, id_clinica: int, id_paciente: int, dias: int
) -> ResumenBiometricoOut:
    ahora = _ahora_utc()
    ventana_inicio = ahora - timedelta(days=dias)

    disp = _get_latest_vinculacion(db, id_clinica, id_paciente)
    umbral = _get_or_create_umbral(db, id_clinica, id_paciente)

    lecturas = (
        db.execute(
            select(LecturaBiometrica)
            .where(
                LecturaBiometrica.id_clinica == id_clinica,
                LecturaBiometrica.id_paciente == id_paciente,
                LecturaBiometrica.inicio_utc >= ventana_inicio,
            )
            .order_by(LecturaBiometrica.inicio_utc.asc())
        )
        .scalars()
        .all()
    )

    alertas = (
        db.execute(
            select(AlertaBiometrica)
            .where(
                AlertaBiometrica.id_clinica == id_clinica,
                AlertaBiometrica.id_paciente == id_paciente,
            )
            .order_by(desc(AlertaBiometrica.created_at), desc(AlertaBiometrica.id_alerta))
            .limit(10)
        )
        .scalars()
        .all()
    )
    alertas_activas_count = (
        db.execute(
            select(AlertaBiometrica)
            .where(
                AlertaBiometrica.id_clinica == id_clinica,
                AlertaBiometrica.id_paciente == id_paciente,
                AlertaBiometrica.estado == "ACTIVA",
            )
        )
        .scalars()
        .all()
    )

    fc_por_dia: Dict[str, List[float]] = defaultdict(list)
    fc_por_hora: Dict[str, List[float]] = defaultdict(list)
    sueno_duracion_dia: Dict[str, float] = defaultdict(float)
    sueno_etapas_dia: Dict[str, float] = defaultdict(float)
    pasos_dia: Dict[str, float] = defaultdict(float)
    dist_dia: Dict[str, float] = defaultdict(float)
    cal_dia: Dict[str, float] = defaultdict(float)
    fechas_set: set[str] = set()
    tz_local = timezone(timedelta(hours=-4))

    fc_todas: List[float] = []
    fc_ultima: Optional[float] = None
    fc_ultima_utc: Optional[datetime] = None

    for l in lecturas:
        fin_utc = _ensure_utc(l.fin_utc)
        hora_local = fin_utc.astimezone(tz_local)
        fecha_key = hora_local.date().isoformat()
        fechas_set.add(fecha_key)
        val = float(l.valor_numerico)
        if l.tipo_metrica == "HEART_RATE":
            fc_por_dia[fecha_key].append(val)
            hora_key = hora_local.strftime("%Y-%m-%dT%H:00")
            fc_por_hora[hora_key].append(val)
            fc_todas.append(val)
            fc_ultima = val
            fc_ultima_utc = fin_utc
        elif l.tipo_metrica == "SLEEP_DURATION":
            sueno_duracion_dia[fecha_key] += val
        elif l.tipo_metrica in _SLEEP_STAGE_TYPES:
            sueno_etapas_dia[fecha_key] += val
        elif l.tipo_metrica == "STEPS":
            pasos_dia[fecha_key] += val
        elif l.tipo_metrica == "DISTANCE_M":
            dist_dia[fecha_key] += val
        elif l.tipo_metrica == "ACTIVE_CALORIES":
            cal_dia[fecha_key] += val

    series: List[SerieDiariaBiometricaOut] = []
    sueno_valores_diarios: List[float] = []
    for fecha_key in sorted(fechas_set):
        fcs = fc_por_dia.get(fecha_key, [])
        sueno_val: Optional[float] = None
        if fecha_key in sueno_duracion_dia:
            sueno_val = round(sueno_duracion_dia[fecha_key], 1)
        elif fecha_key in sueno_etapas_dia:
            sueno_val = round(sueno_etapas_dia[fecha_key], 1)
        if sueno_val is not None:
            sueno_valores_diarios.append(sueno_val)

        series.append(
            SerieDiariaBiometricaOut(
                fecha=fecha_key,
                fc_promedio_lpm=round(sum(fcs) / len(fcs), 1) if fcs else None,
                fc_min_lpm=round(min(fcs), 1) if fcs else None,
                fc_max_lpm=round(max(fcs), 1) if fcs else None,
                sueno_minutos=sueno_val,
                pasos_total=round(pasos_dia[fecha_key], 1) if fecha_key in pasos_dia else None,
                distancia_m=round(dist_dia[fecha_key], 1) if fecha_key in dist_dia else None,
                calorias_activas=round(cal_dia[fecha_key], 1) if fecha_key in cal_dia else None,
            )
        )

    series_horarias_fc: List[SerieHorariaFcOut] = []
    for hora_key in sorted(fc_por_hora.keys())[-48:]:
        vals = fc_por_hora[hora_key]
        fecha_parte, hora_parte = hora_key.split("T")
        series_horarias_fc.append(
            SerieHorariaFcOut(
                hora_iso=hora_key,
                fecha=fecha_parte,
                hora=hora_parte,
                fc_promedio_lpm=round(sum(vals) / len(vals), 1),
                fc_min_lpm=round(min(vals), 1),
                fc_max_lpm=round(max(vals), 1),
                lecturas=len(vals),
            )
        )

    hoy_key = ahora.astimezone(tz_local).date().isoformat()
    pasos_vals = list(pasos_dia.values())

    return ResumenBiometricoOut(
        id_paciente=id_paciente,
        dias=dias,
        vinculacion=WearableVinculacionOut.model_validate(disp) if disp else None,
        umbrales=UmbralBiometricoOut.model_validate(umbral),
        fc_ultima_lpm=round(fc_ultima, 1) if fc_ultima is not None else None,
        fc_ultima_utc=fc_ultima_utc,
        fc_promedio_lpm=round(sum(fc_todas) / len(fc_todas), 1) if fc_todas else None,
        fc_min_lpm=round(min(fc_todas), 1) if fc_todas else None,
        fc_max_lpm=round(max(fc_todas), 1) if fc_todas else None,
        sueno_promedio_min=(
            round(sum(sueno_valores_diarios) / len(sueno_valores_diarios), 1)
            if sueno_valores_diarios
            else None
        ),
        sueno_ultima_noche_min=sueno_valores_diarios[-1] if sueno_valores_diarios else None,
        pasos_promedio_diario=(
            round(sum(pasos_vals) / len(pasos_vals), 1) if pasos_vals else None
        ),
        pasos_hoy=round(pasos_dia[hoy_key], 1) if hoy_key in pasos_dia else None,
        alertas_activas=len(alertas_activas_count),
        alertas_recientes=[AlertaBiometricaOut.model_validate(a) for a in alertas],
        series_diarias=series,
        series_horarias_fc=series_horarias_fc,
    )


def obtener_mi_resumen(
    db: Session, current_user: Usuario, tenant_id: Optional[int], dias: int = 7
) -> ResumenBiometricoOut:
    if dias not in (7, 30):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="El parámetro dias debe ser 7 o 30",
        )
    paciente, clinica_id = _resolve_patient_for_user(db, current_user, tenant_id)
    resumen = _construir_resumen(
        db, id_clinica=clinica_id, id_paciente=paciente.id_paciente, dias=dias
    )
    db.commit()
    return resumen


def obtener_resumen_paciente(
    db: Session,
    *,
    id_paciente: int,
    current_user: Usuario,
    tenant_id: Optional[int],
    dias: int = 7,
) -> ResumenBiometricoOut:
    if dias not in (7, 30):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="El parámetro dias debe ser 7 o 30",
        )
    clinica_id = _resolve_clinica_id(current_user, tenant_id)
    paciente = get_patient_by_id(db, id_paciente, tenant_id=clinica_id)
    if not paciente:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Paciente no encontrado en esta clínica",
        )
    resumen = _construir_resumen(
        db, id_clinica=clinica_id, id_paciente=paciente.id_paciente, dias=dias
    )
    db.commit()
    return resumen


def obtener_resumen_hce(
    db: Session, id_paciente: int, tenant_id: Optional[int] = None
) -> Optional[Dict[str, Any]]:
    """Resumen compacto 7d para HCE; retorna None si el paciente nunca vinculó ni sincronizó."""
    clinica_id = tenant_id
    if clinica_id is None:
        pac = db.get(Paciente, id_paciente)
        clinica_id = getattr(pac, "id_clinica", 1) or 1

    tiene_disp = _get_latest_vinculacion(db, clinica_id, id_paciente) is not None
    tiene_lectura = (
        db.execute(
            select(LecturaBiometrica.id_lectura)
            .where(
                LecturaBiometrica.id_clinica == clinica_id,
                LecturaBiometrica.id_paciente == id_paciente,
            )
            .limit(1)
        )
        .scalars()
        .first()
        is not None
    )
    if not tiene_disp and not tiene_lectura:
        return None

    return _construir_resumen(
        db, id_clinica=clinica_id, id_paciente=id_paciente, dias=7
    ).model_dump(mode="json")


def obtener_contexto_biometrico_48h(
    db: Session, id_paciente: int, tenant_id: Optional[int] = None
) -> Optional[Dict[str, Any]]:
    """Extrae indicadores biométricos de las últimas 48h para Triaje IA y reglas Manchester."""
    clinica_id = tenant_id
    if clinica_id is None:
        pac = db.get(Paciente, id_paciente)
        clinica_id = getattr(pac, "id_clinica", 1) or 1

    ahora = _ahora_utc()
    desde = ahora - timedelta(hours=48)

    lecturas = (
        db.execute(
            select(LecturaBiometrica)
            .where(
                LecturaBiometrica.id_clinica == clinica_id,
                LecturaBiometrica.id_paciente == id_paciente,
                LecturaBiometrica.fin_utc >= desde,
            )
            .order_by(LecturaBiometrica.fin_utc.asc())
        )
        .scalars()
        .all()
    )
    alertas_48h = (
        db.execute(
            select(AlertaBiometrica).where(
                AlertaBiometrica.id_clinica == clinica_id,
                AlertaBiometrica.id_paciente == id_paciente,
                AlertaBiometrica.estado == "ACTIVA",
                AlertaBiometrica.created_at >= desde,
            )
        )
        .scalars()
        .all()
    )

    if not lecturas and not alertas_48h:
        return None

    fcs = [float(l.valor_numerico) for l in lecturas if l.tipo_metrica == "HEART_RATE"]
    suenos_dur = defaultdict(float)
    suenos_etapas = defaultdict(float)
    pasos_total = 0.0

    for l in lecturas:
        fecha_key = _ensure_utc(l.fin_utc).date().isoformat()
        if l.tipo_metrica == "SLEEP_DURATION":
            suenos_dur[fecha_key] += float(l.valor_numerico)
        elif l.tipo_metrica in _SLEEP_STAGE_TYPES:
            suenos_etapas[fecha_key] += float(l.valor_numerico)
        elif l.tipo_metrica == "STEPS":
            pasos_total += float(l.valor_numerico)

    suenos_dias = [
        suenos_dur[f] if f in suenos_dur else suenos_etapas[f]
        for f in sorted(set(suenos_dur.keys()) | set(suenos_etapas.keys()))
    ]

    disp = _get_latest_vinculacion(db, clinica_id, id_paciente)
    ultima_sync = (
        _ensure_utc(disp.ultima_sincronizacion_utc).isoformat()
        if disp and disp.ultima_sincronizacion_utc
        else None
    )

    return {
        "fc_ultima_lpm": round(fcs[-1], 1) if fcs else None,
        "fc_min_lpm": round(min(fcs), 1) if fcs else None,
        "fc_max_lpm": round(max(fcs), 1) if fcs else None,
        "fc_promedio_lpm": round(sum(fcs) / len(fcs), 1) if fcs else None,
        "sueno_ultima_noche_min": round(suenos_dias[-1], 1) if suenos_dias else None,
        "sueno_promedio_min": (
            round(sum(suenos_dias) / len(suenos_dias), 1) if suenos_dias else None
        ),
        "pasos_48h": round(pasos_total, 1) if pasos_total > 0 else 0.0,
        "alertas_activas_48h": len(alertas_48h),
        "alertas_criticas_48h": sum(1 for a in alertas_48h if a.severidad == "CRITICA"),
        "total_lecturas": len(lecturas),
        "ultima_sincronizacion_utc": ultima_sync,
    }


def listar_mis_alertas(
    db: Session,
    *,
    current_user: Usuario,
    tenant_id: Optional[int],
    solo_activas: bool = False,
) -> List[AlertaBiometricaOut]:
    paciente, clinica_id = _resolve_patient_for_user(db, current_user, tenant_id)
    stmt = select(AlertaBiometrica).where(
        AlertaBiometrica.id_clinica == clinica_id,
        AlertaBiometrica.id_paciente == paciente.id_paciente,
    )
    if solo_activas:
        stmt = stmt.where(AlertaBiometrica.estado == "ACTIVA")
    stmt = stmt.order_by(desc(AlertaBiometrica.created_at), desc(AlertaBiometrica.id_alerta))
    filas = db.execute(stmt).scalars().all()
    return [AlertaBiometricaOut.model_validate(f) for f in filas]


def actualizar_estado_alerta(
    db: Session,
    *,
    id_alerta: int,
    payload: AlertaEstadoUpdateRequest,
    current_user: Usuario,
    tenant_id: Optional[int],
) -> AlertaBiometricaOut:
    clinica_id = _resolve_clinica_id(current_user, tenant_id)
    alerta = (
        db.execute(
            select(AlertaBiometrica).where(
                AlertaBiometrica.id_alerta == id_alerta,
                AlertaBiometrica.id_clinica == clinica_id,
            )
        )
        .scalars()
        .first()
    )
    if not alerta:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Alerta biométrica no encontrada",
        )

    # Si es paciente, solo puede actualizar sus propias alertas
    rol_val = getattr(current_user, "rol", "") or ""
    if not isinstance(rol_val, str):
        rol_val = getattr(rol_val, "nombre", "") or ""
    if rol_val.strip().upper() == "PACIENTE" or current_user.id_rol == 4:
        paciente = get_patient_by_user_id(
            db, current_user.id_usuario, tenant_id=clinica_id
        )
        if not paciente or paciente.id_paciente != alerta.id_paciente:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="No tienes permiso para modificar alertas de otro paciente",
            )

    alerta.estado = payload.estado
    alerta.revisada_por_usuario_id = current_user.id_usuario
    alerta.fecha_revision_utc = _ahora_utc()
    db.commit()
    db.refresh(alerta)
    return AlertaBiometricaOut.model_validate(alerta)


def actualizar_umbrales_paciente(
    db: Session,
    *,
    id_paciente: int,
    payload: UmbralBiometricoUpdateRequest,
    current_user: Usuario,
    tenant_id: Optional[int],
    ip_cliente: str = "0.0.0.0",
) -> UmbralBiometricoOut:
    clinica_id = _resolve_clinica_id(current_user, tenant_id)
    paciente = get_patient_by_id(db, id_paciente, tenant_id=clinica_id)
    if not paciente:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Paciente no encontrado en esta clínica",
        )

    umbral = _get_or_create_umbral(db, clinica_id, paciente.id_paciente)
    datos_anteriores = {
        "fc_min_lpm": umbral.fc_min_lpm,
        "fc_max_lpm": umbral.fc_max_lpm,
        "fc_critica_max_lpm": umbral.fc_critica_max_lpm,
        "sueno_min_minutos": umbral.sueno_min_minutos,
        "dias_sueno_bajo_consecutivos": umbral.dias_sueno_bajo_consecutivos,
        "pasos_meta_diaria": umbral.pasos_meta_diaria,
    }

    umbral.fc_min_lpm = payload.fc_min_lpm
    umbral.fc_max_lpm = payload.fc_max_lpm
    umbral.fc_critica_max_lpm = payload.fc_critica_max_lpm
    umbral.sueno_min_minutos = payload.sueno_min_minutos
    umbral.dias_sueno_bajo_consecutivos = payload.dias_sueno_bajo_consecutivos
    umbral.pasos_meta_diaria = payload.pasos_meta_diaria
    umbral.actualizado_por_usuario_id = current_user.id_usuario
    db.flush()

    registrar_auditoria(
        db,
        id_usuario=current_user.id_usuario,
        id_clinica=clinica_id,
        tabla_afectada="umbrales_biometricos_paciente",
        registro_id=umbral.id_umbral,
        accion="WEARABLE_UMBRAL_ACTUALIZAR",
        descripcion=f"Actualización de umbrales RPM para paciente {paciente.id_paciente}",
        datos_anteriores=datos_anteriores,
        datos_nuevos=payload.model_dump(),
        direccion_ip=ip_cliente,
    )

    db.commit()
    db.refresh(umbral)
    return UmbralBiometricoOut.model_validate(umbral)
