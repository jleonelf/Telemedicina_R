import asyncio
import os
import json
from pathlib import Path
from typing import Any, Dict, Optional
from fastapi import UploadFile, HTTPException
from google import genai
from google.genai import types

from app.core.config import settings
from app.modules.medical_records.triage.schemas import TriageForm, TriageResponse
from app.modules.medical_records.triage.reglas_triaje import calcular_nivel_manchester, COLORES, DESCRIPCIONES, TIEMPOS_ATENCION

from dotenv import load_dotenv

def _get_gemini_client():
    api_key = settings.GEMINI_API_KEY.get_secret_value().strip() or os.getenv("GEMINI_API_KEY", "").strip()
    if not api_key:
        load_dotenv(Path(__file__).resolve().parents[4] / ".env", override=False)
        api_key = os.getenv("GEMINI_API_KEY", "").strip()
    if not api_key:
        raise HTTPException(status_code=500, detail="GEMINI_API_KEY no configurada")
    return genai.Client(
        api_key=api_key,
        http_options=types.HttpOptions(timeout=15000),
    )

def build_gemini_prompt(
    form: TriageForm,
    nivel_reglas: int,
    biometria_48h: Optional[Dict[str, Any]] = None,
) -> str:
    bloque_biometria = ""
    if biometria_48h:
        bloque_biometria = f"""
Datos biométricos recientes de la pulsera wearable del paciente (últimas 48 horas):
- Frecuencia cardíaca (lpm): última={biometria_48h.get('fc_ultima_lpm')}, mín={biometria_48h.get('fc_min_lpm')}, máx={biometria_48h.get('fc_max_lpm')}, promedio={biometria_48h.get('fc_promedio_lpm')}
- Sueño (minutos): última noche={biometria_48h.get('sueno_ultima_noche_min')}, promedio={biometria_48h.get('sueno_promedio_min')}
- Pasos totales (48h): {biometria_48h.get('pasos_48h')}
- Alertas biométricas activas (48h): {biometria_48h.get('alertas_activas_48h')} (críticas: {biometria_48h.get('alertas_criticas_48h')})
"""

    return f"""Eres un asistente de triaje de un consultorio virtual. Solo atiendes consultas de salud; si preguntan otra cosa, indica que no puedes ayudar. No das diagnósticos definitivos: das posibles causas, justificas la prioridad y recomiendas atención médica. Responde en español y solo en JSON con el esquema indicado.
    
Paciente presenta:
- Motivo: {form.motivo}
- Intensidad de dolor: {form.intensidad_dolor}/10
- Tiempo de evolución: {form.tiempo_evolucion}
- Signos de alarma: {', '.join(form.signos_alarma) if form.signos_alarma else 'Ninguno'}
- Descripción: {form.consulta_directa}
{bloque_biometria}
El sistema experto calculó un nivel base de {nivel_reglas}. 
REGLA CLAVE: Puedes SUBIR la urgencia (es decir, reducir el nivel a 1, 2 etc. si ves signos ocultos) pero NUNCA bajarlo (es decir, si el experto dijo 2, no puedes devolver 3).

Devuelve estrictamente un JSON con:
- nivel (int: 1-5, donde 1 es más grave)
- posibles_causas (list of strings: incluye una breve y clara explicación comprensible para un paciente sobre por qué sospechas esto. Ej: "Gastroenteritis: una posible infección estomacal")
- recomendaciones (list of strings: en lenguaje sencillo)
- motivo_clasificacion (string: explicación en lenguaje amigable y sin jerga médica de por qué asignaste ese nivel)
"""

async def analizar_triaje_ia(
    form: TriageForm,
    files: list[UploadFile] = None,
    biometria_48h: Optional[Dict[str, Any]] = None,
) -> TriageResponse:
    nivel_base = calcular_nivel_manchester(
        form.motivo,
        form.intensidad_dolor,
        form.tiempo_evolucion,
        form.signos_alarma,
        biometria_48h=biometria_48h,
    )
    
    client = _get_gemini_client()
    
    contents = [build_gemini_prompt(form, nivel_base, biometria_48h=biometria_48h)]
    
    # Process files
    # Note: For production we would upload them via client.files.upload() or send base64 depending on API preference.
    # The new SDK `google-genai` can accept types.Part.from_bytes.
    if files:
        for file in files:
            file_bytes = await file.read()
            mime_type = file.content_type
            contents.append(
                types.Part.from_bytes(
                    data=file_bytes,
                    mime_type=mime_type,
                )
            )

    def _generar(model_name: str):
        return client.models.generate_content(
            model=model_name,
            contents=contents,
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
            ),
        )

    try:
        response = await asyncio.wait_for(
            asyncio.to_thread(_generar, settings.GEMINI_MODEL),
            timeout=16.0,
        )
    except Exception as e_main:
        print(f"{settings.GEMINI_MODEL} failed ({e_main}), falling back to {settings.GEMINI_FALLBACK_MODEL}...")
        try:
            response = await asyncio.wait_for(
                asyncio.to_thread(_generar, settings.GEMINI_FALLBACK_MODEL),
                timeout=16.0,
            )
        except Exception as e_fallback:
            raise HTTPException(status_code=503, detail=f"Error en IA: {str(e_fallback)}")
        
    try:
        ia_data = json.loads(response.text)
        nivel_ia = int(ia_data.get("nivel", nivel_base))
        
        # Enforce Rule: never lower urgency
        # Urgency is higher when number is lower (1 > 2)
        nivel_final = min(nivel_ia, nivel_base) 
        
        return TriageResponse(
            nivel=nivel_final,
            color=COLORES.get(nivel_final, "Azul"),
            descripcion_nivel=DESCRIPCIONES.get(nivel_final, "No urgente"),
            tiempo_atencion_max_min=TIEMPOS_ATENCION.get(nivel_final, 240),
            posibles_causas=ia_data.get("posibles_causas", []),
            recomendaciones=ia_data.get("recomendaciones", []),
            motivo_clasificacion=ia_data.get("motivo_clasificacion", "Clasificado por sistema experto"),
            biometria_usada=biometria_48h,
        )
    except Exception as e:
        # Fallback to rules if JSON parsing fails
        return obtener_triaje_preliminar(form, biometria_48h=biometria_48h)

def obtener_triaje_preliminar(
    form: TriageForm,
    biometria_48h: Optional[Dict[str, Any]] = None,
) -> TriageResponse:
    nivel = calcular_nivel_manchester(
        form.motivo,
        form.intensidad_dolor,
        form.tiempo_evolucion,
        form.signos_alarma,
        biometria_48h=biometria_48h,
    )
    return TriageResponse(
        nivel=nivel,
        color=COLORES.get(nivel, "Azul"),
        descripcion_nivel=DESCRIPCIONES.get(nivel, "No urgente"),
        tiempo_atencion_max_min=TIEMPOS_ATENCION.get(nivel, 240),
        posibles_causas=["Pendiente análisis detallado"],
        recomendaciones=["Complete el formulario y adjunte evidencias para un análisis con IA"],
        motivo_clasificacion="Evaluación preliminar por sistema experto",
        biometria_usada=biometria_48h,
    )


