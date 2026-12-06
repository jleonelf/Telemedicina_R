"""Esquemas Pydantic v2 y validaciones fisiológicas para Wearables RPM."""

from __future__ import annotations

from datetime import datetime, timezone
from typing import List, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field, model_validator

TipoMetrica = Literal[
    "HEART_RATE",
    "SLEEP_DURATION",
    "SLEEP_DEEP",
    "SLEEP_LIGHT",
    "SLEEP_REM",
    "SLEEP_AWAKE",
    "STEPS",
    "DISTANCE_M",
    "ACTIVE_CALORIES",
]
FuenteCanal = Literal["HEALTH_CONNECT", "ZEPP_CSV", "MANUAL"]
EstadoDispositivo = Literal["ACTIVO", "DESCONECTADO"]
EstadoAlerta = Literal["ACTIVA", "RECONOCIDA", "RESUELTA"]

_RANGOS_FISIOLOGICOS = {
    "HEART_RATE": (20.0, 260.0),
    "SLEEP_DURATION": (0.0, 1440.0),
    "SLEEP_DEEP": (0.0, 1440.0),
    "SLEEP_LIGHT": (0.0, 1440.0),
    "SLEEP_REM": (0.0, 1440.0),
    "SLEEP_AWAKE": (0.0, 1440.0),
    "STEPS": (0.0, 200000.0),
    "DISTANCE_M": (0.0, 300000.0),
    "ACTIVE_CALORIES": (0.0, 20000.0),
}


