import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mobile_telemedicina/core/config/api_config.dart';
import 'package:mobile_telemedicina/core/network/api_client.dart';
import '../models/triage_model.dart';

class TriageService {
  final ApiClient _apiClient;

  TriageService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<TriageResponse> calcularPreliminar(Map<String, dynamic> data) async {
    final response = await _apiClient.post(
      ApiConfig.triagePreliminarUrl,
      body: data,
    );
    return TriageResponse.fromJson(_ensureJsonMap(response));
  }

  Future<TriageResponse> analizarIA(
    Map<String, dynamic> data,
    List<File> files,
  ) async {
    final fields = <String, String>{
      'motivo': (data['motivo'] ?? '').toString(),
      'intensidad_dolor': (data['intensidad_dolor'] ?? 1).toString(),
      'tiempo_evolucion': (data['tiempo_evolucion'] ?? '').toString(),
      'signos_alarma': jsonEncode(data['signos_alarma'] ?? const <String>[]),
      'consulta_directa': (data['consulta_directa'] ?? '').toString(),
      'incluir_biometria': (data['incluir_biometria'] == true).toString(),
    };

    final multipartFiles = <http.MultipartFile>[];
    for (final file in files) {
      multipartFiles.add(
        await http.MultipartFile.fromPath(
          'evidencia',
          file.path,
          contentType: _resolveMediaType(file.path),
        ),
      );
    }

    final response = await _apiClient.postMultipart(
      ApiConfig.triageAnalizarUrl,
      fields: fields,
      files: multipartFiles,
      timeout: ApiConfig.downloadTimeoutDuration,
    );
    return TriageResponse.fromJson(_ensureJsonMap(response));
  }

  Future<void> derivarGuardia(int id) async {
    await _apiClient.post(ApiConfig.triageDerivarUrl(id));
  }

  MediaType? _resolveMediaType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      return MediaType('image', 'jpeg');
    }
    if (lower.endsWith('.png')) {
      return MediaType('image', 'png');
    }
    if (lower.endsWith('.pdf')) {
      return MediaType('application', 'pdf');
    }
    return null;
  }

  Map<String, dynamic> _ensureJsonMap(dynamic response) {
    if (response is Map<String, dynamic>) {
      return response;
    }
    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }
    throw const FormatException('Respuesta inválida del servidor de triaje');
  }
}
