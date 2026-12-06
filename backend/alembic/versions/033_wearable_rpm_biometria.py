"""Crea tablas de Monitoreo Remoto Preventivo (RPM) con Wearables."""

from alembic import op
import sqlalchemy as sa


revision = "wearable_rpm_033"
down_revision = "merge_heads_cu20_cu29_032"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "dispositivos_wearable_paciente",
        sa.Column(
            "id_dispositivo",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            autoincrement=True,
            nullable=False,
        ),
        sa.Column(
            "id_clinica",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column(
            "id_paciente",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column("canal", sa.String(length=30), nullable=False, server_default="HEALTH_CONNECT"),
        sa.Column(
            "modelo_dispositivo",
            sa.String(length=120),
            nullable=False,
            server_default="Xiaomi Redmi Band 4",
        ),
        sa.Column("app_fuente_nombre", sa.String(length=150), nullable=True),
        sa.Column(
            "consentimiento_otorgado",
            sa.Boolean(),
            nullable=False,
            server_default=sa.text("true"),
        ),
        sa.Column(
            "fecha_consentimiento",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column("estado", sa.String(length=20), nullable=False, server_default="ACTIVO"),
        sa.Column("ultima_sincronizacion_utc", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.ForeignKeyConstraint(["id_clinica"], ["clinicas.id_clinica"], ondelete="RESTRICT"),
        sa.ForeignKeyConstraint(["id_paciente"], ["pacientes.id_paciente"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id_dispositivo"),
    )
    op.create_index(
        "ix_dispositivos_wearable_paciente_id_dispositivo",
        "dispositivos_wearable_paciente",
        ["id_dispositivo"],
    )
    op.create_index(
        "ix_dispositivos_wearable_paciente_id_clinica",
        "dispositivos_wearable_paciente",
        ["id_clinica"],
    )
    op.create_index(
        "ix_dispositivos_wearable_paciente_id_paciente",
        "dispositivos_wearable_paciente",
        ["id_paciente"],
    )
    op.create_index(
        "ix_dispositivos_wearable_paciente_estado",
        "dispositivos_wearable_paciente",
        ["estado"],
    )
    op.create_index(
        "ix_wearable_disp_clinica_paciente",
        "dispositivos_wearable_paciente",
        ["id_clinica", "id_paciente"],
    )

    op.create_table(
        "lecturas_biometricas",
        sa.Column(
            "id_lectura",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            autoincrement=True,
            nullable=False,
        ),
        sa.Column(
            "id_clinica",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column(
            "id_paciente",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column(
            "id_historia",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=True,
        ),
        sa.Column(
            "id_dispositivo",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=True,
        ),
        sa.Column("tipo_metrica", sa.String(length=40), nullable=False),
        sa.Column("valor_numerico", sa.Float(), nullable=False),
        sa.Column("unidad", sa.String(length=40), nullable=False),
        sa.Column("inicio_utc", sa.DateTime(timezone=True), nullable=False),
        sa.Column("fin_utc", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "fuente_canal",
            sa.String(length=30),
            nullable=False,
            server_default="HEALTH_CONNECT",
        ),
        sa.Column("origen_paquete", sa.String(length=150), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.ForeignKeyConstraint(["id_clinica"], ["clinicas.id_clinica"], ondelete="RESTRICT"),
        sa.ForeignKeyConstraint(["id_paciente"], ["pacientes.id_paciente"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(
            ["id_historia"], ["historias_clinicas.id_historia"], ondelete="SET NULL"
        ),
        sa.ForeignKeyConstraint(
            ["id_dispositivo"],
            ["dispositivos_wearable_paciente.id_dispositivo"],
            ondelete="SET NULL",
        ),
        sa.PrimaryKeyConstraint("id_lectura"),
        sa.UniqueConstraint(
            "id_clinica",
            "id_paciente",
            "tipo_metrica",
            "inicio_utc",
            "fin_utc",
            "fuente_canal",
            name="uq_lectura_biometrica_idem",
        ),
    )
    op.create_index("ix_lecturas_biometricas_id_lectura", "lecturas_biometricas", ["id_lectura"])
    op.create_index("ix_lecturas_biometricas_id_clinica", "lecturas_biometricas", ["id_clinica"])
    op.create_index("ix_lecturas_biometricas_id_paciente", "lecturas_biometricas", ["id_paciente"])
    op.create_index("ix_lecturas_biometricas_id_historia", "lecturas_biometricas", ["id_historia"])
    op.create_index(
        "ix_lecturas_biometricas_id_dispositivo", "lecturas_biometricas", ["id_dispositivo"]
    )
    op.create_index(
        "ix_lecturas_biometricas_tipo_metrica", "lecturas_biometricas", ["tipo_metrica"]
    )
    op.create_index("ix_lecturas_biometricas_inicio_utc", "lecturas_biometricas", ["inicio_utc"])
    op.create_index(
        "ix_lectura_biometrica_consulta",
        "lecturas_biometricas",
        ["id_clinica", "id_paciente", "tipo_metrica", "inicio_utc"],
    )

    op.create_table(
        "umbrales_biometricos_paciente",
        sa.Column(
            "id_umbral",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            autoincrement=True,
            nullable=False,
        ),
        sa.Column(
            "id_clinica",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column(
            "id_paciente",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column("fc_min_lpm", sa.Float(), nullable=False, server_default="50.0"),
        sa.Column("fc_max_lpm", sa.Float(), nullable=False, server_default="105.0"),
        sa.Column("fc_critica_max_lpm", sa.Float(), nullable=False, server_default="130.0"),
        sa.Column("sueno_min_minutos", sa.Integer(), nullable=False, server_default="240"),
        sa.Column(
            "dias_sueno_bajo_consecutivos", sa.Integer(), nullable=False, server_default="3"
        ),
        sa.Column("pasos_meta_diaria", sa.Integer(), nullable=False, server_default="6000"),
        sa.Column(
            "actualizado_por_usuario_id",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=True,
        ),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.ForeignKeyConstraint(["id_clinica"], ["clinicas.id_clinica"], ondelete="RESTRICT"),
        sa.ForeignKeyConstraint(["id_paciente"], ["pacientes.id_paciente"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(
            ["actualizado_por_usuario_id"], ["usuarios.id_usuario"], ondelete="SET NULL"
        ),
        sa.PrimaryKeyConstraint("id_umbral"),
        sa.UniqueConstraint(
            "id_clinica",
            "id_paciente",
            name="uq_umbral_biometrico_clinica_paciente",
        ),
    )
    op.create_index(
        "ix_umbrales_biometricos_paciente_id_umbral",
        "umbrales_biometricos_paciente",
        ["id_umbral"],
    )
    op.create_index(
        "ix_umbrales_biometricos_paciente_id_clinica",
        "umbrales_biometricos_paciente",
        ["id_clinica"],
    )
    op.create_index(
        "ix_umbrales_biometricos_paciente_id_paciente",
        "umbrales_biometricos_paciente",
        ["id_paciente"],
    )

    op.create_table(
        "alertas_biometricas",
        sa.Column(
            "id_alerta",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            autoincrement=True,
            nullable=False,
        ),
        sa.Column(
            "id_clinica",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column(
            "id_paciente",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=False,
        ),
        sa.Column(
            "id_lectura",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=True,
        ),
        sa.Column("tipo_alerta", sa.String(length=40), nullable=False),
        sa.Column("severidad", sa.String(length=20), nullable=False),
        sa.Column("estado", sa.String(length=20), nullable=False, server_default="ACTIVA"),
        sa.Column("titulo", sa.String(length=180), nullable=False),
        sa.Column("descripcion", sa.Text(), nullable=False),
        sa.Column("valor_detectado", sa.Float(), nullable=False),
        sa.Column("umbral_referencia", sa.Float(), nullable=False),
        sa.Column(
            "id_notificacion",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=True,
        ),
        sa.Column(
            "revisada_por_usuario_id",
            sa.BigInteger().with_variant(sa.Integer(), "sqlite"),
            nullable=True,
        ),
        sa.Column("fecha_revision_utc", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.ForeignKeyConstraint(["id_clinica"], ["clinicas.id_clinica"], ondelete="RESTRICT"),
        sa.ForeignKeyConstraint(["id_paciente"], ["pacientes.id_paciente"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(
            ["id_lectura"], ["lecturas_biometricas.id_lectura"], ondelete="SET NULL"
        ),
        sa.ForeignKeyConstraint(
            ["id_notificacion"], ["notificaciones.id_notificacion"], ondelete="SET NULL"
        ),
        sa.ForeignKeyConstraint(
            ["revisada_por_usuario_id"], ["usuarios.id_usuario"], ondelete="SET NULL"
        ),
        sa.PrimaryKeyConstraint("id_alerta"),
    )
    op.create_index("ix_alertas_biometricas_id_alerta", "alertas_biometricas", ["id_alerta"])
    op.create_index("ix_alertas_biometricas_id_clinica", "alertas_biometricas", ["id_clinica"])
    op.create_index("ix_alertas_biometricas_id_paciente", "alertas_biometricas", ["id_paciente"])
    op.create_index("ix_alertas_biometricas_tipo_alerta", "alertas_biometricas", ["tipo_alerta"])
    op.create_index("ix_alertas_biometricas_severidad", "alertas_biometricas", ["severidad"])
    op.create_index("ix_alertas_biometricas_estado", "alertas_biometricas", ["estado"])
    op.create_index(
        "ix_alerta_biometrica_clinica_paciente_estado",
        "alertas_biometricas",
        ["id_clinica", "id_paciente", "estado"],
    )


def downgrade() -> None:
    op.drop_index("ix_alerta_biometrica_clinica_paciente_estado", table_name="alertas_biometricas")
    op.drop_index("ix_alertas_biometricas_estado", table_name="alertas_biometricas")
    op.drop_index("ix_alertas_biometricas_severidad", table_name="alertas_biometricas")
    op.drop_index("ix_alertas_biometricas_tipo_alerta", table_name="alertas_biometricas")
    op.drop_index("ix_alertas_biometricas_id_paciente", table_name="alertas_biometricas")
    op.drop_index("ix_alertas_biometricas_id_clinica", table_name="alertas_biometricas")
    op.drop_index("ix_alertas_biometricas_id_alerta", table_name="alertas_biometricas")
    op.drop_table("alertas_biometricas")

    op.drop_index(
        "ix_umbrales_biometricos_paciente_id_paciente",
        table_name="umbrales_biometricos_paciente",
    )
    op.drop_index(
        "ix_umbrales_biometricos_paciente_id_clinica",
        table_name="umbrales_biometricos_paciente",
    )
    op.drop_index(
        "ix_umbrales_biometricos_paciente_id_umbral",
        table_name="umbrales_biometricos_paciente",
    )
    op.drop_table("umbrales_biometricos_paciente")

    op.drop_index("ix_lectura_biometrica_consulta", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_inicio_utc", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_tipo_metrica", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_id_dispositivo", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_id_historia", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_id_paciente", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_id_clinica", table_name="lecturas_biometricas")
    op.drop_index("ix_lecturas_biometricas_id_lectura", table_name="lecturas_biometricas")
    op.drop_table("lecturas_biometricas")

    op.drop_index("ix_wearable_disp_clinica_paciente", table_name="dispositivos_wearable_paciente")
    op.drop_index(
        "ix_dispositivos_wearable_paciente_estado",
        table_name="dispositivos_wearable_paciente",
    )
    op.drop_index(
        "ix_dispositivos_wearable_paciente_id_paciente",
        table_name="dispositivos_wearable_paciente",
    )
    op.drop_index(
        "ix_dispositivos_wearable_paciente_id_clinica",
        table_name="dispositivos_wearable_paciente",
    )
    op.drop_index(
        "ix_dispositivos_wearable_paciente_id_dispositivo",
        table_name="dispositivos_wearable_paciente",
    )
    op.drop_table("dispositivos_wearable_paciente")
