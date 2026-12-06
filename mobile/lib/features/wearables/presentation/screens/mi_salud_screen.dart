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
  static const List<String> _mesesCortos = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];

  bool _pulsoPorHora = true;

  String _formatFechaCorta(String fechaIso) {
    final parts = fechaIso.split('-');
    if (parts.length != 3) {
      return fechaIso.length >= 10 ? fechaIso.substring(5) : fechaIso;
    }
    final monthIdx = (int.tryParse(parts[1]) ?? 1) - 1;
    final day = int.tryParse(parts[2]) ?? 1;
    final mes = (monthIdx >= 0 && monthIdx < 12)
        ? _mesesCortos[monthIdx]
        : parts[1];
    return '$day $mes';
  }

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
        onRefresh: () => provider.refrescarEnVivo(),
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
                _buildSleepChartCard(resumen),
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
    final umb = resumen?.umbrales ?? UmbralBiometrico();
    final fcVal = resumen?.fcUltimaLpm;
    final fcText = fcVal != null ? '${fcVal.toStringAsFixed(0)} lpm' : '--';

    String fcBadge = 'Sin datos';
    Color fcBadgeBg = const Color(0xFFF1F5F9);
    Color fcBadgeFg = AppColors.textSecondary;
    if (fcVal != null) {
      if (fcVal >= umb.fcCriticaMaxLpm || fcVal < umb.fcMinLpm - 10) {
        fcBadge = 'Crítico';
        fcBadgeBg = const Color(0xFFFFE4E6);
        fcBadgeFg = const Color(0xFFBE123C);
      } else if (fcVal > umb.fcMaxLpm || fcVal < umb.fcMinLpm) {
        fcBadge = 'Fuera rango';
        fcBadgeBg = const Color(0xFFFEF3C7);
        fcBadgeFg = const Color(0xFFB45309);
      } else {
        fcBadge = 'En rango';
        fcBadgeBg = const Color(0xFFD1FAE5);
        fcBadgeFg = const Color(0xFF047857);
      }
    }

    final suenoMin = resumen?.suenoUltimaNocheMin ?? resumen?.suenoPromedioMin;
    final suenoText =
        suenoMin != null ? '${(suenoMin / 60).toStringAsFixed(1)} h' : '--';
    final suenoMetaH = (umb.suenoMinMinutos / 60).toStringAsFixed(1);

    final pasosVal = resumen?.pasosHoy ?? resumen?.pasosPromedioDiario;
    final pasosText = resumen?.pasosHoy != null
        ? resumen!.pasosHoy!.toStringAsFixed(0)
        : (resumen?.pasosPromedioDiario != null
            ? '${resumen!.pasosPromedioDiario!.toStringAsFixed(0)}/d'
            : '--');
    final pasosPct = (pasosVal != null && umb.pasosMetaDiaria > 0)
        ? (pasosVal / umb.pasosMetaDiaria).clamp(0.0, 1.0)
        : 0.0;

    final alertasCount = resumen?.alertasActivas ?? 0;

    final fcUltimaHora = resumen?.fcUltimaUtc != null
        ? '${resumen!.fcUltimaUtc!.toLocal().hour.toString().padLeft(2, '0')}:'
          '${resumen.fcUltimaUtc!.toLocal().minute.toString().padLeft(2, '0')}'
        : null;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _kpiRichCard(
                label: 'Pulso último',
                value: fcText,
                icon: Icons.favorite_rounded,
                iconBg: const Color(0xFFF0FDFA),
                iconColor: const Color(0xFF0F766E),
                badgeText: fcVal != null ? fcBadge : null,
                badgeBg: fcBadgeBg,
                badgeFg: fcBadgeFg,
                footerLeft: fcUltimaHora != null
                    ? 'Toma: $fcUltimaHora'
                    : (resumen?.fcMinLpm != null && resumen?.fcMaxLpm != null
                        ? 'Obs: ${resumen!.fcMinLpm!.toInt()}–${resumen.fcMaxLpm!.toInt()}'
                        : 'Normal'),
                footerRight: '${umb.fcMinLpm.toInt()}–${umb.fcMaxLpm.toInt()} lpm',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _kpiRichCard(
                label: 'Sueño noche',
                value: suenoText,
                icon: Icons.bedtime_rounded,
                iconBg: const Color(0xFFE0F2FE),
                iconColor: const Color(0xFF0369A1),
                footerLeft: resumen?.suenoPromedioMin != null
                    ? 'Prom: ${(resumen!.suenoPromedioMin! / 60).toStringAsFixed(1)} h'
                    : 'Objetivo',
                footerRight: 'Meta: $suenoMetaH h',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _kpiRichCard(
                label: 'Pasos hoy',
                value: pasosText,
                icon: Icons.directions_walk_rounded,
                iconBg: const Color(0xFFEEF2FF),
                iconColor: const Color(0xFF4338CA),
                badgeText: '${(pasosPct * 100).round()}%',
                badgeBg: const Color(0xFFEEF2FF),
                badgeFg: const Color(0xFF4338CA),
                progress: pasosPct,
                footerLeft: resumen?.pasosPromedioDiario != null
                    ? 'Prom: ${resumen!.pasosPromedioDiario!.round()}/d'
                    : 'Meta diaria',
                footerRight: 'Meta: ${umb.pasosMetaDiaria}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).pushNamed('/mi-salud/alertas'),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: alertasCount > 0
                          ? const [Color(0xFFFFF1F2), Colors.white]
                          : const [Color(0xFFECFDF5), Colors.white],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: alertasCount > 0
                          ? const Color(0xFFFECDD3)
                          : const Color(0xFFA7F3D0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'ALERTAS ACTIVAS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: alertasCount > 0
                                    ? const Color(0xFF9F1239)
                                    : const Color(0xFF065F46),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: alertasCount > 0
                                  ? const Color(0xFFFFE4E6)
                                  : const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              alertasCount > 0
                                  ? Icons.notifications_active_rounded
                                  : Icons.verified_user_rounded,
                              size: 16,
                              color: alertasCount > 0
                                  ? const Color(0xFFBE123C)
                                  : const Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$alertasCount',
                        style: AppTypography.titleLarge.copyWith(
                          fontWeight: FontWeight.w800,
                          color: alertasCount > 0
                              ? const Color(0xFFBE123C)
                              : const Color(0xFF047857),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        alertasCount > 0
                            ? 'Toca para revisar →'
                            : 'Sin alertas pendientes',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: alertasCount > 0
                              ? const Color(0xFFBE123C)
                              : const Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _kpiRichCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    String? badgeText,
    Color? badgeBg,
    Color? badgeFg,
    double? progress,
    required String footerLeft,
    required String footerRight,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleLarge.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (badgeText != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: const Color(0xFFE2E8F0),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF4338CA),
                ),
              ),
            ),
          ] else
            const SizedBox(height: 8),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  footerLeft,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                footerRight,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: iconColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeartRateChartCard(ResumenBiometrico? resumen) {
    final umb = resumen?.umbrales ?? UmbralBiometrico();
    final horarias = (resumen?.seriesHorariasFc ?? const <SerieHorariaFc>[])
        .where((s) => s.fcPromedioLpm > 0)
        .toList();
    final diarias = (resumen?.seriesDiarias ?? const <SerieDiariaBiometrica>[])
        .where((s) => s.fcPromedioLpm != null && s.fcPromedioLpm! > 0)
        .toList();

    final usarHoras = _pulsoPorHora && horarias.isNotEmpty;
    final count = usarHoras ? horarias.length : diarias.length;

    final values = <double>[];
    if (usarHoras) {
      for (final h in horarias) {
        values.add(h.fcPromedioLpm);
      }
    } else {
      for (final d in diarias) {
        values.add(d.fcPromedioLpm!);
      }
    }

    double minY = 40;
    double maxY = 120;
    if (values.isNotEmpty) {
      final allVals = [...values, umb.fcMinLpm, umb.fcMaxLpm];
      final rawMin = allVals.reduce((a, b) => a < b ? a : b);
      final rawMax = allVals.reduce((a, b) => a > b ? a : b);
      minY = (((rawMin - 10) / 10).floor() * 10).clamp(30, 180).toDouble();
      maxY = (((rawMax + 10) / 10).ceil() * 10).clamp(80, 220).toDouble();
      if (maxY - minY < 20) maxY = minY + 20;
    }

    final yInterval = ((maxY - minY) / 4).ceilToDouble().clamp(10.0, 50.0);
    final xStep = count > 6 ? (count / 5).ceil() : 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.monitor_heart_rounded,
                color: Color(0xFF0F766E),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  usarHoras
                      ? 'Pulso cardíaco por hora (lpm)'
                      : 'Pulso promedio diario (lpm)',
                  style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDFA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF99F6E4)),
                ),
                child: Text(
                  '${umb.fcMinLpm.toInt()}–${umb.fcMaxLpm.toInt()} lpm',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F766E),
                  ),
                ),
              ),
            ],
          ),
          if (horarias.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Toca un punto para ver el detalle',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _modeChip(
                        label: 'Por hora',
                        selected: _pulsoPorHora,
                        onTap: () => setState(() => _pulsoPorHora = true),
                      ),
                      _modeChip(
                        label: 'Por día',
                        selected: !_pulsoPorHora,
                        onTap: () => setState(() => _pulsoPorHora = false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (count == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Sin lecturas de pulso en este período.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 205,
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY,
                  minX: count == 1 ? -0.5 : 0,
                  maxX: count == 1 ? 0.5 : (count - 1).toDouble(),
                  rangeAnnotations: RangeAnnotations(
                    horizontalRangeAnnotations: [
                      HorizontalRangeAnnotation(
                        y1: umb.fcMinLpm.clamp(minY, maxY),
                        y2: umb.fcMaxLpm.clamp(minY, maxY),
                        color: const Color(0xFF10B981).withValues(alpha: 0.09),
                      ),
                    ],
                  ),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: umb.fcMaxLpm,
                        color: const Color(0xFF0F766E).withValues(alpha: 0.45),
                        strokeWidth: 1,
                        dashArray: const [4, 4],
                      ),
                      HorizontalLine(
                        y: umb.fcMinLpm,
                        color: const Color(0xFF0F766E).withValues(alpha: 0.35),
                        strokeWidth: 1,
                        dashArray: const [4, 4],
                      ),
                      if (umb.fcCriticaMaxLpm <= maxY)
                        HorizontalLine(
                          y: umb.fcCriticaMaxLpm,
                          color: const Color(0xFFE11D48).withValues(alpha: 0.75),
                          strokeWidth: 1.2,
                          dashArray: const [5, 4],
                          label: HorizontalLineLabel(
                            show: true,
                            alignment: Alignment.topRight,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE11D48),
                            ),
                            labelResolver: (_) =>
                                'Crítico ${umb.fcCriticaMaxLpm.toInt()}',
                          ),
                        ),
                    ],
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: Color(0xFFE2E8F0),
                      strokeWidth: 1,
                      dashArray: [3, 3],
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    enabled: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => const Color(0xFF0F172A),
                      tooltipPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      getTooltipItems: (spots) => spots.map((s) {
                        final idx = s.x.round().clamp(0, count - 1);
                        if (usarHoras) {
                          final h = horarias[idx];
                          return LineTooltipItem(
                            '${_formatFechaCorta(h.fecha)} · ${h.hora}\n'
                            '${h.fcPromedioLpm.round()} lpm (${h.fcMinLpm.round()}–${h.fcMaxLpm.round()})',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                        } else {
                          final d = diarias[idx];
                          final rango = (d.fcMinLpm != null && d.fcMaxLpm != null)
                              ? ' (${d.fcMinLpm!.round()}–${d.fcMaxLpm!.round()})'
                              : '';
                          return LineTooltipItem(
                            '${_formatFechaCorta(d.fecha)}\n'
                            '${d.fcPromedioLpm!.round()} lpm$rango',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                        }
                      }).toList(),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 36,
                        interval: yInterval,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            val.toInt().toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (val != idx.toDouble() || idx < 0 || idx >= count) {
                            return const SizedBox.shrink();
                          }
                          final show = idx == 0 ||
                              idx == count - 1 ||
                              idx % xStep == 0;
                          if (!show) return const SizedBox.shrink();
                          final label = usarHoras
                              ? horarias[idx].hora
                              : _formatFechaCorta(diarias[idx].fecha);
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              label,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: const Border(
                      bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: count > 2,
                      curveSmoothness: 0.25,
                      color: const Color(0xFF0F766E),
                      barWidth: 2.8,
                      isStrokeCapRound: true,
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF0F766E).withValues(alpha: 0.22),
                            const Color(0xFF0F766E).withValues(alpha: 0.01),
                          ],
                        ),
                      ),
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, _, _, _) {
                          Color dotColor = const Color(0xFF0F766E);
                          if (spot.y >= umb.fcCriticaMaxLpm ||
                              spot.y < umb.fcMinLpm - 10) {
                            dotColor = const Color(0xFFE11D48);
                          } else if (spot.y > umb.fcMaxLpm ||
                              spot.y < umb.fcMinLpm) {
                            dotColor = const Color(0xFFD97706);
                          }
                          return FlDotCirclePainter(
                            radius: count > 14 ? 3.2 : 4.5,
                            color: dotColor,
                            strokeWidth: 1.8,
                            strokeColor: Colors.white,
                          );
                        },
                      ),
                      spots: [
                        for (var i = 0; i < count; i++)
                          FlSpot(
                            i.toDouble(),
                            usarHoras
                                ? horarias[i].fcPromedioLpm
                                : diarias[i].fcPromedioLpm!,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 8,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Text(
                      'Zona normal',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Crítico: ≥ ${umb.fcCriticaMaxLpm.toInt()} lpm',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFE11D48),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0F766E) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildSleepChartCard(ResumenBiometrico? resumen) {
    final umb = resumen?.umbrales ?? UmbralBiometrico();
    final metaH = double.parse((umb.suenoMinMinutos / 60).toStringAsFixed(1));
    final series = (resumen?.seriesDiarias ?? const <SerieDiariaBiometrica>[])
        .where((s) => s.suenoMinutos != null && s.suenoMinutos! > 0)
        .toList();

    double maxY = 8;
    if (series.isNotEmpty) {
      final maxData = series
          .map((s) => s.suenoMinutos! / 60.0)
          .reduce((a, b) => a > b ? a : b);
      final top = maxData > metaH ? maxData : metaH;
      maxY = (((top + 1) / 2).ceil() * 2).clamp(8, 16).toDouble();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bedtime_rounded,
                color: Color(0xFF0369A1),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sueño nocturno (horas)',
                  style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBAE6FD)),
                ),
                child: Text(
                  'Meta: ${metaH.toStringAsFixed(1)} h',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0369A1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (series.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Sin registros de sueño en este período.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 185,
              child: BarChart(
                BarChartData(
                  minY: 0,
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: metaH,
                        color: const Color(0xFF0F766E),
                        strokeWidth: 1.4,
                        dashArray: const [5, 4],
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topRight,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F766E),
                          ),
                          labelResolver: (_) => 'Meta ${metaH.toStringAsFixed(1)}h',
                        ),
                      ),
                    ],
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 2,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: Color(0xFFE2E8F0),
                      strokeWidth: 1,
                      dashArray: [3, 3],
                    ),
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => const Color(0xFF0F172A),
                      getTooltipItem: (group, _, rod, _) {
                        final item = series[group.x.toInt()];
                        final cumple = rod.toY >= metaH;
                        return BarTooltipItem(
                          '${_formatFechaCorta(item.fecha)}\n'
                          '${rod.toY.toStringAsFixed(1)} h · ${cumple ? 'Meta cumplida' : 'Bajo meta'}',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      },
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: const Border(
                      bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        interval: 2,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            '${val.toInt()}h',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= series.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _formatFechaCorta(series[idx].fecha),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < series.length; i++) ...[
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: double.parse(
                              (series[i].suenoMinutos! / 60).toStringAsFixed(1),
                            ),
                            width: series.length <= 4 ? 26 : 16,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: (series[i].suenoMinutos! / 60) >= metaH
                                  ? const [Color(0xFF0284C7), Color(0xFF003667)]
                                  : const [Color(0xFFF59E0B), Color(0xFFD97706)],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _legendDot(const Color(0xFF0284C7), 'Cumple meta'),
                const SizedBox(width: 14),
                _legendDot(const Color(0xFFF59E0B), 'Bajo meta'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepsChartCard(ResumenBiometrico? resumen) {
    final umb = resumen?.umbrales ?? UmbralBiometrico();
    final metaPasos = umb.pasosMetaDiaria.toDouble();
    final series = (resumen?.seriesDiarias ?? const <SerieDiariaBiometrica>[])
        .where((s) => s.pasosTotal != null && s.pasosTotal! > 0)
        .toList();

    double maxY = metaPasos > 2000 ? metaPasos : 6000;
    if (series.isNotEmpty) {
      final maxData = series
          .map((s) => s.pasosTotal!)
          .reduce((a, b) => a > b ? a : b);
      final top = maxData > metaPasos ? maxData : metaPasos;
      maxY = (((top + 1000) / 2000).ceil() * 2000).toDouble();
    }
    final yInterval = (maxY / 4).ceilToDouble();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.directions_walk_rounded,
                color: Color(0xFF4338CA),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Actividad diaria (pasos)',
                  style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFC7D2FE)),
                ),
                child: Text(
                  'Meta: ${umb.pasosMetaDiaria}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4338CA),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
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
          else ...[
            SizedBox(
              height: 185,
              child: BarChart(
                BarChartData(
                  minY: 0,
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (metaPasos > 0 && metaPasos <= maxY)
                        HorizontalLine(
                          y: metaPasos,
                          color: const Color(0xFF0F766E),
                          strokeWidth: 1.4,
                          dashArray: const [5, 4],
                          label: HorizontalLineLabel(
                            show: true,
                            alignment: Alignment.topRight,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F766E),
                            ),
                            labelResolver: (_) => 'Meta ${umb.pasosMetaDiaria}',
                          ),
                        ),
                    ],
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: Color(0xFFE2E8F0),
                      strokeWidth: 1,
                      dashArray: [3, 3],
                    ),
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => const Color(0xFF0F172A),
                      getTooltipItem: (group, _, rod, _) {
                        final item = series[group.x.toInt()];
                        return BarTooltipItem(
                          '${_formatFechaCorta(item.fecha)}\n'
                          '${rod.toY.round()} pasos',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      },
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: const Border(
                      bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        interval: yInterval,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            val >= 1000
                                ? '${(val / 1000).toStringAsFixed(val % 1000 == 0 ? 0 : 1)}k'
                                : val.toInt().toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= series.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _formatFechaCorta(series[idx].fecha),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569),
                              ),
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
                            width: series.length <= 4 ? 26 : 16,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: (series[i].pasosTotal ?? 0) >= metaPasos
                                  ? const [Color(0xFF10B981), Color(0xFF0F766E)]
                                  : const [Color(0xFF6366F1), Color(0xFF3730A3)],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _legendDot(const Color(0xFF10B981), 'Meta alcanzada'),
                const SizedBox(width: 14),
                _legendDot(const Color(0xFF6366F1), 'En progreso'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
