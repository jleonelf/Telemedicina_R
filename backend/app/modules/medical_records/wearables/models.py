"""Modelos SQLAlchemy 2.0 para Monitoreo Remoto Preventivo (RPM) con Wearables."""

from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy import (
    BigInteger,
    Boolean,
    Column,
    DateTime,
    Float,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.orm import relationship

from app.core.database import Base

_ID = BigInteger().with_variant(Integer, "sqlite")


def _ahora_utc() -> datetime:
    return datetime.now(timezone.utc)


class DispositivoWearablePaciente(Base):
    """Vinculación y consentimiento de pulsera wearable por paciente y clínica."""

    __tablename__ = "dispositivos_wearable_paciente"
    __table_args__ = (
        Index(
            "ix_wearable_disp_clinica_paciente",
            "id_clinica",
            "id_paciente",
        ),
    )

    id_dispositivo = Column(_ID, primary_key=True, autoincrement=True, index=True)
    id_clinica = Column(
        _ID, ForeignKey("clinicas.id_clinica", ondelete="RESTRICT"), nullable=False, index=True
    )
    id_paciente = Column(
        _ID, ForeignKey("pacientes.id_paciente", ondelete="CASCADE"), nullable=False, index=True
    )
    canal = Column(String(30), nullable=False, default="HEALTH_CONNECT")
    modelo_dispositivo = Column(String(120), nullable=False, default="Xiaomi Redmi Band 4")
    app_fuente_nombre = Column(String(150), nullable=True)
    consentimiento_otorgado = Column(Boolean, nullable=False, default=True)
    fecha_consentimiento = Column(DateTime(timezone=True), nullable=False, default=_ahora_utc)
    estado = Column(String(20), nullable=False, default="ACTIVO", index=True)
    ultima_sincronizacion_utc = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(
        DateTime(timezone=True), server_default=func.now(), default=_ahora_utc, nullable=False
    )
    updated_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
        default=_ahora_utc,
        onupdate=_ahora_utc,
        nullable=False,
    )

    paciente = relationship("Paciente", backref="dispositivos_wearable")


class LecturaBiometrica(Base):
    """Series temporales biométricas idempotentes vinculadas al paciente y su HCE."""

    __tablename__ = "lecturas_biometricas"
    __table_args__ = (
        UniqueConstraint(
            "id_clinica",
            "id_paciente",
            "tipo_metrica",
            "inicio_utc",
            "fin_utc",
            "fuente_canal",
            name="uq_lectura_biometrica_idem",
        ),
        Index(
            "ix_lectura_biometrica_consulta",
            "id_clinica",
            "id_paciente",
            "tipo_metrica",
            "inicio_utc",
        ),
    )

    id_lectura = Column(_ID, primary_key=True, autoincrement=True, index=True)
    id_clinica = Column(
        _ID, ForeignKey("clinicas.id_clinica", ondelete="RESTRICT"), nullable=False, index=True
    )
    id_paciente = Column(
        _ID, ForeignKey("pacientes.id_paciente", ondelete="CASCADE"), nullable=False, index=True
    )
    id_historia = Column(
        _ID,
        ForeignKey("historias_clinicas.id_historia", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    id_dispositivo = Column(
        _ID,
        ForeignKey("dispositivos_wearable_paciente.id_dispositivo", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    tipo_metrica = Column(String(40), nullable=False, index=True)
    valor_numerico = Column(Float, nullable=False)
    unidad = Column(String(40), nullable=False)
    inicio_utc = Column(DateTime(timezone=True), nullable=False, index=True)
    fin_utc = Column(DateTime(timezone=True), nullable=False)
    fuente_canal = Column(String(30), nullable=False, default="HEALTH_CONNECT")
    origen_paquete = Column(String(150), nullable=True)
    created_at = Column(
        DateTime(timezone=True), server_default=func.now(), default=_ahora_utc, nullable=False
    )


class UmbralBiometricoPaciente(Base):
    """Umbrales clínicos configurables por médico para disparar alertas RPM."""

    __tablename__ = "umbrales_biometricos_paciente"
    __table_args__ = (
        UniqueConstraint(
            "id_clinica",
            "id_paciente",
            name="uq_umbral_biometrico_clinica_paciente",
        ),
    )

    id_umbral = Column(_ID, primary_key=True, autoincrement=True, index=True)
    id_clinica = Column(
        _ID, ForeignKey("clinicas.id_clinica", ondelete="RESTRICT"), nullable=False, index=True
    )
    id_paciente = Column(
        _ID, ForeignKey("pacientes.id_paciente", ondelete="CASCADE"), nullable=False, index=True
    )
    fc_min_lpm = Column(Float, nullable=False, default=50.0)
    fc_max_lpm = Column(Float, nullable=False, default=105.0)
    fc_critica_max_lpm = Column(Float, nullable=False, default=130.0)
    sueno_min_minutos = Column(Integer, nullable=False, default=240)
    dias_sueno_bajo_consecutivos = Column(Integer, nullable=False, default=3)
    pasos_meta_diaria = Column(Integer, nullable=False, default=6000)
    actualizado_por_usuario_id = Column(
        _ID, ForeignKey("usuarios.id_usuario", ondelete="SET NULL"), nullable=True
    )
    created_at = Column(
        DateTime(timezone=True), server_default=func.now(), default=_ahora_utc, nullable=False
    )
    updated_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
        default=_ahora_utc,
        onupdate=_ahora_utc,
        nullable=False,
    )


class AlertaBiometrica(Base):
    """Alertas clínicas generadas por el motor determinista RPM."""

    __tablename__ = "alertas_biometricas"
    __table_args__ = (
        Index(
            "ix_alerta_biometrica_clinica_paciente_estado",
            "id_clinica",
            "id_paciente",
            "estado",
        ),
    )

    id_alerta = Column(_ID, primary_key=True, autoincrement=True, index=True)
    id_clinica = Column(
        _ID, ForeignKey("clinicas.id_clinica", ondelete="RESTRICT"), nullable=False, index=True
    )
    id_paciente = Column(
        _ID, ForeignKey("pacientes.id_paciente", ondelete="CASCADE"), nullable=False, index=True
    )
    id_lectura = Column(
        _ID, ForeignKey("lecturas_biometricas.id_lectura", ondelete="SET NULL"), nullable=True
    )
    tipo_alerta = Column(String(40), nullable=False, index=True)
    severidad = Column(String(20), nullable=False, index=True)
    estado = Column(String(20), nullable=False, default="ACTIVA", index=True)
    titulo = Column(String(180), nullable=False)
    descripcion = Column(Text, nullable=False)
    valor_detectado = Column(Float, nullable=False)
    umbral_referencia = Column(Float, nullable=False)
    id_notificacion = Column(
        _ID, ForeignKey("notificaciones.id_notificacion", ondelete="SET NULL"), nullable=True
    )
    revisada_por_usuario_id = Column(
        _ID, ForeignKey("usuarios.id_usuario", ondelete="SET NULL"), nullable=True
    )
    fecha_revision_utc = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(
        DateTime(timezone=True), server_default=func.now(), default=_ahora_utc, nullable=False
    )


__all__ = [
    "DispositivoWearablePaciente",
    "LecturaBiometrica",
    "UmbralBiometricoPaciente",
    "AlertaBiometrica",
]
