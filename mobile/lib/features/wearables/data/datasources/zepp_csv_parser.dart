import '../../domain/models/wearable_models.dart';

/// Parser puro para archivos CSV exportados desde Zepp Life (Actividad / Sueño / Pulso).
class ZeppCsvParser {
  static List<LecturaBiometricaDraft> parse(String csvContent) {
    final lines = csvContent
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length < 2) {
      return const [];
    }

    final separator = lines.first.contains(';') && !lines.first.contains(',')
        ? ';'
        : ',';
    final headers = _splitRow(lines.first, separator)
        .map((h) => _normHeader(h))
        .toList();

    final idxDate = _findIndex(headers, const ['date', 'fecha', 'time', 'timestamp', 'datetime']);
    final idxStart = _findIndex(headers, const ['start', 'inicio', 'sleep_start']);
    final idxEnd = _findIndex(headers, const ['stop', 'end', 'fin', 'sleep_end']);

    final idxHr = _findIndex(headers, const ['heartrate', 'heart_rate', 'hr', 'bpm', 'pulsaciones', 'ritmo_cardiaco', 'avg_hr']);
    final idxSteps = _findIndex(headers, const ['steps', 'pasos', 'step']);
    final idxDist = _findIndex(headers, const ['distance', 'distancia', 'distance_m']);
    final idxCal = _findIndex(headers, const ['calories', 'calorias', 'active_calories', 'kcal']);
    final idxDeep = _findIndex(headers, const ['deepsleeptime', 'deep_sleep', 'sleep_deep', 'sueno_profundo']);
    final idxLight = _findIndex(headers, const ['shallowsleeptime', 'light_sleep', 'sleep_light', 'sueno_ligero']);
    final idxRem = _findIndex(headers, const ['remsleeptime', 'rem_sleep', 'sleep_rem']);
    final idxAwake = _findIndex(headers, const ['waketime', 'awake_time', 'sleep_awake', 'despierto']);
    final idxSleepTotal = _findIndex(
      headers,
      const ['sleep', 'sleep_duration', 'sueno', 'total_sleep', 'totalsleeptime', 'sleep_time', 'duration'],
      allowSubstring: false,
    );

    final lecturas = <LecturaBiometricaDraft>[];

