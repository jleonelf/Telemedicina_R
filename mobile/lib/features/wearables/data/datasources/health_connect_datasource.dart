import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import '../../domain/models/wearable_models.dart';

abstract class HealthConnectGateway {
  Future<List<LecturaBiometricaDraft>> leerUltimosDias({int dias = 7});
}

class HealthConnectDataSource implements HealthConnectGateway {
  final Health _health;

  HealthConnectDataSource({Health? health}) : _health = health ?? Health();

  static const List<HealthDataType> _types = <HealthDataType>[
    HealthDataType.HEART_RATE,
    HealthDataType.STEPS,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_AWAKE,
  ];

  @override
  Future<List<LecturaBiometricaDraft>> leerUltimosDias({int dias = 7}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError(
        'Health Connect solo está disponible en dispositivos Android.',
      );
    }

    await _health.configure();
    final sdkStatus = await _health.getHealthConnectSdkStatus();
    if (sdkStatus != HealthConnectSdkStatus.sdkAvailable) {
      throw StateError(
        'Android Health Connect no está instalado o disponible en este teléfono.',
      );
    }

    final permisos = List<HealthDataAccess>.filled(
      _types.length,
      HealthDataAccess.READ,
    );
    final autorizado = await _health.requestAuthorization(
      _types,
      permissions: permisos,
    );
    if (!autorizado) {
      throw StateError('Permisos de Health Connect no concedidos.');
    }

    final ahora = DateTime.now();
    final fin = ahora.add(const Duration(minutes: 2));
    final inicio = ahora.subtract(Duration(days: dias));

    final puntos = await _health.getHealthDataFromTypes(
      types: _types,
      startTime: inicio,
      endTime: fin,
    );

    final limpios = _health.removeDuplicates(puntos);
    final drafts = limpios
        .map((p) {
          final tipo = _mapearTipo(p.type);
          if (tipo == null) return null;

          final valor = _extraerValor(p, tipo);
          if (valor == null) return null;

          return LecturaBiometricaDraft(
            tipoMetrica: tipo,
            valorNumerico: valor,
            unidad: _unidadParaTipo(tipo, p.unitString),
            inicioUtc: p.dateFrom.toUtc(),
            finUtc: p.dateTo.isBefore(p.dateFrom)
                ? p.dateFrom.toUtc()
                : p.dateTo.toUtc(),
            fuenteCanal: 'HEALTH_CONNECT',
            origenPaquete: p.sourceName,
          );
        })
        .whereType<LecturaBiometricaDraft>()
        .toList();

    drafts.sort((a, b) => a.finUtc.compareTo(b.finUtc));
    return drafts;
  }

  static String? _mapearTipo(HealthDataType type) {
    switch (type) {
      case HealthDataType.HEART_RATE:
        return 'HEART_RATE';
      case HealthDataType.STEPS:
        return 'STEPS';
      case HealthDataType.DISTANCE_DELTA:
        return 'DISTANCE_M';
      case HealthDataType.ACTIVE_ENERGY_BURNED:
        return 'ACTIVE_CALORIES';
      case HealthDataType.SLEEP_SESSION:
        return 'SLEEP_DURATION';
      case HealthDataType.SLEEP_DEEP:
        return 'SLEEP_DEEP';
      case HealthDataType.SLEEP_LIGHT:
        return 'SLEEP_LIGHT';
      case HealthDataType.SLEEP_REM:
        return 'SLEEP_REM';
      case HealthDataType.SLEEP_AWAKE:
        return 'SLEEP_AWAKE';
      default:
        return null;
    }
  }

  static double? _extraerValor(HealthDataPoint p, String tipo) {
    if (tipo.startsWith('SLEEP_')) {
      final mins = p.dateTo.difference(p.dateFrom).inMinutes.toDouble();
      if (mins > 0 && mins <= 1440) return mins;
    }
    if (p.value is NumericHealthValue) {
      return (p.value as NumericHealthValue).numericValue.toDouble();
    }
    return null;
  }

  static String _unidadParaTipo(String tipo, String rawUnit) {
    if (rawUnit.trim().isNotEmpty) return rawUnit.trim();
    switch (tipo) {
      case 'HEART_RATE':
        return 'BEATS_PER_MINUTE';
      case 'STEPS':
        return 'COUNT';
      case 'DISTANCE_M':
        return 'METER';
      case 'ACTIVE_CALORIES':
        return 'KILOCALORIE';
      default:
        return 'MINUTE';
    }
  }
}
