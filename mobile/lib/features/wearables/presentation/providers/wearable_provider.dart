import 'package:flutter/foundation.dart';
import '../../data/datasources/health_connect_datasource.dart';
import '../../data/datasources/wearable_remote_datasource.dart';
import '../../data/datasources/zepp_csv_parser.dart';
import '../../domain/models/wearable_models.dart';

class WearableProvider extends ChangeNotifier {
  final WearableRemoteGateway _remote;
  final HealthConnectGateway _healthConnect;

  WearableProvider({
    WearableRemoteGateway? remote,
    HealthConnectGateway? healthConnect,
  }) : _remote = remote ?? WearableRemoteDataSource(),
       _healthConnect = healthConnect ?? HealthConnectDataSource();

  bool _isLoading = false;
  bool _isSyncing = false;
  int _diasSeleccionados = 7;
  ResumenBiometrico? _resumen;
  List<AlertaBiometrica> _alertas = const [];
  String? _errorMessage;
  String? _statusMessage;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  int get diasSeleccionados => _diasSeleccionados;
  ResumenBiometrico? get resumen => _resumen;
  WearableVinculacion? get vinculacion => _resumen?.vinculacion;
  List<AlertaBiometrica> get alertas => _alertas;
  int get alertasActivasCount => _resumen?.alertasActivas ?? 0;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;

  bool get tieneDatosRecientes48h {
    final r = _resumen;
    if (r == null) return false;
    return r.fcUltimaLpm != null ||
        r.suenoUltimaNocheMin != null ||
        r.pasosHoy != null ||
        r.seriesDiarias.isNotEmpty;
  }

  Future<void> cargarResumen({int? dias}) async {
    final targetDias = dias ?? _diasSeleccionados;
    _diasSeleccionados = targetDias;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _resumen = await _remote.obtenerResumen(dias: targetDias);
    } catch (e) {
      _errorMessage = _cleanError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> cargarAlertas({bool soloActivas = false}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _alertas = await _remote.listarAlertas(soloActivas: soloActivas);
    } catch (e) {
      _errorMessage = _cleanError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> vincularConConsentimiento({
    String canal = 'HEALTH_CONNECT',
    String modeloDispositivo = 'Xiaomi Redmi Band 4',
    String? appFuenteNombre = 'Zepp Life / Google Fit',
  }) async {
    _isSyncing = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      await _remote.vincular(
        canal: canal,
        modeloDispositivo: modeloDispositivo,
        appFuenteNombre: appFuenteNombre,
        consentimientoOtorgado: true,
        estado: 'ACTIVO',
      );
      _resumen = await _remote.obtenerResumen(dias: _diasSeleccionados);
      _statusMessage = 'Pulsera vinculada correctamente.';
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e);
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<WearableSyncResult?> sincronizarHealthConnect() async {
    _isSyncing = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final lecturas = await _healthConnect.leerUltimosDias(
        dias: _diasSeleccionados,
      );
      if (lecturas.isEmpty) {
        _statusMessage =
            'No se encontraron lecturas nuevas en Health Connect en los últimos $_diasSeleccionados días.';
        return null;
      }

      WearableSyncResult? ultimoResultado;
      var totalInsertadas = 0;
      var totalDuplicadas = 0;
      for (var i = 0; i < lecturas.length; i += 1000) {
        final chunk = lecturas.sublist(
          i,
          i + 1000 > lecturas.length ? lecturas.length : i + 1000,
        );
        ultimoResultado = await _remote.sincronizar(
          canal: 'HEALTH_CONNECT',
          modeloDispositivo:
              _resumen?.vinculacion?.modeloDispositivo ?? 'Xiaomi Redmi Band 4',
          appFuenteNombre: 'Zepp Life (vía Google Fit / Health Connect)',
          lecturas: chunk,
        );
        totalInsertadas += ultimoResultado.insertadas;
        totalDuplicadas += ultimoResultado.duplicadas;
      }

      LecturaBiometricaDraft? ultimaFcHc;
      for (final l in lecturas) {
        if (l.tipoMetrica == 'HEART_RATE') {
          if (ultimaFcHc == null || l.finUtc.isAfter(ultimaFcHc.finUtc)) {
            ultimaFcHc = l;
          }
        }
      }

      _resumen = await _remote.obtenerResumen(dias: _diasSeleccionados);
      _alertas = await _remote.listarAlertas();
      if (ultimoResultado != null) {
        var extraFc = '';
        if (ultimaFcHc != null) {
          final local = ultimaFcHc.finUtc.toLocal();
          final hh = local.hour.toString().padLeft(2, '0');
          final mm = local.minute.toString().padLeft(2, '0');
          extraFc = ' Últ. pulso HC: ${ultimaFcHc.valorNumerico.round()} lpm ($hh:$mm).';
        }
        _statusMessage =
            'Sincronizadas $totalInsertadas nuevas ($totalDuplicadas previas).$extraFc';
      }
      return ultimoResultado;
    } catch (e) {
      _errorMessage = _cleanError(e);
      return null;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Al deslizar hacia abajo en Mi Salud: intenta traer lecturas nuevas de Health Connect
  /// en Android (si no está disponible, recarga el resumen desde el backend).
  Future<void> refrescarEnVivo() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await sincronizarHealthConnect();
        if (res != null) return;
      } catch (_) {
        // Fallback silencioso a recarga de resumen remoto
      }
    }
    await cargarResumen();
  }

