import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/wearable_models.dart';
import '../providers/wearable_provider.dart';

class WearableAlertsScreen extends StatefulWidget {
  const WearableAlertsScreen({super.key});

  @override
  State<WearableAlertsScreen> createState() => _WearableAlertsScreenState();
}

class _WearableAlertsScreenState extends State<WearableAlertsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<WearableProvider>().cargarAlertas();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WearableProvider>();
    final alertas = provider.alertas;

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
        title: const Text('Alertas Biométricas'),
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.cargarAlertas(),
        child: provider.isLoading && alertas.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : alertas.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 120),
                      Icon(
                        Icons.verified_user_outlined,
                        size: 56,
                        color: AppColors.success,
                      ),
                      SizedBox(height: 12),
                      Center(
                        child: Text(
                          'No tienes alertas biométricas registradas.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: alertas.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) =>
                        _buildAlertCard(ctx, provider, alertas[idx]),
                  ),
      ),
    );
  }

  Widget _buildAlertCard(
    BuildContext context,
    WearableProvider provider,
    AlertaBiometrica alerta,
  ) {
    final esCritica = alerta.severidad == 'CRITICA';
    final badgeColor = esCritica ? AppColors.error : AppColors.warning;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: esCritica
              ? AppColors.error.withValues(alpha: 0.4)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  alerta.severidad,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  alerta.estado,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                alerta.createdAt.toLocal().toString().substring(0, 16),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            alerta.titulo,
            style: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            alerta.descripcion,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          Text(
            'Detectado: ${alerta.valorDetectado.toStringAsFixed(1)} | Umbral: ${alerta.umbralReferencia.toStringAsFixed(1)}',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (alerta.estado == 'ACTIVA')
                OutlinedButton(
                  onPressed: () =>
                      provider.actualizarEstadoAlerta(alerta.idAlerta, 'RECONOCIDA'),
                  child: const Text('Reconocer'),
                ),
              if (alerta.estado != 'RESUELTA')
                OutlinedButton(
                  onPressed: () =>
                      provider.actualizarEstadoAlerta(alerta.idAlerta, 'RESUELTA'),
                  child: const Text('Resolver'),
                ),
              ElevatedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed('/especialistas'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.video_call_rounded, size: 18),
                label: const Text('Agendar teleconsulta prioritaria'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
