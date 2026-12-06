"""Pruebas automatizadas Fase 1: Wearables RPM, Alertas CU20, HCE y Triaje 48h."""

from __future__ import annotations

import json
from datetime import date, datetime, timedelta, timezone
from types import SimpleNamespace

import pytest
from fastapi import FastAPI, Header
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event, select
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.database import Base, get_db
from app.modules.appointments.models import Cita, Medico
from app.modules.auth.dependencies import get_current_user
from app.modules.auth.models import Auditoria, Clinica, Rol, Usuario
from app.modules.communications.notificaciones.models import EventoOutbox, Notificacion
from app.modules.medical_records.hce.models import HistoriaClinica
from app.modules.medical_records.models import Paciente
from app.modules.medical_records.router import router as medical_records_router
from app.modules.medical_records.triage import service as triage_service
from app.modules.medical_records.wearables.models import (
    AlertaBiometrica,
    LecturaBiometrica,
)


@pytest.fixture
def env():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )

    @event.listens_for(engine, "connect")
    def _fk_on(conn, _):
        conn.execute("PRAGMA foreign_keys=ON")

    Base.metadata.create_all(engine)
    SessionLocal = sessionmaker(engine, expire_on_commit=False)
    db = SessionLocal()

    for cid, nombre in [(1, "Clinica Central"), (2, "Red Medica Norte")]:
        db.add(Clinica(id_clinica=cid, nombre=nombre, estado="ACTIVO"))
    db.flush()

    roles = [
        (1, 1, "ADMIN"),
        (2, 1, "MEDICO"),
        (4, 1, "PACIENTE"),
        (12, 2, "MEDICO"),
        (14, 2, "PACIENTE"),
    ]
    for rid, cid, rname in roles:
        db.add(Rol(id_rol=rid, id_clinica=cid, nombre=rname, estado="ACTIVO"))
    db.flush()

    users = [
        (10, 1, 4, "Mateo", "Paciente1", "pac1@test.local"),
        (11, 1, 2, "Roberto", "Medico1", "med1@test.local"),
        (12, 1, 1, "Admin", "Uno", "admin1@test.local"),
        (20, 2, 14, "Sofia", "Paciente2", "pac2@test.local"),
        (21, 2, 12, "Elena", "Medico2", "med2@test.local"),
    ]
    for uid, cid, rid, nom, ape, mail in users:
        db.add(
            Usuario(
                id_usuario=uid,
                id_clinica=cid,
                id_rol=rid,
                nombres=nom,
                apellidos=ape,
                correo=mail,
                password_hash="x",
                estado="activo",
            )
        )
    db.flush()

    p1 = Paciente(
        id_paciente=100,
        id_clinica=1,
        id_usuario=10,
        nombres="Mateo",
        apellidos="Paciente1",
        ci="8000001",
        complemento="",
        fecha_nacimiento=date(1992, 5, 14),
        genero="M",
        telefono="70000001",
        correo="pac1@test.local",
        estado="ACTIVO",
    )
    p2 = Paciente(
        id_paciente=200,
        id_clinica=2,
        id_usuario=20,
        nombres="Sofia",
        apellidos="Paciente2",
        ci="8000002",
        complemento="",
        fecha_nacimiento=date(1994, 3, 20),
        genero="F",
        telefono="70000002",
        correo="pac2@test.local",
        estado="ACTIVO",
    )
    db.add_all([p1, p2])
    db.flush()

    m1 = Medico(
        id_medico=300,
        id_usuario=11,
        id_clinica=1,
        matricula_profesional="MAT-101",
        estado="activo",
    )
    m2 = Medico(
        id_medico=301,
        id_usuario=21,
        id_clinica=2,
        matricula_profesional="MAT-202",
        estado="activo",
    )
    db.add_all([m1, m2])
    db.flush()

    db.add(
        Cita(
            id_cita=500,
            id_clinica=1,
            id_paciente=100,
            id_medico=300,
            fecha_cita=date.today(),
            hora_inicio="09:00",
            hora_fin="09:30",
            estado="CONFIRMADA",
            tipo_consulta="TELEMEDICINA",
        )
    )
    db.commit()

    app = FastAPI()
    app.include_router(medical_records_router)

    def _override_db():
        yield db

    def _override_user(x_test_actor: int = Header(10)):
        user = db.get(Usuario, x_test_actor)
        assert user is not None
        return user

    app.dependency_overrides[get_db] = _override_db
    app.dependency_overrides[get_current_user] = _override_user

    client = TestClient(app)
    yield db, client
    client.close()
    db.close()
    engine.dispose()


