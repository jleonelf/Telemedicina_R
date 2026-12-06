import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:mobile_telemedicina/core/theme/app_colors.dart';
import 'package:mobile_telemedicina/features/wearables/presentation/providers/wearable_provider.dart';
import '../../data/models/triage_model.dart';
import '../../data/services/triage_service.dart';

class TriagePage extends StatefulWidget {
  const TriagePage({super.key});

  @override
  State<TriagePage> createState() => _TriagePageState();
}

class _TriagePageState extends State<TriagePage> {
  final TriageService _triageService = TriageService();
  final _consultaController = TextEditingController();

  String? _motivo;
  int _intensidadDolor = 1;
  String? _tiempoEvolucion;
  final List<String> _signosAlarma = [];
  final List<File> _archivos = [];
  bool _incluirBiometria = false;
  bool _biometriaAutoSet = false;

  bool _loadingPreliminar = false;
  bool _loadingIA = false;
  TriageResponse? _resultado;

  final List<String> _motivos = [
    'Fiebre alta',
    'Dolor agudo',
    'Traumatismo / Golpe',
    'Dificultad respiratoria',
    'Erupción cutánea',
    'Mareo / Vértigo',
    'Otro motivo',
  ];

  final List<String> _tiempos = [
    'Menos de 2 horas',
    'Hoy / Pocas horas',
    '24 - 48 horas',
    'Más de 3 días',
  ];

