import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_telemedicina/features/communications/presentation/services/notificacion_navigation_handler.dart';
import 'package:mobile_telemedicina/features/wearables/data/datasources/health_connect_datasource.dart';
import 'package:mobile_telemedicina/features/wearables/data/datasources/wearable_remote_datasource.dart';
import 'package:mobile_telemedicina/features/wearables/data/datasources/zepp_csv_parser.dart';
import 'package:mobile_telemedicina/features/wearables/domain/models/wearable_models.dart';
import 'package:mobile_telemedicina/features/wearables/presentation/providers/wearable_provider.dart';
import 'package:mobile_telemedicina/features/wearables/presentation/screens/mi_salud_screen.dart';
import 'package:provider/provider.dart';

class _FakeHealthConnectGateway implements HealthConnectGateway {
  List<LecturaBiometricaDraft> lecturasToReturn;

  _FakeHealthConnectGateway([this.lecturasToReturn = const []]);

  @override
  Future<List<LecturaBiometricaDraft>> leerUltimosDias({int dias = 7}) async {
    return lecturasToReturn;
  }
}

class _FakeWearableRemoteGateway implements WearableRemoteGateway {
  int syncCalls = 0;
  List<LecturaBiometricaDraft> lastSynced = [];
  String lastAlertEstado = 'ACTIVA';

  @override
  Future<AlertaBiometrica> actualizarEstadoAlerta(
    int idAlerta,
    String estado,
  ) async {
    lastAlertEstado = estado;
    return AlertaBiometrica(
      idAlerta: idAlerta,
      tipoAlerta: 'TAQUICARDIA',
      severidad: 'CRITICA',
      estado: estado,
      titulo: 'Taquicardia crítica',
      descripcion: '135 lpm',
      valorDetectado: 135.0,
      umbralReferencia: 130.0,
      createdAt: DateTime.utc(2026, 12, 6, 10),
    );
  }

  @override
  Future<List<AlertaBiometrica>> listarAlertas({
    bool soloActivas = false,
  }) async {
    return [
      AlertaBiometrica(
        idAlerta: 1,
        tipoAlerta: 'TAQUICARDIA',
        severidad: 'CRITICA',
        estado: lastAlertEstado,
        titulo: 'Taquicardia crítica',
        descripcion: 'FC 135 lpm detectada',
        valorDetectado: 135.0,
        umbralReferencia: 130.0,
        createdAt: DateTime.utc(2026, 12, 6, 10),
      ),
    ];
  }

  @override
  Future<ResumenBiometrico> obtenerResumen({int dias = 7}) async {
    return ResumenBiometrico(
      idPaciente: 1,
      dias: dias,
      vinculacion: WearableVinculacion(
        idDispositivo: 1,
        idClinica: 1,
        idPaciente: 1,
        canal: 'HEALTH_CONNECT',
        modeloDispositivo: 'Xiaomi Redmi Band 4',
        appFuenteNombre: 'Zepp Life / Google Fit',
        consentimientoOtorgado: true,
        fechaConsentimiento: DateTime.utc(2026, 12, 6, 8),
        estado: 'ACTIVO',
        ultimaSincronizacionUtc: DateTime.utc(2026, 12, 6, 10),
      ),
      umbrales: UmbralBiometrico(),
      fcUltimaLpm: 84,
      fcPromedioLpm: 82,
      fcMinLpm: 62,
      fcMaxLpm: 135,
      suenoPromedioMin: 390,
      suenoUltimaNocheMin: 405,
      pasosPromedioDiario: 6200,
      pasosHoy: 7100,
      alertasActivas: lastAlertEstado == 'ACTIVA' ? 1 : 0,
      alertasRecientes: const [],
      seriesDiarias: [
        SerieDiariaBiometrica(
          fecha: '2026-12-05',
          fcPromedioLpm: 78,
          suenoMinutos: 410,
          pasosTotal: 5400,
        ),
        SerieDiariaBiometrica(
          fecha: '2026-12-06',
          fcPromedioLpm: 84,
          suenoMinutos: 405,
          pasosTotal: 7100,
        ),
      ],
    );
  }

  @override
  Future<WearableVinculacion?> obtenerVinculacion() async => null;

