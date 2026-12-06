class WearableVinculacion {
  final int idDispositivo;
  final int idClinica;
  final int idPaciente;
  final String canal;
  final String modeloDispositivo;
  final String? appFuenteNombre;
  final bool consentimientoOtorgado;
  final DateTime fechaConsentimiento;
  final String estado;
  final DateTime? ultimaSincronizacionUtc;

  WearableVinculacion({
    required this.idDispositivo,
    required this.idClinica,
    required this.idPaciente,
    required this.canal,
    required this.modeloDispositivo,
    this.appFuenteNombre,
    required this.consentimientoOtorgado,
    required this.fechaConsentimiento,
    required this.estado,
    this.ultimaSincronizacionUtc,
  });

  factory WearableVinculacion.fromJson(Map<String, dynamic> json) {
    return WearableVinculacion(
      idDispositivo: (json['id_dispositivo'] as num).toInt(),
      idClinica: (json['id_clinica'] as num).toInt(),
      idPaciente: (json['id_paciente'] as num).toInt(),
      canal: json['canal']?.toString() ?? 'HEALTH_CONNECT',
      modeloDispositivo:
          json['modelo_dispositivo']?.toString() ?? 'Xiaomi Redmi Band 4',
      appFuenteNombre: json['app_fuente_nombre']?.toString(),
      consentimientoOtorgado: json['consentimiento_otorgado'] == true,
      fechaConsentimiento: DateTime.parse(
        json['fecha_consentimiento'].toString(),
      ),
      estado: json['estado']?.toString() ?? 'ACTIVO',
      ultimaSincronizacionUtc: json['ultima_sincronizacion_utc'] != null
          ? DateTime.tryParse(json['ultima_sincronizacion_utc'].toString())
          : null,
    );
  }
}

class LecturaBiometricaDraft {
  final String tipoMetrica;
  final double valorNumerico;
  final String unidad;
  final DateTime inicioUtc;
  final DateTime finUtc;
  final String fuenteCanal;
  final String? origenPaquete;

  LecturaBiometricaDraft({
    required this.tipoMetrica,
    required this.valorNumerico,
    required this.unidad,
    required this.inicioUtc,
    required this.finUtc,
    required this.fuenteCanal,
    this.origenPaquete,
  });

  Map<String, dynamic> toJson() => {
    'tipo_metrica': tipoMetrica,
    'valor_numerico': valorNumerico,
    'unidad': unidad,
    'inicio_utc': inicioUtc.toUtc().toIso8601String(),
    'fin_utc': finUtc.toUtc().toIso8601String(),
    'fuente_canal': fuenteCanal,
    if (origenPaquete != null && origenPaquete!.isNotEmpty)
      'origen_paquete': origenPaquete,
  };
}

class UmbralBiometrico {
  final double fcMinLpm;
  final double fcMaxLpm;
  final double fcCriticaMaxLpm;
  final int suenoMinMinutos;
  final int diasSuenoBajoConsecutivos;
  final int pasosMetaDiaria;

  UmbralBiometrico({
    this.fcMinLpm = 50.0,
    this.fcMaxLpm = 105.0,
    this.fcCriticaMaxLpm = 130.0,
    this.suenoMinMinutos = 240,
    this.diasSuenoBajoConsecutivos = 3,
    this.pasosMetaDiaria = 6000,
  });

  factory UmbralBiometrico.fromJson(Map<String, dynamic> json) {
    return UmbralBiometrico(
      fcMinLpm: (json['fc_min_lpm'] as num?)?.toDouble() ?? 50.0,
      fcMaxLpm: (json['fc_max_lpm'] as num?)?.toDouble() ?? 105.0,
      fcCriticaMaxLpm:
          (json['fc_critica_max_lpm'] as num?)?.toDouble() ?? 130.0,
      suenoMinMinutos: (json['sueno_min_minutos'] as num?)?.toInt() ?? 240,
      diasSuenoBajoConsecutivos:
          (json['dias_sueno_bajo_consecutivos'] as num?)?.toInt() ?? 3,
      pasosMetaDiaria: (json['pasos_meta_diaria'] as num?)?.toInt() ?? 6000,
    );
  }
}