def _hdr(actor_id: int, tenant_id: int) -> dict[str, str]:
    return {"X-Test-Actor": str(actor_id), "X-Tenant-ID": str(tenant_id)}


def test_vinculacion_y_auditoria_cu21(env):
    db, client = env

    r0 = client.get("/api/v1/wearables/mi-vinculacion", headers=_hdr(10, 1))
    assert r0.status_code == 200
    assert r0.json() is None

    r1 = client.post(
        "/api/v1/wearables/vincular",
        headers=_hdr(10, 1),
        json={
            "canal": "HEALTH_CONNECT",
            "modelo_dispositivo": "Xiaomi Redmi Band 4",
            "app_fuente_nombre": "Zepp Life / Google Fit",
            "consentimiento_otorgado": True,
            "estado": "ACTIVO",
        },
    )
    assert r1.status_code == 200, r1.text
    body = r1.json()
    assert body["id_paciente"] == 100
    assert body["id_clinica"] == 1
    assert body["estado"] == "ACTIVO"

    r2 = client.get("/api/v1/wearables/mi-vinculacion", headers=_hdr(10, 1))
    assert r2.status_code == 200
    assert r2.json()["id_dispositivo"] == body["id_dispositivo"]

    aud = (
        db.execute(
            select(Auditoria).where(
                Auditoria.tabla_afectada == "dispositivos_wearable_paciente",
                Auditoria.accion == "WEARABLE_VINCULAR",
            )
        )
        .scalars()
        .first()
    )
    assert aud is not None
    assert aud.id_clinica == 1
    assert aud.id_usuario == 10


def test_sync_idempotente_hce_y_validacion_fisiologica(env):
    db, client = env
    ahora = datetime.now(timezone.utc)
    t1 = (ahora - timedelta(hours=2)).replace(microsecond=0)
    t2 = (ahora - timedelta(hours=1)).replace(microsecond=0)

    # Rechaza rango fisiológico inválido (FC = 400)
    bad = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 400.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": t1.isoformat(),
                    "fin_utc": t1.isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                }
            ]
        },
    )
    assert bad.status_code == 422

    payload = {
        "modelo_dispositivo": "Xiaomi Redmi Band 4",
        "app_fuente_nombre": "Zepp Life",
        "canal": "HEALTH_CONNECT",
        "lecturas": [
            {
                "tipo_metrica": "HEART_RATE",
                "valor_numerico": 76.0,
                "unidad": "BEATS_PER_MINUTE",
                "inicio_utc": t1.isoformat(),
                "fin_utc": t1.isoformat(),
                "fuente_canal": "HEALTH_CONNECT",
                "origen_paquete": "com.google.android.apps.fitness",
            },
            {
                "tipo_metrica": "STEPS",
                "valor_numerico": 4200.0,
                "unidad": "COUNT",
                "inicio_utc": t2.isoformat(),
                "fin_utc": t2.isoformat(),
                "fuente_canal": "HEALTH_CONNECT",
            },
        ],
    }

    r1 = client.post("/api/v1/wearables/sync", headers=_hdr(10, 1), json=payload)
    assert r1.status_code == 200, r1.text
    assert r1.json()["insertadas"] == 2
    assert r1.json()["duplicadas"] == 0

    # Segundo envío idéntico: 0 inserciones, 2 duplicadas
    r2 = client.post("/api/v1/wearables/sync", headers=_hdr(10, 1), json=payload)
    assert r2.status_code == 200, r2.text
    assert r2.json()["insertadas"] == 0
    assert r2.json()["duplicadas"] == 2

    lecturas_db = db.execute(select(LecturaBiometrica)).scalars().all()
    assert len(lecturas_db) == 2
    historia = db.execute(
        select(HistoriaClinica).where(HistoriaClinica.id_paciente == 100)
    ).scalars().first()
    assert historia is not None
    assert all(l.id_historia == historia.id_historia for l in lecturas_db)


