class TriageResponse {
  final int nivel;
  final String color;
  final String descripcionNivel;
  final int tiempoAtencionMaxMin;
  final List<String> posiblesCausas;
  final List<String> recomendaciones;
  final String motivoClasificacion;
  final Map<String, dynamic>? biometriaUsada;
  final String aviso;

  TriageResponse({
    required this.nivel,
    required this.color,
    required this.descripcionNivel,
    required this.tiempoAtencionMaxMin,
    required this.posiblesCausas,
    required this.recomendaciones,
    required this.motivoClasificacion,
    this.biometriaUsada,
    required this.aviso,
  });

  factory TriageResponse.fromJson(Map<String, dynamic> json) {
    return TriageResponse(
      nivel: (json['nivel'] as num).toInt(),
      color: json['color']?.toString() ?? 'Azul',
      descripcionNivel: json['descripcion_nivel']?.toString() ?? '',
      tiempoAtencionMaxMin:
          (json['tiempo_atencion_max_min'] as num?)?.toInt() ?? 240,
      posiblesCausas: List<String>.from(json['posibles_causas'] ?? const []),
      recomendaciones: List<String>.from(json['recomendaciones'] ?? const []),
      motivoClasificacion: json['motivo_clasificacion']?.toString() ?? '',
      biometriaUsada: json['biometria_usada'] is Map
          ? Map<String, dynamic>.from(json['biometria_usada'] as Map)
          : null,
      aviso: json['aviso']?.toString() ??
          'Orientación preliminar, no sustituye una evaluación médica.',
    );
  }
}
