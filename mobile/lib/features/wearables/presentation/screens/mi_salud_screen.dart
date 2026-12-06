import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/wearable_models.dart';
import '../providers/wearable_provider.dart';

class MiSaludScreen extends StatefulWidget {
  const MiSaludScreen({super.key});

  @override
  State<MiSaludScreen> createState() => _MiSaludScreenState();
}

class _MiSaludScreenState extends State<MiSaludScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<WearableProvider>().cargarResumen();
      }
    });
  }

  Future<void> _mostrarModalConsentimiento(WearableProvider provider) async {
    final modeloCtrl = TextEditingController(
      text: provider.vinculacion?.modeloDispositivo ?? 'Xiaomi Redmi Band 4',
    );
    var aceptado = false;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Vincular Pulsera / Health Connect'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: modeloCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Modelo de pulsera',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Guía rápida MIUI 14 / Redmi Band 4:',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '1. Zepp Life → Perfil → Añadir cuentas → Google Fit.\n'
                        '2. Google Fit → Ajustes → Sincronizar Fit con Health Connect.\n'
                        '3. MIUI: Ahorro de batería "Sin restricciones" para Zepp Life y Google Fit.',
                        style: TextStyle(fontSize: 12, height: 1.35),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: aceptado,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Autorizo el envío de mis signos biométricos a mi Historia Clínica Electrónica y alertas preventivas.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  onChanged: (v) => setStateDialog(() => aceptado = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: aceptado ? () => Navigator.of(ctx).pop(true) : null,
              child: const Text('Vincular'),
            ),
          ],
        ),
      ),
    );

    if (confirmado == true && mounted) {
      await provider.vincularConConsentimiento(
        modeloDispositivo: modeloCtrl.text.trim().isEmpty
            ? 'Xiaomi Redmi Band 4'
            : modeloCtrl.text.trim(),
      );
    }
  }

  Future<void> _importarCsv(WearableProvider provider) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
    if (result == null || result.files.single.path == null) return;
    final content = await File(result.files.single.path!).readAsString();
    if (!mounted) return;
    await provider.importarCsvZepp(content);
  }

  Future<void> _mostrarModalManual(WearableProvider provider) async {
    final fcCtrl = TextEditingController();
    final suenoCtrl = TextEditingController();
    final pasosCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Registro biométrico manual'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: fcCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Frecuencia cardíaca (lpm)',
                  hintText: 'Ej. 78',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: suenoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Sueño nocturno (minutos)',
                  hintText: 'Ej. 420',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pasosCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pasos acumulados',
                  hintText: 'Ej. 6500',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await provider.registrarLecturaManual(
        frecuenciaCardiaca: double.tryParse(fcCtrl.text.trim()),
        suenoMinutos: double.tryParse(suenoCtrl.text.trim()),
        pasos: double.tryParse(pasosCtrl.text.trim()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WearableProvider>();
    final resumen = provider.resumen;
    final vinculacion = provider.vinculacion;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        title: const Text('Mi Salud / Pulsera'),
        actions: [
          IconButton(
            key: const Key('mi_salud_alerts_btn'),
            tooltip: 'Alertas biométricas',
            onPressed: () =>
                Navigator.of(context).pushNamed('/mi-salud/alertas'),
            icon: Badge(
              isLabelVisible: provider.alertasActivasCount > 0,
              label: Text('${provider.alertasActivasCount}'),
              backgroundColor: AppColors.error,
              child: const Icon(Icons.notifications_active_outlined),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.cargarResumen(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDeviceCard(provider, vinculacion, resumen),
              const SizedBox(height: 14),

              if (provider.errorMessage != null)
                _buildBanner(
                  provider.errorMessage!,
                  AppColors.errorContainer,
                  AppColors.onErrorContainer,
                  Icons.error_outline,
                ),
              if (provider.statusMessage != null)
                _buildBanner(
                  provider.statusMessage!,
                  AppColors.successContainer,
                  AppColors.onSuccessContainer,
                  Icons.check_circle_outline,
                ),

              _buildActionRow(provider),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Resumen Biométrico',
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 7, label: Text('7 días')),
                      ButtonSegment(value: 30, label: Text('30 días')),
                    ],
                    selected: {provider.diasSeleccionados},
                    onSelectionChanged: (sel) =>
                        provider.cargarResumen(dias: sel.first),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (provider.isLoading && resumen == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                _buildKpiRow(resumen),
                const SizedBox(height: 16),
                _buildHeartRateChartCard(resumen),
                const SizedBox(height: 14),
                _buildStepsChartCard(resumen),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceCard(
    WearableProvider provider,
    WearableVinculacion? vinc,
    ResumenBiometrico? resumen,
  ) {
    final ultimaSync = vinc?.ultimaSincronizacionUtc;
    final syncText = ultimaSync == null
        ? 'Sin sincronizaciones aún'
        : 'Última sync: ${ultimaSync.toLocal().toString().substring(0, 16)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.watch_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vinc?.modeloDispositivo ?? 'Pulsera no vinculada',
                      style: AppTypography.titleMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vinc != null
                          ? '${vinc.canal} • ${vinc.estado}'
                          : 'Vincula tu Redmi Band 4 vía Health Connect',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: provider.isSyncing
                    ? null
                    : () => _mostrarModalConsentimiento(provider),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                ),
                child: Text(vinc == null ? 'Vincular' : 'Configurar'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  syncText,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
              if ((resumen?.alertasActivas ?? 0) > 0)
                InkWell(
                  onTap: () =>
                      Navigator.of(context).pushNamed('/mi-salud/alertas'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${resumen!.alertasActivas} alerta(s)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBanner(String text, Color bg, Color fg, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: fg, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRow(WearableProvider provider) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          key: const Key('sync_health_connect_btn'),
          onPressed: provider.isSyncing ? null : provider.sincronizarHealthConnect,
          icon: provider.isSyncing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.sync_rounded, size: 18),
          label: const Text('Sincronizar Health Connect'),
        ),
        OutlinedButton.icon(
          key: const Key('import_zepp_csv_btn'),
          onPressed: provider.isSyncing ? null : () => _importarCsv(provider),
          icon: const Icon(Icons.upload_file_rounded, size: 18),
          label: const Text('CSV Zepp Life'),
        ),
        OutlinedButton.icon(
          key: const Key('manual_biometric_btn'),
          onPressed:
              provider.isSyncing ? null : () => _mostrarModalManual(provider),
          icon: const Icon(Icons.edit_note_rounded, size: 18),
          label: const Text('Registro manual'),
        ),
      ],
    );
  }

  Widget _buildKpiRow(ResumenBiometrico? resumen) {
    final fc = resumen?.fcUltimaLpm != null
        ? '${resumen!.fcUltimaLpm!.toStringAsFixed(0)} lpm'
        : '--';
    final sueno = resumen?.suenoUltimaNocheMin != null
        ? '${(resumen!.suenoUltimaNocheMin! / 60).toStringAsFixed(1)} h'
        : '--';
    final pasos = resumen?.pasosHoy != null
        ? resumen!.pasosHoy!.toStringAsFixed(0)
        : (resumen?.pasosPromedioDiario != null
            ? '${resumen!.pasosPromedioDiario!.toStringAsFixed(0)}/d'
            : '--');

    return Row(
      children: [
        Expanded(
          child: _kpiTile(
            'Pulso último',
            fc,
            Icons.favorite_rounded,
            const Color(0xFFDC2626),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _kpiTile(
            'Sueño noche',
            sueno,
            Icons.bedtime_rounded,
            const Color(0xFF4F46E5),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _kpiTile(
            'Pasos',
            pasos,
            Icons.directions_walk_rounded,
            AppColors.secondary,
          ),
        ),
      ],
    );
  }

  Widget _kpiTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleMedium.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildHeartRateChartCard(ResumenBiometrico? resumen) {
    final series = (resumen?.seriesDiarias ?? const <SerieDiariaBiometrica>[])
        .where((s) => s.fcPromedioLpm != null)
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tendencia Frecuencia Cardíaca (lpm)',
            style: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (series.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Sin lecturas de pulso en este período.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true, drawVerticalLine: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            val.toInt().toString(),
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= series.length) {
                            return const SizedBox.shrink();
                          }
                          final f = series[idx].fecha;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              f.length >= 10 ? f.substring(5) : f,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: const Color(0xFFDC2626),
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      spots: [
                        for (var i = 0; i < series.length; i++)
                          FlSpot(i.toDouble(), series[i].fcPromedioLpm!),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStepsChartCard(ResumenBiometrico? resumen) {
    final series = (resumen?.seriesDiarias ?? const <SerieDiariaBiometrica>[])
        .where((s) => s.pasosTotal != null || s.suenoMinutos != null)
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Actividad Diaria (Pasos)',
            style: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (series.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Sin registros de actividad en este período.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
              ),
            )
          else
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  gridData: const FlGridData(show: true, drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            val >= 1000
                                ? '${(val / 1000).toStringAsFixed(1)}k'
                                : val.toInt().toString(),
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= series.length) {
                            return const SizedBox.shrink();
                          }
                          final f = series[idx].fecha;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              f.length >= 10 ? f.substring(5) : f,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < series.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: series[i].pasosTotal ?? 0,
                            color: AppColors.secondary,
                            width: 14,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