  final List<String> _signosList = [
    'Dificultad o mucho esfuerzo para respirar',
    'Dolor fuerte en el pecho que no se pasa',
    'Fiebre muy alta que no baja con medicamentos',
    'Sangrado abundante que no se detiene',
    'Confusión, mareos fuertes o hablar raro',
    'Debilidad, pérdida de fuerza o parálisis de repente',
    'Vómitos constantes o no poder tomar líquidos',
    'Golpe fuerte en la cabeza o pérdida de conocimiento',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final wp = context.read<WearableProvider>();
        await wp.cargarResumen(dias: 7);
        if (mounted && !_biometriaAutoSet && wp.tieneDatosRecientes48h) {
          setState(() {
            _incluirBiometria = true;
            _biometriaAutoSet = true;
          });
        }
      } catch (_) {
        // En pruebas aisladas sin WearableProvider no bloquea la pantalla.
      }
    });
  }

  bool get _hasGraveSigns => _signosAlarma.isNotEmpty;

  void _toggleSigno(String signo) {
    setState(() {
      if (_signosAlarma.contains(signo)) {
        _signosAlarma.remove(signo);
      } else {
        _signosAlarma.add(signo);
      }
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      _addFile(File(pickedFile.path));
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null && result.files.single.path != null) {
      _addFile(File(result.files.single.path!));
    }
  }

  void _addFile(File file) {
    if (_archivos.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Máximo 5 archivos permitidos')),
      );
      return;
    }
    if (file.lengthSync() > 10 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El archivo excede 10MB')),
      );
      return;
    }
    setState(() {
      _archivos.add(file);
    });
  }

  void _removeFile(int index) {
    setState(() {
      _archivos.removeAt(index);
    });
  }

  Map<String, dynamic> _getFormData() {
    return {
      'motivo': _motivo ?? '',
      'intensidad_dolor': _intensidadDolor,
      'tiempo_evolucion': _tiempoEvolucion ?? '',
      'signos_alarma': _signosAlarma,
      'consulta_directa': _consultaController.text,
      'incluir_biometria': _incluirBiometria,
    };
  }

  Future<void> _calcularPreliminar() async {
    if (_motivo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleccione un motivo')),
      );
      return;
    }
    setState(() => _loadingPreliminar = true);
    try {
      final res = await _triageService.calcularPreliminar(_getFormData());
      if (!mounted) return;
      setState(() => _resultado = res);
      _showResultDialog(res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPreliminar = false);
    }
  }

  Future<void> _analizarIA() async {
    if (_motivo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleccione un motivo')),
      );
      return;
    }
    if (_consultaController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Describa sus síntomas')),
      );
      return;
    }
    setState(() => _loadingIA = true);
    try {
      final res = await _triageService.analizarIA(_getFormData(), _archivos);
      if (!mounted) return;
      setState(() => _resultado = res);
      _showResultDialog(res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingIA = false);
    }
  }

  Color _getColor(String colorName) {
    switch (colorName.toLowerCase()) {
      case 'rojo':
        return Colors.red;
      case 'naranja':
        return Colors.orange;
      case 'amarillo':
        return Colors.yellow;
      case 'verde':
        return Colors.green;
      case 'azul':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  void _irATeleconsultaPrioritaria() {
    Navigator.of(context).pushNamed('/especialistas');
  }

  Widget _buildBiometriaBadge(Map<String, dynamic> bio) {
    final fc = bio['fc_ultima_lpm'] ?? bio['fc_max_lpm'];
    final sueno = bio['sueno_ultima_noche_min'];
    final pasos = bio['pasos_48h'];
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.tealAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.watch_rounded, color: AppColors.tealAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Biometría 48h incluida: FC ${fc ?? '--'} lpm • Sueño ${sueno ?? '--'} min • Pasos ${pasos ?? '--'}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _showResultDialog(TriageResponse res) {
    final esPrioritario = res.nivel <= 3;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: Row(
          children: [
            Icon(Icons.circle, color: _getColor(res.color)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'NIVEL ${res.nivel}: ${res.color.toUpperCase()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                res.descripcionNivel,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Text(
                'Tiempo de atención: ${res.tiempoAtencionMaxMin == 0 ? "Inmediato" : "Menos de ${res.tiempoAtencionMaxMin} minutos"}',
                style: const TextStyle(
                  color: Colors.tealAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (res.biometriaUsada != null)
                _buildBiometriaBadge(res.biometriaUsada!),
              const SizedBox(height: 16),
              if (res.posiblesCausas.isNotEmpty) ...[
                const Text(
                  'Análisis detallado:',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                ...res.posiblesCausas.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('- $c', style: const TextStyle(color: Colors.white70)),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                res.aviso,
                style: const TextStyle(
                  color: Colors.white54,
                  fontStyle: FontStyle.italic,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            child: const Text('Cerrar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (esPrioritario) {
                _irATeleconsultaPrioritaria();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Evaluación registrada')),
                );
              }
            },
            icon: const Icon(Icons.video_call_rounded),
            label: Text(
              esPrioritario
                  ? 'Agendar teleconsulta prioritaria'
                  : 'Conectar con Guardia',
            ),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
          ),
        ],
      ),
    );
  }

  Widget _buildWearableSwitchCard() {
    WearableProvider? wp;
    try {
      wp = context.watch<WearableProvider>();
    } catch (_) {
      wp = null;
    }
    final resumen = wp?.resumen;
    final hayDatos = wp?.tieneDatosRecientes48h ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            key: const Key('triage_incluir_biometria_switch'),
            contentPadding: EdgeInsets.zero,
            value: _incluirBiometria,
            title: const Text(
              'Incluir datos recientes de mi pulsera (últimas 48h)',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            subtitle: Text(
              hayDatos
                  ? 'Pulso: ${resumen?.fcUltimaLpm?.toStringAsFixed(0) ?? '--'} lpm • '
                    'Sueño: ${resumen?.suenoUltimaNocheMin?.toStringAsFixed(0) ?? '--'} min • '
                    'Pasos: ${resumen?.pasosHoy?.toStringAsFixed(0) ?? '--'}'
                  : 'Sin lecturas recientes sincronizadas',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            onChanged: (v) => setState(() => _incluirBiometria = v),
          ),
          if (!hayDatos)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/mi-salud'),
                icon: const Icon(Icons.watch_rounded, size: 16),
                label: const Text('Sincronizar en Mi Salud / Pulsera'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Triaje y Urgencias')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_hasGraveSigns)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red[700],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning, color: Colors.white),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Protocolo Crítico Inmediato. Llame al 3332222.',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            _buildWearableSwitchCard(),

            const Text(
              '1. Motivo principal',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 8,
              children: _motivos
                  .map(
                    (m) => ChoiceChip(
                      label: Text(m),
                      selected: _motivo == m,
                      onSelected: (val) => setState(() => _motivo = val ? m : null),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),

            Text(
              '2. Intensidad del Dolor: $_intensidadDolor/10',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Slider(
              value: _intensidadDolor.toDouble(),
              min: 1,
              max: 10,
              divisions: 9,
              onChanged: (val) => setState(() => _intensidadDolor = val.toInt()),
            ),
            const SizedBox(height: 16),

            const Text(
              '3. Tiempo de evolución',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 8,
              children: _tiempos
                  .map(
                    (t) => ChoiceChip(
                      label: Text(t),
                      selected: _tiempoEvolucion == t,
                      onSelected: (val) =>
                          setState(() => _tiempoEvolucion = val ? t : null),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),

            const Text(
              '4. Signos de alarma',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            ..._signosList.map(
              (s) => CheckboxListTile(
                title: Text(s, style: const TextStyle(fontSize: 14)),
                value: _signosAlarma.contains(s),
                onChanged: (_) => _toggleSigno(s),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              '5. Consulta directa',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            TextField(
              controller: _consultaController,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'Describa sus síntomas...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            Text(
              '6. Evidencia clínica (${_archivos.length}/5)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.image),
                  label: const Text('Foto'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _pickFile,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('PDF'),
                ),
              ],
            ),
            ..._archivos.asMap().entries.map(
              (e) => ListTile(
                leading: const Icon(Icons.insert_drive_file),
                title: Text(
                  e.value.path.split('/').last,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => _removeFile(e.key),
                ),
              ),
            ),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _loadingPreliminar ? null : _calcularPreliminar,
                    child: _loadingPreliminar
                        ? const CircularProgressIndicator()
                        : const Text('Preliminar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _loadingIA ? null : _analizarIA,
                    child: _loadingIA
                        ? const CircularProgressIndicator()
                        : const Text('Analizar IA'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            if (_resultado != null)
              Card(
                color: Colors.blueGrey[900],
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Clasificación Estimada',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.circle, color: _getColor(_resultado!.color)),
                          const SizedBox(width: 8),
                          Text(
                            'NIVEL ${_resultado!.nivel}: ${_resultado!.color.toUpperCase()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _resultado!.descripcionNivel,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tiempo estimado: < ${_resultado!.tiempoAtencionMaxMin} min',
                        style: const TextStyle(color: Colors.tealAccent),
                      ),
                      if (_resultado!.biometriaUsada != null)
                        _buildBiometriaBadge(_resultado!.biometriaUsada!),
                      const SizedBox(height: 8),
                      if (_resultado!.posiblesCausas.isNotEmpty) ...[
                        const Text(
                          'Causas posibles:',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        ..._resultado!.posiblesCausas.map(
                          (c) => Text('- $c', style: const TextStyle(color: Colors.white70)),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        _resultado!.aviso,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontStyle: FontStyle.italic,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _resultado!.nivel <= 3
                              ? _irATeleconsultaPrioritaria
                              : () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Enviado a guardia exitosamente'),
                                    ),
                                  );
                                },
                          icon: const Icon(Icons.video_call_rounded),
                          label: Text(
                            _resultado!.nivel <= 3
                                ? 'Agendar teleconsulta prioritaria'
                                : 'Conectar con Guardia',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
