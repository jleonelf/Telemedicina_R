import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { environment } from '../../../environments/environment';
import { ResumenBiometricoOut } from '../models/wearable.models';
import { WearableService } from './wearable.service';

describe('WearableService (RPM)', () => {
  let service: WearableService;
  let http: HttpTestingController;
  const baseUrl = `${environment.apiUrl}/api/v1/wearables`;

  const resumenMock: ResumenBiometricoOut = {
    id_paciente: 1,
    dias: 7,
    vinculacion: {
      id_dispositivo: 10,
      id_clinica: 1,
      id_paciente: 1,
      canal: 'HEALTH_CONNECT',
      modelo_dispositivo: 'Xiaomi Redmi Band 4',
      app_fuente_nombre: 'Zepp Life',
      consentimiento_otorgado: true,
      fecha_consentimiento: '2026-12-06T10:00:00Z',
      estado: 'ACTIVO',
      ultima_sincronizacion_utc: '2026-12-06T13:09:32Z',
    },
    umbrales: {
      id_umbral: 1,
      id_clinica: 1,
      id_paciente: 1,
      fc_min_lpm: 50,
      fc_max_lpm: 105,
      fc_critica_max_lpm: 130,
      sueno_min_minutos: 240,
      dias_sueno_bajo_consecutivos: 3,
      pasos_meta_diaria: 6000,
    },
    fc_ultima_lpm: 81,
    fc_promedio_lpm: 68,
    fc_min_lpm: 48,
    fc_max_lpm: 106,
    sueno_promedio_min: 383,
    sueno_ultima_noche_min: 384,
    pasos_promedio_diario: 8500,
    pasos_hoy: 826,
    alertas_activas: 2,
    alertas_recientes: [],
    series_diarias: [],
  };

  beforeEach(() => {
    TestBed.resetTestingModule();
    TestBed.configureTestingModule({
      providers: [provideHttpClient(), provideHttpClientTesting(), WearableService],
    });
    service = TestBed.inject(WearableService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => {
    if (http) http.verify();
    TestBed.resetTestingModule();
  });

  it('getMiResumen() consulta /mi-resumen con parámetro dias', () => {
    service.getMiResumen(30).subscribe((res) => {
      expect(res.id_paciente).toBe(1);
      expect(res.fc_ultima_lpm).toBe(81);
    });

    const req = http.expectOne(`${baseUrl}/mi-resumen?dias=30`);
    expect(req.request.method).toBe('GET');
    req.flush(resumenMock);
  });

  it('getResumenPaciente() consulta /pacientes/:id/resumen', () => {
    service.getResumenPaciente(7, 7).subscribe((res) => {
      expect(res.vinculacion?.modelo_dispositivo).toBe('Xiaomi Redmi Band 4');
    });

    const req = http.expectOne(`${baseUrl}/pacientes/7/resumen?dias=7`);
    expect(req.request.method).toBe('GET');
    req.flush(resumenMock);
  });

  it('actualizarUmbralesPaciente() envía PUT a /pacientes/:id/umbrales', () => {
    const payload = {
      fc_min_lpm: 55,
      fc_max_lpm: 110,
      fc_critica_max_lpm: 135,
      sueno_min_minutos: 300,
      dias_sueno_bajo_consecutivos: 2,
      pasos_meta_diaria: 7000,
    };

    service.actualizarUmbralesPaciente(7, payload).subscribe((res) => {
      expect(res.fc_min_lpm).toBe(55);
    });

    const req = http.expectOne(`${baseUrl}/pacientes/7/umbrales`);
    expect(req.request.method).toBe('PUT');
    expect(req.request.body).toEqual(payload);
    req.flush({ ...resumenMock.umbrales, ...payload });
  });

  it('actualizarEstadoAlerta() envía PATCH a /alertas/:id/estado', () => {
    service.actualizarEstadoAlerta(12, 'RECONOCIDA').subscribe((res) => {
      expect(res.estado).toBe('RECONOCIDA');
    });

    const req = http.expectOne(`${baseUrl}/alertas/12/estado`);
    expect(req.request.method).toBe('PATCH');
    expect(req.request.body).toEqual({ estado: 'RECONOCIDA' });
    req.flush({
      id_alerta: 12,
      id_clinica: 1,
      id_paciente: 1,
      tipo_alerta: 'FC_ALTA',
      severidad: 'ADVERTENCIA',
      estado: 'RECONOCIDA',
      titulo: 'Pulso elevado',
      descripcion: 'FC 106 lpm',
      valor_detectado: 106,
      umbral_referencia: 105,
      created_at: '2026-12-06T12:00:00Z',
    });
  });

  it('syncLecturas() envía POST a /sync con lote idempotente', () => {
    const payload = {
      modelo_dispositivo: 'Registro Manual Web',
      app_fuente_nombre: 'Portal Web Paciente',
      canal: 'MANUAL' as const,
      lecturas: [
        {
          tipo_metrica: 'HEART_RATE' as const,
          valor_numerico: 76,
          unidad: 'lpm',
          inicio_utc: '2026-12-06T12:00:00Z',
          fin_utc: '2026-12-06T12:01:00Z',
          fuente_canal: 'MANUAL' as const,
        },
      ],
    };

    service.syncLecturas(payload).subscribe((res) => {
      expect(res.insertadas).toBe(1);
      expect(res.duplicadas).toBe(0);
    });

    const req = http.expectOne(`${baseUrl}/sync`);
    expect(req.request.method).toBe('POST');
    expect(req.request.body).toEqual(payload);
    req.flush({
      insertadas: 1,
      duplicadas: 0,
      total_recibidas: 1,
      alertas_generadas: [],
      ultima_sincronizacion_utc: '2026-12-06T12:01:00Z',
    });
  });
});