def _normalizar_utc(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


class WearableVinculacionRequest(BaseModel):
    canal: FuenteCanal = "HEALTH_CONNECT"
    modelo_dispositivo: str = Field(
        default="Xiaomi Redmi Band 4", min_length=2, max_length=120
    )
    app_fuente_nombre: Optional[str] = Field(default=None, max_length=150)
    consentimiento_otorgado: bool = True
    estado: EstadoDispositivo = "ACTIVO"


class WearableVinculacionOut(BaseModel):
    id_dispositivo: int
    id_clinica: int
    id_paciente: int
    canal: str
    modelo_dispositivo: str
    app_fuente_nombre: Optional[str] = None
    consentimiento_otorgado: bool
    fecha_consentimiento: datetime
    estado: str
    ultima_sincronizacion_utc: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class LecturaBiometricaIn(BaseModel):
    tipo_metrica: TipoMetrica
    valor_numerico: float
    unidad: str = Field(..., min_length=1, max_length=40)
    inicio_utc: datetime
    fin_utc: datetime
    fuente_canal: FuenteCanal = "HEALTH_CONNECT"
    origen_paquete: Optional[str] = Field(default=None, max_length=150)

    @model_validator(mode="after")
    def validar_fisiologia_y_fechas(self):
        self.inicio_utc = _normalizar_utc(self.inicio_utc)
        self.fin_utc = _normalizar_utc(self.fin_utc)
        if self.fin_utc < self.inicio_utc:
            raise ValueError("fin_utc no puede ser anterior a inicio_utc")

        min_val, max_val = _RANGOS_FISIOLOGICOS[self.tipo_metrica]
        if self.valor_numerico < min_val or self.valor_numerico > max_val:
            raise ValueError(
                f"Valor fuera de rango fisiológico para {self.tipo_metrica} ({min_val}..{max_val})"
            )
        return self


class WearableSyncRequest(BaseModel):
    modelo_dispositivo: str = Field(
        default="Xiaomi Redmi Band 4", min_length=2, max_length=120
    )
    app_fuente_nombre: Optional[str] = Field(
        default="Zepp Life / Health Connect", max_length=150
    )
    canal: FuenteCanal = "HEALTH_CONNECT"
    lecturas: List[LecturaBiometricaIn] = Field(..., min_length=1, max_length=1000)


class AlertaBiometricaOut(BaseModel):
    id_alerta: int
    id_clinica: int
    id_paciente: int
    id_lectura: Optional[int] = None
    tipo_alerta: str
    severidad: str
    estado: str
    titulo: str
    descripcion: str
    valor_detectado: float
    umbral_referencia: float
    id_notificacion: Optional[int] = None
    revisada_por_usuario_id: Optional[int] = None
    fecha_revision_utc: Optional[datetime] = None
    created_at: datetime
    model_config = ConfigDict(from_attributes=True)


class WearableSyncResponse(BaseModel):
    insertadas: int
    duplicadas: int
    total_recibidas: int
    alertas_generadas: List[AlertaBiometricaOut] = Field(default_factory=list)
    ultima_sincronizacion_utc: datetime


class UmbralBiometricoOut(BaseModel):
    id_umbral: Optional[int] = None
    id_clinica: int
    id_paciente: int
    fc_min_lpm: float = 50.0
    fc_max_lpm: float = 105.0
    fc_critica_max_lpm: float = 130.0
    sueno_min_minutos: int = 240
    dias_sueno_bajo_consecutivos: int = 3
    pasos_meta_diaria: int = 6000
    actualizado_por_usuario_id: Optional[int] = None
    updated_at: Optional[datetime] = None
    model_config = ConfigDict(from_attributes=True)


class UmbralBiometricoUpdateRequest(BaseModel):
    fc_min_lpm: float = Field(default=50.0, ge=25.0, le=100.0)
    fc_max_lpm: float = Field(default=105.0, ge=60.0, le=200.0)
    fc_critica_max_lpm: float = Field(default=130.0, ge=80.0, le=240.0)
    sueno_min_minutos: int = Field(default=240, ge=60, le=720)
    dias_sueno_bajo_consecutivos: int = Field(default=3, ge=1, le=14)
    pasos_meta_diaria: int = Field(default=6000, ge=500, le=50000)

    @model_validator(mode="after")
    def validar_orden_umbrales(self):
        if not (self.fc_min_lpm < self.fc_max_lpm < self.fc_critica_max_lpm):
            raise ValueError(
                "Debe cumplirse fc_min_lpm < fc_max_lpm < fc_critica_max_lpm"
            )
        return self


class AlertaEstadoUpdateRequest(BaseModel):
    estado: Literal["RECONOCIDA", "RESUELTA"]


class SerieDiariaBiometricaOut(BaseModel):
    fecha: str
    fc_promedio_lpm: Optional[float] = None
    fc_min_lpm: Optional[float] = None
    fc_max_lpm: Optional[float] = None
    sueno_minutos: Optional[float] = None
    pasos_total: Optional[float] = None
    distancia_m: Optional[float] = None
    calorias_activas: Optional[float] = None


class SerieHorariaFcOut(BaseModel):
    hora_iso: str
    fecha: str
    hora: str
    fc_promedio_lpm: float
    fc_min_lpm: float
    fc_max_lpm: float
    lecturas: int


class ResumenBiometricoOut(BaseModel):
    id_paciente: int
    dias: int
    vinculacion: Optional[WearableVinculacionOut] = None
    umbrales: UmbralBiometricoOut
    fc_ultima_lpm: Optional[float] = None
    fc_ultima_utc: Optional[datetime] = None
    fc_promedio_lpm: Optional[float] = None
    fc_min_lpm: Optional[float] = None
    fc_max_lpm: Optional[float] = None
    sueno_promedio_min: Optional[float] = None
    sueno_ultima_noche_min: Optional[float] = None
    pasos_promedio_diario: Optional[float] = None
    pasos_hoy: Optional[float] = None
    alertas_activas: int = 0
    alertas_recientes: List[AlertaBiometricaOut] = Field(default_factory=list)
    series_diarias: List[SerieDiariaBiometricaOut] = Field(default_factory=list)
    series_horarias_fc: List[SerieHorariaFcOut] = Field(default_factory=list)