def test_aislamiento_multitenant_y_umbrales_medico(env):
    db, client = env
    ahora = datetime.now(timezone.utc).replace(microsecond=0)

    # Paciente 1 (clinica 1) sincroniza
    r_sync = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 80.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": ahora.isoformat(),
                    "fin_utc": ahora.isoformat(),
                    "fuente_canal": "MANUAL",
                }
            ]
        },
    )
    assert r_sync.status_code == 200

    # Médico de clinica 2 (actor 21) NO puede consultar paciente 100 de clinica 1
    r_cross = client.get(
        "/api/v1/wearables/pacientes/100/resumen?dias=7",
        headers=_hdr(21, 2),
    )
    assert r_cross.status_code == 404

    # Médico de clinica 2 NO puede actualizar umbrales del paciente 100
    r_cross_put = client.put(
        "/api/v1/wearables/pacientes/100/umbrales",
        headers=_hdr(21, 2),
        json={
            "fc_min_lpm": 48,
            "fc_max_lpm": 110,
            "fc_critica_max_lpm": 135,
            "sueno_min_minutos": 270,
            "dias_sueno_bajo_consecutivos": 3,
            "pasos_meta_diaria": 7500,
        },
    )
    assert r_cross_put.status_code == 404

    # Paciente (actor 10) NO puede cambiar sus propios umbrales (403)
    r_pac_put = client.put(
        "/api/v1/wearables/pacientes/100/umbrales",
        headers=_hdr(10, 1),
        json={
            "fc_min_lpm": 48,
            "fc_max_lpm": 110,
            "fc_critica_max_lpm": 135,
            "sueno_min_minutos": 270,
            "dias_sueno_bajo_consecutivos": 3,
            "pasos_meta_diaria": 7500,
        },
    )
    assert r_pac_put.status_code == 403

    # Médico de clinica 1 (actor 11) SÍ puede actualizar umbrales y deja auditoría CU21
    r_med_put = client.put(
        "/api/v1/wearables/pacientes/100/umbrales",
        headers=_hdr(11, 1),
        json={
            "fc_min_lpm": 48,
            "fc_max_lpm": 110,
            "fc_critica_max_lpm": 135,
            "sueno_min_minutos": 270,
            "dias_sueno_bajo_consecutivos": 3,
            "pasos_meta_diaria": 7500,
        },
    )
    assert r_med_put.status_code == 200, r_med_put.text
    assert r_med_put.json()["fc_max_lpm"] == 110.0

    aud = (
        db.execute(
            select(Auditoria).where(
                Auditoria.tabla_afectada == "umbrales_biometricos_paciente",
                Auditoria.accion == "WEARABLE_UMBRAL_ACTUALIZAR",
            )
        )
        .scalars()
        .first()
    )
    assert aud is not None
    assert aud.id_usuario == 11