class AlertaBiometrica {
  final int idAlerta;
  final String tipoAlerta;
  final String severidad;
  final String estado;
  final String titulo;
  final String descripcion;
  final double valorDetectado;
  final double umbralReferencia;
  final DateTime createdAt;

  AlertaBiometrica({
    required this.idAlerta,
    required this.tipoAlerta,
    required this.severidad,
    required this.estado,
    required this.titulo,
    required this.descripcion,
    required this.valorDetectado,
    required this.umbralReferencia,
    required this.createdAt,
  });

  factory AlertaBiometrica.fromJson(Map<String, dynamic> json) {
    return AlertaBiometrica(
      idAlerta: (json['id_alerta'] as num).toInt(),
      tipoAlerta: json['tipo_alerta']?.toString() ?? '',
      severidad: json['severidad']?.toString() ?? 'ADVERTENCIA',
      estado: json['estado']?.toString() ?? 'ACTIVA',
      titulo: json['titulo']?.toString() ?? '',
      descripcion: json['descripcion']?.toString() ?? '',
      valorDetectado: (json['valor_detectado'] as num).toDouble(),
      umbralReferencia: (json['umbral_referencia'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'].toString()),
    );
  }
}

class SerieDiariaBiometrica {
  final String fecha;
  final double? fcPromedioLpm;
  final double? fcMinLpm;
  final double? fcMaxLpm;
  final double? suenoMinutos;
  final double? pasosTotal;
  final double? distanciaM;
  final double? caloriasActivas;

  SerieDiariaBiometrica({
    required this.fecha,
    this.fcPromedioLpm,
    this.fcMinLpm,
    this.fcMaxLpm,
    this.suenoMinutos,
    this.pasosTotal,
    this.distanciaM,
    this.caloriasActivas,
  });

  factory SerieDiariaBiometrica.fromJson(Map<String, dynamic> json) {
    return SerieDiariaBiometrica(
      fecha: json['fecha']?.toString() ?? '',
      fcPromedioLpm: (json['fc_promedio_lpm'] as num?)?.toDouble(),
      fcMinLpm: (json['fc_min_lpm'] as num?)?.toDouble(),
      fcMaxLpm: (json['fc_max_lpm'] as num?)?.toDouble(),
      suenoMinutos: (json['sueno_minutos'] as num?)?.toDouble(),
      pasosTotal: (json['pasos_total'] as num?)?.toDouble(),
      distanciaM: (json['distancia_m'] as num?)?.toDouble(),
      caloriasActivas: (json['calorias_activas'] as num?)?.toDouble(),
    );
  }
}

class SerieHorariaFc {
  final String horaIso;
  final String fecha;
  final String hora;
  final double fcPromedioLpm;
  final double fcMinLpm;
  final double fcMaxLpm;
  final int lecturas;

  SerieHorariaFc({
    required this.horaIso,
    required this.fecha,
    required this.hora,
    required this.fcPromedioLpm,
    required this.fcMinLpm,
    required this.fcMaxLpm,
    required this.lecturas,
  });

  factory SerieHorariaFc.fromJson(Map<String, dynamic> json) {
    return SerieHorariaFc(
      horaIso: json['hora_iso']?.toString() ?? '',
      fecha: json['fecha']?.toString() ?? '',
      hora: json['hora']?.toString() ?? '',
      fcPromedioLpm: (json['fc_promedio_lpm'] as num?)?.toDouble() ?? 0.0,
      fcMinLpm: (json['fc_min_lpm'] as num?)?.toDouble() ?? 0.0,
      fcMaxLpm: (json['fc_max_lpm'] as num?)?.toDouble() ?? 0.0,
      lecturas: (json['lecturas'] as num?)?.toInt() ?? 1,
    );
  }
}

class ResumenBiometrico {
  final int idPaciente;
  final int dias;
  final WearableVinculacion? vinculacion;
  final UmbralBiometrico umbrales;
  final double? fcUltimaLpm;
  final DateTime? fcUltimaUtc;
  final double? fcPromedioLpm;
  final double? fcMinLpm;
  final double? fcMaxLpm;
  final double? suenoPromedioMin;
  final double? suenoUltimaNocheMin;
  final double? pasosPromedioDiario;
  final double? pasosHoy;
  final int alertasActivas;
  final List<AlertaBiometrica> alertasRecientes;
  final List<SerieDiariaBiometrica> seriesDiarias;
  final List<SerieHorariaFc> seriesHorariasFc;

  ResumenBiometrico({
    required this.idPaciente,
    required this.dias,
    this.vinculacion,
    required this.umbrales,
    this.fcUltimaLpm,
    this.fcUltimaUtc,
    this.fcPromedioLpm,
    this.fcMinLpm,
    this.fcMaxLpm,
    this.suenoPromedioMin,
    this.suenoUltimaNocheMin,
    this.pasosPromedioDiario,
    this.pasosHoy,
    required this.alertasActivas,
    required this.alertasRecientes,
    required this.seriesDiarias,
    this.seriesHorariasFc = const [],
  });

  factory ResumenBiometrico.fromJson(Map<String, dynamic> json) {
    return ResumenBiometrico(
      idPaciente: (json['id_paciente'] as num).toInt(),
      dias: (json['dias'] as num).toInt(),
      vinculacion: json['vinculacion'] is Map<String, dynamic>
          ? WearableVinculacion.fromJson(
              json['vinculacion'] as Map<String, dynamic>,
            )
          : null,
      umbrales: json['umbrales'] is Map<String, dynamic>
          ? UmbralBiometrico.fromJson(json['umbrales'] as Map<String, dynamic>)
          : UmbralBiometrico(),
      fcUltimaLpm: (json['fc_ultima_lpm'] as num?)?.toDouble(),
      fcUltimaUtc: json['fc_ultima_utc'] != null
          ? DateTime.tryParse(json['fc_ultima_utc'].toString())
          : null,
      fcPromedioLpm: (json['fc_promedio_lpm'] as num?)?.toDouble(),
      fcMinLpm: (json['fc_min_lpm'] as num?)?.toDouble(),
      fcMaxLpm: (json['fc_max_lpm'] as num?)?.toDouble(),
      suenoPromedioMin: (json['sueno_promedio_min'] as num?)?.toDouble(),
      suenoUltimaNocheMin: (json['sueno_ultima_noche_min'] as num?)?.toDouble(),
      pasosPromedioDiario: (json['pasos_promedio_diario'] as num?)?.toDouble(),
      pasosHoy: (json['pasos_hoy'] as num?)?.toDouble(),
      alertasActivas: (json['alertas_activas'] as num?)?.toInt() ?? 0,
      alertasRecientes: (json['alertas_recientes'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AlertaBiometrica.fromJson)
          .toList(),
      seriesDiarias: (json['series_diarias'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SerieDiariaBiometrica.fromJson)
          .toList(),
      seriesHorariasFc:
          (json['series_horarias_fc'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(SerieHorariaFc.fromJson)
              .toList(),
    );
  }
}

class WearableSyncResult {
  final int insertadas;
  final int duplicadas;
  final int totalRecibidas;
  final List<AlertaBiometrica> alertasGeneradas;
  final DateTime ultimaSincronizacionUtc;

  WearableSyncResult({
    required this.insertadas,
    required this.duplicadas,
    required this.totalRecibidas,
    required this.alertasGeneradas,
    required this.ultimaSincronizacionUtc,
  });

  factory WearableSyncResult.fromJson(Map<String, dynamic> json) {
    return WearableSyncResult(
      insertadas: (json['insertadas'] as num?)?.toInt() ?? 0,
      duplicadas: (json['duplicadas'] as num?)?.toInt() ?? 0,
      totalRecibidas: (json['total_recibidas'] as num?)?.toInt() ?? 0,
      alertasGeneradas:
          (json['alertas_generadas'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(AlertaBiometrica.fromJson)
              .toList(),
      ultimaSincronizacionUtc: DateTime.parse(
        json['ultima_sincronizacion_utc'].toString(),
      ),
    );
  }
}
