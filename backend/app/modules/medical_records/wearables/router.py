"""Endpoints FastAPI para Monitoreo Remoto Preventivo (RPM) con Wearables."""

from __future__ import annotations

from typing import List, Optional

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.modules.auth.dependencies import get_current_tenant_id, require_roles
from app.modules.auth.models import Usuario
from app.modules.medical_records.wearables import service
from app.modules.medical_records.wearables.schemas import (
    AlertaBiometricaOut,
    AlertaEstadoUpdateRequest,
    ResumenBiometricoOut,
    UmbralBiometricoOut,
    UmbralBiometricoUpdateRequest,
    WearableSyncRequest,
    WearableSyncResponse,
    WearableVinculacionOut,
    WearableVinculacionRequest,
)

router = APIRouter(
    prefix="/api/v1/wearables",
    tags=["Wearables RPM"],
)


@router.get(
    "/mi-vinculacion",
    response_model=Optional[WearableVinculacionOut],
    summary="Consultar vinculación wearable del paciente",
)
def mi_vinculacion(
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["PACIENTE"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    return service.obtener_mi_vinculacion(db, current_user, tenant_id)


@router.post(
    "/vincular",
    response_model=WearableVinculacionOut,
    summary="Vincular o actualizar consentimiento de pulsera wearable",
)
def vincular(
    payload: WearableVinculacionRequest,
    req: Request,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["PACIENTE"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    ip_cliente = req.client.host if req.client else "0.0.0.0"
    return service.vincular_dispositivo(
        db,
        current_user=current_user,
        tenant_id=tenant_id,
        payload=payload,
        ip_cliente=ip_cliente,
    )


@router.post(
    "/sync",
    response_model=WearableSyncResponse,
    summary="Sincronizar lote idempotente de lecturas biométricas",
)
def sincronizar(
    payload: WearableSyncRequest,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["PACIENTE"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    return service.sincronizar_lecturas(
        db,
        current_user=current_user,
        tenant_id=tenant_id,
        payload=payload,
    )


@router.get(
    "/mi-resumen",
    response_model=ResumenBiometricoOut,
    summary="Obtener resumen biométrico (7 o 30 días) del paciente",
)
def mi_resumen(
    dias: int = Query(7),
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["PACIENTE"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    return service.obtener_mi_resumen(db, current_user, tenant_id, dias=dias)


@router.get(
    "/mis-alertas",
    response_model=List[AlertaBiometricaOut],
    summary="Listar alertas biométricas del paciente",
)
def mis_alertas(
    solo_activas: bool = Query(False),
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["PACIENTE"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    return service.listar_mis_alertas(
        db,
        current_user=current_user,
        tenant_id=tenant_id,
        solo_activas=solo_activas,
    )


@router.patch(
    "/alertas/{id_alerta}/estado",
    response_model=AlertaBiometricaOut,
    summary="Reconocer o resolver una alerta biométrica",
)
def actualizar_estado_alerta(
    id_alerta: int,
    payload: AlertaEstadoUpdateRequest,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["PACIENTE", "MEDICO", "ADMIN"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    return service.actualizar_estado_alerta(
        db,
        id_alerta=id_alerta,
        payload=payload,
        current_user=current_user,
        tenant_id=tenant_id,
    )


@router.get(
    "/pacientes/{id_paciente}/resumen",
    response_model=ResumenBiometricoOut,
    summary="Obtener resumen biométrico RPM de un paciente (Médico/Admin)",
)
def resumen_paciente(
    id_paciente: int,
    dias: int = Query(7),
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["MEDICO", "ADMIN"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    return service.obtener_resumen_paciente(
        db,
        id_paciente=id_paciente,
        current_user=current_user,
        tenant_id=tenant_id,
        dias=dias,
    )


@router.put(
    "/pacientes/{id_paciente}/umbrales",
    response_model=UmbralBiometricoOut,
    summary="Actualizar umbrales clínicos RPM de un paciente (Médico)",
)
def actualizar_umbrales(
    id_paciente: int,
    payload: UmbralBiometricoUpdateRequest,
    req: Request,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(require_roles(["MEDICO"])),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    ip_cliente = req.client.host if req.client else "0.0.0.0"
    return service.actualizar_umbrales_paciente(
        db,
        id_paciente=id_paciente,
        payload=payload,
        current_user=current_user,
        tenant_id=tenant_id,
        ip_cliente=ip_cliente,
    )
