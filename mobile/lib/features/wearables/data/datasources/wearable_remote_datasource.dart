import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_client_interface.dart';
import '../../domain/models/wearable_models.dart';

abstract class WearableRemoteGateway {
  Future<WearableVinculacion?> obtenerVinculacion();
  Future<WearableVinculacion> vincular({
    required String canal,
    required String modeloDispositivo,
    String? appFuenteNombre,
    required bool consentimientoOtorgado,
    String estado = 'ACTIVO',
  });
  Future<WearableSyncResult> sincronizar({
    required String canal,
    required String modeloDispositivo,
    String? appFuenteNombre,
    required List<LecturaBiometricaDraft> lecturas,
  });
  Future<ResumenBiometrico> obtenerResumen({int dias = 7});
  Future<List<AlertaBiometrica>> listarAlertas({bool soloActivas = false});
  Future<AlertaBiometrica> actualizarEstadoAlerta(
    int idAlerta,
    String estado,
  );
}

class WearableRemoteDataSource implements WearableRemoteGateway {
  final ApiClientInterface _client;

  WearableRemoteDataSource({ApiClientInterface? client})
      : _client = client ?? ApiClient();

  @override
  Future<WearableVinculacion?> obtenerVinculacion() async {
    final res = await _client.get(ApiConfig.wearableVinculacionUrl);
    if (res == null) return null;
    if (res is Map<String, dynamic>) {
      return WearableVinculacion.fromJson(res);
    }
    if (res is Map) {
      return WearableVinculacion.fromJson(Map<String, dynamic>.from(res));
    }
    return null;
  }

  @override
  Future<WearableVinculacion> vincular({
    required String canal,
    required String modeloDispositivo,
    String? appFuenteNombre,
    required bool consentimientoOtorgado,
    String estado = 'ACTIVO',
  }) async {
    final res = await _client.post(
      ApiConfig.wearableVincularUrl,
      body: {
        'canal': canal,
        'modelo_dispositivo': modeloDispositivo,
        'app_fuente_nombre': ?appFuenteNombre,
        'consentimiento_otorgado': consentimientoOtorgado,
        'estado': estado,
      },
    );
    return WearableVinculacion.fromJson(
      Map<String, dynamic>.from(res as Map),
    );
  }

  @override
  Future<WearableSyncResult> sincronizar({
    required String canal,
    required String modeloDispositivo,
    String? appFuenteNombre,
    required List<LecturaBiometricaDraft> lecturas,
  }) async {
    final res = await _client.post(
      ApiConfig.wearableSyncUrl,
      body: {
        'canal': canal,
        'modelo_dispositivo': modeloDispositivo,
        'app_fuente_nombre': ?appFuenteNombre,
        'lecturas': lecturas.map((l) => l.toJson()).toList(),
      },
    );
    return WearableSyncResult.fromJson(
      Map<String, dynamic>.from(res as Map),
    );
  }

  @override
  Future<ResumenBiometrico> obtenerResumen({int dias = 7}) async {
    final res = await _client.get(ApiConfig.wearableMiResumenUrl(dias));
    return ResumenBiometrico.fromJson(
      Map<String, dynamic>.from(res as Map),
    );
  }

  @override
  Future<List<AlertaBiometrica>> listarAlertas({
    bool soloActivas = false,
  }) async {
    final res = await _client.get(
      ApiConfig.wearableMisAlertasUrl(soloActivas: soloActivas),
    );
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => AlertaBiometrica.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  @override
  Future<AlertaBiometrica> actualizarEstadoAlerta(
    int idAlerta,
    String estado,
  ) async {
    final res = await _client.patch(
      ApiConfig.wearableAlertaEstadoUrl(idAlerta),
      body: {'estado': estado},
    );
    return AlertaBiometrica.fromJson(
      Map<String, dynamic>.from(res as Map),
    );
  }
}
