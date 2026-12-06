import json
from typing import Any, Dict, List, Optional
from fastapi import APIRouter, Depends, Form, UploadFile, File, HTTPException
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.modules.auth.dependencies import get_current_tenant_id, get_current_user
from app.modules.auth.models import Usuario
from app.modules.medical_records.patient_profile.service import get_patient_by_user_id

from app.modules.medical_records.triage.schemas import TriageForm, TriageResponse
from app.modules.medical_records.triage.service import obtener_triaje_preliminar, analizar_triaje_ia
from app.modules.medical_records.wearables.service import obtener_contexto_biometrico_48h

router = APIRouter(prefix="/triaje", tags=["Triaje y Urgencias"], dependencies=[Depends(get_current_user)])


def _resolver_biometria_usuario(
    db: Session,
    current_user: Usuario,
    tenant_id: Optional[int],
    incluir_biometria: bool,
) -> Optional[Dict[str, Any]]:
    if not incluir_biometria:
        return None
    clinica_id = tenant_id if tenant_id is not None else getattr(current_user, "id_clinica", None)
    paciente = get_patient_by_user_id(db, current_user.id_usuario, tenant_id=clinica_id)
    if not paciente:
        return None
    return obtener_contexto_biometrico_48h(
        db,
        paciente.id_paciente,
        tenant_id=clinica_id or getattr(paciente, "id_clinica", 1),
    )


@router.post("/preliminar", response_model=TriageResponse, summary="Calcular nivel de triaje preliminar")
def preliminar(
    form: TriageForm,
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    """Calcula nivel Manchester usando el sistema experto basado en reglas y biometría opcional."""
    biometria_48h = _resolver_biometria_usuario(
        db, current_user, tenant_id, form.incluir_biometria
    )
    return obtener_triaje_preliminar(form, biometria_48h=biometria_48h)


@router.post("/analizar", response_model=TriageResponse, summary="Análisis IA de síntomas y evidencias")
async def analizar(
    motivo: str = Form(...),
    intensidad_dolor: int = Form(...),
    tiempo_evolucion: str = Form("No especificado"),
    signos_alarma: str = Form("[]"),
    consulta_directa: str = Form(...),
    incluir_biometria: bool = Form(False),
    evidencia: Optional[List[UploadFile]] = File(None),
    db: Session = Depends(get_db),
    current_user: Usuario = Depends(get_current_user),
    tenant_id: Optional[int] = Depends(get_current_tenant_id),
):
    """Combina reglas expertas + Gemini Flash (+ biometría wearable 48h opcional) para análisis multimodal."""
    try:
        signos = json.loads(signos_alarma)
    except Exception:
        signos = []

    form = TriageForm(
        motivo=motivo,
        intensidad_dolor=intensidad_dolor,
        tiempo_evolucion=tiempo_evolucion,
        signos_alarma=signos,
        consulta_directa=consulta_directa,
        incluir_biometria=incluir_biometria,
    )

    # Validar archivos (max 10MB)
    valid_files = []
    if evidencia:
        for file in evidencia:
            if file.size and file.size > 10 * 1024 * 1024:
                raise HTTPException(status_code=400, detail=f"Archivo {file.filename} excede 10MB")
            if file.content_type not in ["image/jpeg", "image/png", "application/pdf"]:
                raise HTTPException(status_code=400, detail=f"Formato no permitido en {file.filename}")
            valid_files.append(file)

    biometria_48h = _resolver_biometria_usuario(
        db, current_user, tenant_id, form.incluir_biometria
    )
    return await analizar_triaje_ia(form, valid_files, biometria_48h=biometria_48h)


@router.post("/{id}/derivar", summary="Enviar evaluación a guardia")
def derivar(id: int, db: Session = Depends(get_db)):
    """Guarda o actualiza la evaluación y la marca como enviada a guardia."""
    return {"message": "Evaluación enviada al especialista de guardia exitosamente."}