    for (var i = 1; i < lines.length; i++) {
      final cols = _splitRow(lines[i], separator);
      if (cols.isEmpty) continue;

      final inicio = _parseFecha(
        idxStart != -1 && idxStart < cols.length
            ? cols[idxStart]
            : (idxDate != -1 && idxDate < cols.length ? cols[idxDate] : ''),
      );
      if (inicio == null) continue;

      var fin = _parseFecha(
        idxEnd != -1 && idxEnd < cols.length ? cols[idxEnd] : '',
      );
      fin ??= inicio;
      if (fin.isBefore(inicio)) {
        fin = inicio;
      }

      _tryAdd(
        lecturas,
        tipo: 'HEART_RATE',
        unidad: 'BEATS_PER_MINUTE',
        raw: _colAt(cols, idxHr),
        min: 20,
        max: 260,
        inicio: inicio,
        fin: fin,
      );
      _tryAdd(
        lecturas,
        tipo: 'STEPS',
        unidad: 'COUNT',
        raw: _colAt(cols, idxSteps),
        min: 0,
        max: 200000,
        inicio: inicio,
        fin: fin,
      );
      _tryAdd(
        lecturas,
        tipo: 'DISTANCE_M',
        unidad: 'METER',
        raw: _colAt(cols, idxDist),
        min: 0,
        max: 300000,
        inicio: inicio,
        fin: fin,
      );
      _tryAdd(
        lecturas,
        tipo: 'ACTIVE_CALORIES',
        unidad: 'KILOCALORIE',
        raw: _colAt(cols, idxCal),
        min: 0,
        max: 20000,
        inicio: inicio,
        fin: fin,
      );

      final deep = _parseNum(_colAt(cols, idxDeep));
      final light = _parseNum(_colAt(cols, idxLight));
      final rem = _parseNum(_colAt(cols, idxRem));
      final explicitSleep = _parseNum(_colAt(cols, idxSleepTotal));

      if (explicitSleep != null && explicitSleep >= 0 && explicitSleep <= 1440) {
        lecturas.add(
          LecturaBiometricaDraft(
            tipoMetrica: 'SLEEP_DURATION',
            valorNumerico: explicitSleep,
            unidad: 'MINUTE',
            inicioUtc: inicio,
            finUtc: fin,
            fuenteCanal: 'ZEPP_CSV',
            origenPaquete: 'com.xiaomi.hm.health',
          ),
        );
      } else if (deep != null || light != null || rem != null) {
        final total = (deep ?? 0) + (light ?? 0) + (rem ?? 0);
        if (total >= 0 && total <= 1440) {
          lecturas.add(
            LecturaBiometricaDraft(
              tipoMetrica: 'SLEEP_DURATION',
              valorNumerico: total,
              unidad: 'MINUTE',
              inicioUtc: inicio,
              finUtc: fin,
              fuenteCanal: 'ZEPP_CSV',
              origenPaquete: 'com.xiaomi.hm.health',
            ),
          );
        }
      }

      _tryAdd(
        lecturas,
        tipo: 'SLEEP_DEEP',
        unidad: 'MINUTE',
        raw: _colAt(cols, idxDeep),
        min: 0,
        max: 1440,
        inicio: inicio,
        fin: fin,
      );
      _tryAdd(
        lecturas,
        tipo: 'SLEEP_LIGHT',
        unidad: 'MINUTE',
        raw: _colAt(cols, idxLight),
        min: 0,
        max: 1440,
        inicio: inicio,
        fin: fin,
      );
      _tryAdd(
        lecturas,
        tipo: 'SLEEP_REM',
        unidad: 'MINUTE',
        raw: _colAt(cols, idxRem),
        min: 0,
        max: 1440,
        inicio: inicio,
        fin: fin,
      );
      _tryAdd(
        lecturas,
        tipo: 'SLEEP_AWAKE',
        unidad: 'MINUTE',
        raw: _colAt(cols, idxAwake),
        min: 0,
        max: 1440,
        inicio: inicio,
        fin: fin,
      );
    }

    return lecturas;
  }

  static void _tryAdd(
    List<LecturaBiometricaDraft> out, {
    required String tipo,
    required String unidad,
    required String? raw,
    required double min,
    required double max,
    required DateTime inicio,
    required DateTime fin,
  }) {
    final val = _parseNum(raw);
    if (val == null || val < min || val > max) return;
    out.add(
      LecturaBiometricaDraft(
        tipoMetrica: tipo,
        valorNumerico: val,
        unidad: unidad,
        inicioUtc: inicio,
        finUtc: fin,
        fuenteCanal: 'ZEPP_CSV',
        origenPaquete: 'com.xiaomi.hm.health',
      ),
    );
  }

  static String? _colAt(List<String> cols, int idx) {
    if (idx < 0 || idx >= cols.length) return null;
    return cols[idx];
  }

  static double? _parseNum(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return double.tryParse(raw.trim().replaceAll(',', '.'));
  }

  static DateTime? _parseFecha(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final unix = int.tryParse(clean);
    if (unix != null && unix > 1000000000) {
      final ms = unix > 9999999999 ? unix : unix * 1000;
      return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    }
    final normalized = clean.contains(' ') && !clean.contains('T')
        ? clean.replaceFirst(' ', 'T')
        : clean;
    final parsed = DateTime.tryParse(normalized);
    return parsed?.toUtc();
  }

  static List<String> _splitRow(String line, String sep) {
    return line
        .split(sep)
        .map((c) => c.trim().replaceAll('"', ''))
        .toList();
  }

  static String _normHeader(String header) {
    return header
        .trim()
        .toLowerCase()
        .replaceAll('"', '')
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[\s\-]+'), '_');
  }

  static int _findIndex(
    List<String> headers,
    List<String> candidates, {
    bool allowSubstring = true,
  }) {
    for (final c in candidates) {
      final exact = headers.indexOf(c);
      if (exact != -1) return exact;
    }
    if (!allowSubstring) return -1;
    for (var i = 0; i < headers.length; i++) {
      for (final c in candidates) {
        if (headers[i].contains(c)) return i;
      }
    }
    return -1;
  }
}