  Future<WearableSyncResult?> importarCsvZepp(String csvContent) async {
    _isSyncing = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final lecturas = ZeppCsvParser.parse(csvContent);
      if (lecturas.isEmpty) {
        _errorMessage =
            'El archivo CSV no contiene columnas o lecturas biométricas válidas de Zepp Life.';
        return null;
      }

      WearableSyncResult? ultimoResultado;
      for (var i = 0; i < lecturas.length; i += 1000) {
        final chunk = lecturas.sublist(
          i,
          i + 1000 > lecturas.length ? lecturas.length : i + 1000,
        );
        ultimoResultado = await _remote.sincronizar(
          canal: 'ZEPP_CSV',
          modeloDispositivo:
              _resumen?.vinculacion?.modeloDispositivo ?? 'Xiaomi Redmi Band 4',
          appFuenteNombre: 'Zepp Life CSV',
          lecturas: chunk,
        );
      }

      _resumen = await _remote.obtenerResumen(dias: _diasSeleccionados);
      _alertas = await _remote.listarAlertas();
      if (ultimoResultado != null) {
        _statusMessage =
            'CSV importado: ${ultimoResultado.insertadas} lecturas nuevas, ${ultimoResultado.duplicadas} duplicadas.';
      }
      return ultimoResultado;
    } catch (e) {
      _errorMessage = _cleanError(e);
      return null;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<WearableSyncResult?> registrarLecturaManual({
    double? frecuenciaCardiaca,
    double? suenoMinutos,
    double? pasos,
  }) async {
    final ahora = DateTime.now().toUtc();
    final lecturas = <LecturaBiometricaDraft>[];

    if (frecuenciaCardiaca != null) {
      lecturas.add(
        LecturaBiometricaDraft(
          tipoMetrica: 'HEART_RATE',
          valorNumerico: frecuenciaCardiaca,
          unidad: 'BEATS_PER_MINUTE',
          inicioUtc: ahora,
          finUtc: ahora,
          fuenteCanal: 'MANUAL',
        ),
      );
    }
    if (suenoMinutos != null) {
      lecturas.add(
        LecturaBiometricaDraft(
          tipoMetrica: 'SLEEP_DURATION',
          valorNumerico: suenoMinutos,
          unidad: 'MINUTE',
          inicioUtc: ahora.subtract(
            Duration(minutes: suenoMinutos.round()),
          ),
          finUtc: ahora,
          fuenteCanal: 'MANUAL',
        ),
      );
    }
    if (pasos != null) {
      lecturas.add(
        LecturaBiometricaDraft(
          tipoMetrica: 'STEPS',
          valorNumerico: pasos,
          unidad: 'COUNT',
          inicioUtc: ahora.subtract(const Duration(hours: 1)),
          finUtc: ahora,
          fuenteCanal: 'MANUAL',
        ),
      );
    }

    if (lecturas.isEmpty) {
      _errorMessage = 'Ingresa al menos un valor biométrico.';
      notifyListeners();
      return null;
    }

    _isSyncing = true;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();

    try {
      final res = await _remote.sincronizar(
        canal: 'MANUAL',
        modeloDispositivo:
            _resumen?.vinculacion?.modeloDispositivo ?? 'Registro Manual / Redmi Band 4',
        appFuenteNombre: 'Registro Manual Paciente',
        lecturas: lecturas,
      );
      _resumen = await _remote.obtenerResumen(dias: _diasSeleccionados);
      _alertas = await _remote.listarAlertas();
      _statusMessage = res.alertasGeneradas.isNotEmpty
          ? 'Registro guardado. Se generó ${res.alertasGeneradas.length} alerta(s) biométrica(s).'
          : 'Registro biométrico guardado (${res.insertadas} lectura(s)).';
      return res;
    } catch (e) {
      _errorMessage = _cleanError(e);
      return null;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<bool> actualizarEstadoAlerta(int idAlerta, String nuevoEstado) async {
    _errorMessage = null;
    try {
      final actualizada = await _remote.actualizarEstadoAlerta(
        idAlerta,
        nuevoEstado,
      );
      _alertas = _alertas
          .map((a) => a.idAlerta == idAlerta ? actualizada : a)
          .toList();
      _resumen = await _remote.obtenerResumen(dias: _diasSeleccionados);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = _cleanError(e);
      notifyListeners();
      return false;
    }
  }

  void limpiarMensajes() {
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
  }

  String _cleanError(Object error) {
    final msg = error.toString();
    if (msg.startsWith('Exception: ')) {
      return msg.substring('Exception: '.length);
    }
    return msg;
  }
}