def test_motor_alertas_cooldown_escalamiento_cu20_bradicardia_y_sueno(env):
    db, client = env
    ahora = datetime.now(timezone.utc).replace(microsecond=0)

    # 1. Taquicardia ADVERTENCIA (118 lpm > 105)
    r_warn = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 118.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": (ahora - timedelta(minutes=30)).isoformat(),
                    "fin_utc": (ahora - timedelta(minutes=30)).isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                }
            ]
        },
    )
    assert r_warn.status_code == 200
    alertas_1 = r_warn.json()["alertas_generadas"]
    assert len(alertas_1) == 1
    assert alertas_1[0]["tipo_alerta"] == "TAQUICARDIA"
    assert alertas_1[0]["severidad"] == "ADVERTENCIA"

    # 2. Otra taquicardia ADVERTENCIA dentro de 6h -> bloqueada por cooldown
    r_warn_dup = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 120.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": (ahora - timedelta(minutes=20)).isoformat(),
                    "fin_utc": (ahora - timedelta(minutes=20)).isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                }
            ]
        },
    )
    assert r_warn_dup.status_code == 200
    assert len(r_warn_dup.json()["alertas_generadas"]) == 0

    # 3. Escalamiento inmediato a CRITICA (136 lpm >= 130) + outbox paciente y médico
    r_crit = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 136.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": (ahora - timedelta(minutes=10)).isoformat(),
                    "fin_utc": (ahora - timedelta(minutes=10)).isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                }
            ]
        },
    )
    assert r_crit.status_code == 200
    alertas_crit = r_crit.json()["alertas_generadas"]
    assert len(alertas_crit) == 1
    assert alertas_crit[0]["tipo_alerta"] == "TAQUICARDIA"
    assert alertas_crit[0]["severidad"] == "CRITICA"
    assert alertas_crit[0]["id_notificacion"] is not None

    notifs_med = (
        db.execute(
            select(Notificacion).where(
                Notificacion.id_usuario == 11,
                Notificacion.tipo == "ALERTA_BIOMETRICA",
            )
        )
        .scalars()
        .all()
    )
    assert len(notifs_med) == 1
    assert notifs_med[0].categoria == "SISTEMA"
    assert notifs_med[0].enlace_accion == "/admin/pacientes/100/hce"

    notifs_pac = (
        db.execute(
            select(Notificacion).where(
                Notificacion.id_usuario == 10,
                Notificacion.tipo == "ALERTA_BIOMETRICA",
            )
        )
        .scalars()
        .all()
    )
    assert len(notifs_pac) == 2
    assert all(n.enlace_accion == "/mi-salud" for n in notifs_pac)
    assert len(db.execute(select(EventoOutbox)).scalars().all()) == 3

    # 4. Bradicardia CRITICA (42 lpm < 50) + Déficit de sueño (3 noches < 240 min)
    sueno_lecturas = []
    for d in (3, 2, 1):
        fin_s = (ahora - timedelta(days=d)).replace(hour=6, minute=0, second=0)
        ini_s = fin_s - timedelta(minutes=210)
        sueno_lecturas.append(
            {
                "tipo_metrica": "SLEEP_DURATION",
                "valor_numerico": 210.0,
                "unidad": "MINUTE",
                "inicio_utc": ini_s.isoformat(),
                "fin_utc": fin_s.isoformat(),
                "fuente_canal": "ZEPP_CSV",
            }
        )
    r_brad_sueno = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "canal": "ZEPP_CSV",
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 42.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": (ahora - timedelta(minutes=5)).isoformat(),
                    "fin_utc": (ahora - timedelta(minutes=5)).isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                },
                *sueno_lecturas,
            ],
        },
    )
    assert r_brad_sueno.status_code == 200
    tipos_gen = {a["tipo_alerta"] for a in r_brad_sueno.json()["alertas_generadas"]}
    assert tipos_gen == {"BRADICARDIA", "DEFICIT_SUENO"}

    # 5. Actualizar estado de una alerta y verificar HCE
    alerta_id = alertas_crit[0]["id_alerta"]
    r_patch = client.patch(
        f"/api/v1/wearables/alertas/{alerta_id}/estado",
        headers=_hdr(11, 1),
        json={"estado": "RECONOCIDA"},
    )
    assert r_patch.status_code == 200
    assert r_patch.json()["estado"] == "RECONOCIDA"
    assert r_patch.json()["revisada_por_usuario_id"] == 11

    r_mis_alertas = client.get(
        "/api/v1/wearables/mis-alertas?solo_activas=true", headers=_hdr(10, 1)
    )
    assert r_mis_alertas.status_code == 200
    assert all(a["id_alerta"] != alerta_id for a in r_mis_alertas.json())

    r_hce = client.get("/api/v1/hce/pacientes/100", headers=_hdr(11, 1))
    assert r_hce.status_code == 200, r_hce.text
    resumen_hce = r_hce.json()["resumen_biometrico_wearable"]
    assert resumen_hce is not None
    assert resumen_hce["fc_max_lpm"] == 136.0
    assert resumen_hce["fc_min_lpm"] == 42.0
    assert resumen_hce["alertas_activas"] >= 2