  @override
  Future<WearableSyncResult> sincronizar({
    required String canal,
    required String modeloDispositivo,
    String? appFuenteNombre,
    required List<LecturaBiometricaDraft> lecturas,
  }) async {
    syncCalls++;
    lastSynced = lecturas;
    return WearableSyncResult(
      insertadas: lecturas.length,
      duplicadas: 0,
      totalRecibidas: lecturas.length,
      alertasGeneradas: const [],
      ultimaSincronizacionUtc: DateTime.utc(2026, 12, 6, 10),
    );
  }

  @override
  Future<WearableVinculacion> vincular({
    required String canal,
    required String modeloDispositivo,
    String? appFuenteNombre,
    required bool consentimientoOtorgado,
    String estado = 'ACTIVO',
  }) async {
    return WearableVinculacion(
      idDispositivo: 1,
      idClinica: 1,
      idPaciente: 1,
      canal: canal,
      modeloDispositivo: modeloDispositivo,
      appFuenteNombre: appFuenteNombre,
      consentimientoOtorgado: consentimientoOtorgado,
      fechaConsentimiento: DateTime.utc(2026, 12, 6, 8),
      estado: estado,
    );
  }
}

void main() {
  test('ZeppCsvParser extrae pulso, pasos y sueño y descarta fuera de rango', () {
    const csv = '''
date,heartRate,steps,deepSleepTime,shallowSleepTime,remSleepTime
2026-12-05 07:30:00,82,6500,90,220,75
2026-12-06 07:30:00,450,7100,80,210,70
''';
    final lecturas = ZeppCsvParser.parse(csv);
    final hrs = lecturas.where((l) => l.tipoMetrica == 'HEART_RATE').toList();
    final steps = lecturas.where((l) => l.tipoMetrica == 'STEPS').toList();
    final sleeps = lecturas
        .where((l) => l.tipoMetrica == 'SLEEP_DURATION')
        .toList();

    expect(hrs.length, 1);
    expect(hrs.first.valorNumerico, 82.0);
    expect(hrs.first.fuenteCanal, 'ZEPP_CSV');
    expect(steps.length, 2);
    expect(sleeps.length, 2);
    expect(sleeps.first.valorNumerico, 385.0);
  });

  test('WearableProvider sincroniza Health Connect y actualiza estado de alerta', () async {
    final now = DateTime.utc(2026, 12, 6, 10);
    final fakeHc = _FakeHealthConnectGateway([
      LecturaBiometricaDraft(
        tipoMetrica: 'HEART_RATE',
        valorNumerico: 92,
        unidad: 'BEATS_PER_MINUTE',
        inicioUtc: now,
        finUtc: now,
        fuenteCanal: 'HEALTH_CONNECT',
      ),
    ]);
    final fakeRemote = _FakeWearableRemoteGateway();
    final provider = WearableProvider(
      remote: fakeRemote,
      healthConnect: fakeHc,
    );

    final res = await provider.sincronizarHealthConnect();
    expect(res, isNotNull);
    expect(res!.insertadas, 1);
    expect(fakeRemote.syncCalls, 1);
    expect(provider.resumen?.fcUltimaLpm, 84);
    expect(provider.alertasActivasCount, 1);

    final ok = await provider.actualizarEstadoAlerta(1, 'RECONOCIDA');
    expect(ok, isTrue);
    expect(provider.alertasActivasCount, 0);
  });

  test('NotificacionNavigationHandler enruta ALERTA_BIOMETRICA a /mi-salud', () {
    expect(
      NotificacionNavigationHandler.resolverRuta(
        tipo: 'ALERTA_BIOMETRICA',
        recursoTipo: 'WEARABLE_ALERTA',
        rolUsuario: 'paciente',
        enlaceAccion: '/mi-salud',
      ),
      '/mi-salud',
    );
  });

  testWidgets('MiSaludScreen renderiza KPIs, acciones y pulsera sin overflows', (
    tester,
  ) async {
    final provider = WearableProvider(
      remote: _FakeWearableRemoteGateway(),
      healthConnect: _FakeHealthConnectGateway(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<WearableProvider>.value(
        value: provider,
        child: const MaterialApp(home: MiSaludScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mi Salud / Pulsera'), findsOneWidget);
    expect(find.text('Xiaomi Redmi Band 4'), findsOneWidget);
    expect(find.text('84 lpm'), findsOneWidget);
    expect(find.text('7100'), findsOneWidget);
    expect(find.byKey(const Key('sync_health_connect_btn')), findsOneWidget);
    expect(find.byKey(const Key('import_zepp_csv_btn')), findsOneWidget);
    expect(find.byKey(const Key('manual_biometric_btn')), findsOneWidget);
  });
}