def test_triaje_preliminar_y_ia_con_biometria_48h(env, monkeypatch):
    _, client = env
    ahora = datetime.now(timezone.utc).replace(microsecond=0)

    # Sincronizar FC 135 lpm en las últimas 48h
    r_sync = client.post(
        "/api/v1/wearables/sync",
        headers=_hdr(10, 1),
        json={
            "lecturas": [
                {
                    "tipo_metrica": "HEART_RATE",
                    "valor_numerico": 135.0,
                    "unidad": "BEATS_PER_MINUTE",
                    "inicio_utc": (ahora - timedelta(hours=1)).isoformat(),
                    "fin_utc": (ahora - timedelta(hours=1)).isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                },
                {
                    "tipo_metrica": "STEPS",
                    "valor_numerico": 1500.0,
                    "unidad": "COUNT",
                    "inicio_utc": (ahora - timedelta(hours=2)).isoformat(),
                    "fin_utc": (ahora - timedelta(hours=2)).isoformat(),
                    "fuente_canal": "HEALTH_CONNECT",
                },
            ]
        },
    )
    assert r_sync.status_code == 200

    # Sin biometría: síntomas leves -> nivel 5 Azul
    r_sin = client.post(
        "/api/v1/triaje/preliminar",
        headers=_hdr(10, 1),
        json={
            "motivo": "Otro motivo",
            "intensidad_dolor": 1,
            "tiempo_evolucion": "Más de 3 días",
            "signos_alarma": [],
            "consulta_directa": "Control general",
            "incluir_biometria": False,
        },
    )
    assert r_sin.status_code == 200
    assert r_sin.json()["nivel"] == 5
    assert r_sin.json()["biometria_usada"] is None

    # Con biometría 48h (FC=135): escala deterministamente a nivel 2 Naranja
    r_con = client.post(
        "/api/v1/triaje/preliminar",
        headers=_hdr(10, 1),
        json={
            "motivo": "Otro motivo",
            "intensidad_dolor": 1,
            "tiempo_evolucion": "Más de 3 días",
            "signos_alarma": [],
            "consulta_directa": "Control general",
            "incluir_biometria": True,
        },
    )
    assert r_con.status_code == 200
    assert r_con.json()["nivel"] == 2
    assert r_con.json()["color"] == "Naranja"
    assert r_con.json()["biometria_usada"]["fc_max_lpm"] == 135.0

    # Gemini mockeado devuelve nivel 5, pero regla min(nivel_ia, nivel_base) mantiene nivel 2
    captured_prompts = []

    class _FakeModels:
        def generate_content(self, *, model, contents, config):
            captured_prompts.append(contents[0])
            return SimpleNamespace(
                text=json.dumps(
                    {
                        "nivel": 5,
                        "posibles_causas": ["Taquicardia por estrés"],
                        "recomendaciones": ["Evaluación prioritaria"],
                        "motivo_clasificacion": "Prueba mock",
                    }
                )
            )

    monkeypatch.setattr(
        triage_service,
        "_get_gemini_client",
        lambda: SimpleNamespace(models=_FakeModels()),
    )

    r_ia = client.post(
        "/api/v1/triaje/analizar",
        headers=_hdr(10, 1),
        data={
            "motivo": "Otro motivo",
            "intensidad_dolor": "1",
            "tiempo_evolucion": "Más de 3 días",
            "signos_alarma": "[]",
            "consulta_directa": "Me siento agitado",
            "incluir_biometria": "true",
        },
    )
    assert r_ia.status_code == 200, r_ia.text
    data_ia = r_ia.json()
    assert data_ia["nivel"] == 2
    assert data_ia["color"] == "Naranja"
    assert data_ia["biometria_usada"]["fc_max_lpm"] == 135.0
    assert "135" in captured_prompts[0]
