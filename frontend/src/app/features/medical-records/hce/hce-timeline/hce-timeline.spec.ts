import { describe, it, expect, beforeEach, vi } from 'vitest';
import { Injector, runInInjectionContext, signal, type DestroyableInjector } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { of } from 'rxjs';
import { HceService } from '../../../../core/services/hce.service';
import { PatientService } from '../../../../core/services/patient.service';
import { AuthService } from '../../../../core/services/auth.service';
import { WearableService } from '../../../../core/services/wearable.service';
import type { ConsultaResponse } from '../../../../core/models/hce.models';
import type { ResumenBiometricoOut } from '../../../../core/models/wearable.models';
import { HceTimeline } from './hce-timeline';

function consultaBase(idConsulta: number): ConsultaResponse {
  return {
    id_consulta: idConsulta,
    id_clinica: 1,
    id_historia: 1,
    id_cita: 1,
    id_medico: 3,
    motivo_consulta: 'Control',
    sintomas: 'Síntomas registrados',
    evolucion: 'Evolución registrada',
    plan_medico: 'Plan registrado',
    fecha_consulta: '2026-01-01',
    diagnosticos: [],
  };
}

describe('HceTimeline acción Emitir receta (CU16 hallazgo 4)', () => {
  const routerMock = { navigate: vi.fn(), url: '/' };
  const routeMock = { snapshot: { paramMap: { get: vi.fn(() => '7') } } };
  const hceServiceMock = {
    historiaActual: signal(null),
    isLoading: signal(false),
    errorMessage: signal(null),
    getHistoriaClinica: vi.fn(() => of(null)),
  };
  const patientServiceMock = {
    selectedPatient: signal(null),
    getPatientById: vi.fn(() => of(null)),
    getMyProfile: vi.fn(() => of(null)),
  };
  const authMock = { isDoctor: vi.fn(() => true), isPaciente: vi.fn(() => false) };
  let injector: DestroyableInjector;

  function create(): HceTimeline {
    injector = Injector.create({
      providers: [
        { provide: ActivatedRoute, useValue: routeMock },
        { provide: Router, useValue: routerMock },
        { provide: HceService, useValue: hceServiceMock },
        { provide: PatientService, useValue: patientServiceMock },
        { provide: AuthService, useValue: authMock },
      ],
    });
    return runInInjectionContext(injector, () => new HceTimeline());
  }

  beforeEach(() => {
    vi.clearAllMocks();
    authMock.isDoctor.mockReturnValue(true);
    authMock.isPaciente.mockReturnValue(false);
  });

  it('médico navega a emitir con IDs del recurso cargado', () => {
    const comp = create();
    comp.ngOnInit();
    expect(comp.idPaciente()).toBe(7);
    const consulta = consultaBase(45);
    expect(comp.puedeEmitirReceta(consulta)).toBe(true);
    comp.emitirReceta(consulta);
    expect(routerMock.navigate).toHaveBeenCalledWith(['/recetas/emitir'], {
      queryParams: { id_consulta: 45, id_paciente: 7 },
    });
    injector.destroy();
  });

  it('dentro de /admin navega a /admin/recetas/emitir (conserva el panel)', () => {
    routerMock.url = '/admin/pacientes/7/hce';
    const comp = create();
    comp.ngOnInit();
    comp.emitirReceta(consultaBase(45));
    expect(routerMock.navigate).toHaveBeenCalledWith(['/admin/recetas/emitir'], {
      queryParams: { id_consulta: 45, id_paciente: 7 },
    });
    routerMock.url = '/';
    injector.destroy();
  });

  it('no médico no ve ni ejecuta la acción', () => {
    authMock.isDoctor.mockReturnValue(false);
    const comp = create();
    comp.ngOnInit();
    expect(comp.puedeEmitirReceta(consultaBase(45))).toBe(false);
    comp.emitirReceta(consultaBase(45));
    expect(routerMock.navigate).not.toHaveBeenCalled();
    injector.destroy();
  });

  it('no aparece si falta consulta o paciente válido', () => {
    const comp = create();
    comp.ngOnInit();
    expect(comp.puedeEmitirReceta(consultaBase(0))).toBe(false);
    comp.idPaciente.set(0);
    expect(comp.puedeEmitirReceta(consultaBase(45))).toBe(false);
    comp.emitirReceta(consultaBase(45));
    expect(routerMock.navigate).not.toHaveBeenCalled();
    injector.destroy();
  });

  it('paciente carga su perfil por /me en vez del detalle por ID (evita 403)', () => {
    authMock.isPaciente.mockReturnValue(true);
    const comp = create();
    comp.ngOnInit();
    expect(patientServiceMock.getMyProfile).toHaveBeenCalled();
    expect(patientServiceMock.getPatientById).not.toHaveBeenCalled();
    injector.destroy();
  });
});

describe('HceTimeline Panel RPM Wearable', () => {
  const routerMock = { navigate: vi.fn(), url: '/admin/pacientes/7/hce' };
  const routeMock = { snapshot: { paramMap: { get: vi.fn(() => '7') } } };
  const hceServiceMock = {
    historiaActual: signal(null),
    isLoading: signal(false),
    errorMessage: signal(null),
    getHistoriaClinica: vi.fn(() => of(null)),
  };
  const patientServiceMock = {
    selectedPatient: signal(null),
    getPatientById: vi.fn(() => of(null)),
    getMyProfile: vi.fn(() => of(null)),
  };
  const authMock = { isDoctor: vi.fn(() => true), isPaciente: vi.fn(() => false) };
  const resumenMock: ResumenBiometricoOut = {
    id_paciente: 7,
    dias: 7,
    vinculacion: null,
    umbrales: {
      id_umbral: 1,
      id_clinica: 1,
      id_paciente: 7,
      fc_min_lpm: 50,
      fc_max_lpm: 105,
      fc_critica_max_lpm: 130,
      sueno_min_minutos: 240,
      dias_sueno_bajo_consecutivos: 3,
      pasos_meta_diaria: 6000,
    },
    fc_ultima_lpm: 81,
    alertas_activas: 1,
    alertas_recientes: [
      {
        id_alerta: 5,
        id_clinica: 1,
        id_paciente: 7,
        tipo_alerta: 'FC_ALTA',
        severidad: 'ADVERTENCIA',
        estado: 'ACTIVA',
        titulo: 'Pulso elevado',
        descripcion: 'FC 106 lpm',
        valor_detectado: 106,
        umbral_referencia: 105,
        created_at: '2026-12-06T12:00:00Z',
      },
    ],
    series_diarias: [
      { fecha: '2026-12-06', fc_promedio_lpm: 72, sueno_minutos: 384, pasos_total: 826 },
    ],
  };
  const wearableMock = {
    getMiResumen: vi.fn(() => of(resumenMock)),
    getResumenPaciente: vi.fn(() => of(resumenMock)),
    actualizarEstadoAlerta: vi.fn((idAlerta: number, estado: string) =>
      of({ ...resumenMock.alertas_recientes[0], id_alerta: idAlerta, estado }),
    ),
    actualizarUmbralesPaciente: vi.fn((_id: number, payload: unknown) =>
      of({ ...resumenMock.umbrales, ...(payload as object) }),
    ),
  };
  let injector: DestroyableInjector;

  function create(): HceTimeline {
    injector = Injector.create({
      providers: [
        { provide: ActivatedRoute, useValue: routeMock },
        { provide: Router, useValue: routerMock },
        { provide: HceService, useValue: hceServiceMock },
        { provide: PatientService, useValue: patientServiceMock },
        { provide: AuthService, useValue: authMock },
        { provide: WearableService, useValue: wearableMock },
      ],
    });
    return runInInjectionContext(injector, () => new HceTimeline());
  }

  beforeEach(() => {
    vi.clearAllMocks();
    authMock.isDoctor.mockReturnValue(true);
    authMock.isPaciente.mockReturnValue(false);
  });

  it('carga resumen wearable del paciente y permite cambiar ventana a 30 días', () => {
    const comp = create();
    comp.ngOnInit();
    expect(wearableMock.getResumenPaciente).toHaveBeenCalledWith(7, 7);
    expect(comp.wearableResumen()?.fc_ultima_lpm).toBe(81);
    expect(comp.hrChart().puntos.length).toBe(1);
    expect(comp.sleepBars().length).toBe(1);

    comp.cambiarVentanaWearable(30);
    expect(comp.wearableDias()).toBe(30);
    expect(wearableMock.getResumenPaciente).toHaveBeenCalledWith(7, 30);
    injector.destroy();
  });

  it('valida orden clínico de umbrales antes de invocar PUT', () => {
    const comp = create();
    comp.ngOnInit();
    comp.abrirModalUmbrales();
    comp.actualizarCampoUmbral('fc_min_lpm', 120);
    comp.guardarUmbrales();

    expect(comp.umbralesError()).toContain('FC mínima < FC alerta máxima < FC crítica máxima');
    expect(wearableMock.actualizarUmbralesPaciente).not.toHaveBeenCalled();

    comp.actualizarCampoUmbral('fc_min_lpm', 52);
    comp.guardarUmbrales();
    expect(wearableMock.actualizarUmbralesPaciente).toHaveBeenCalled();
    expect(comp.modalUmbralesAbierto()).toBe(false);
    injector.destroy();
  });

  it('actualiza estado de alerta y recalcula alertas activas', () => {
    const comp = create();
    comp.ngOnInit();
    expect(comp.wearableResumen()?.alertas_activas).toBe(1);

    comp.actualizarEstadoAlertaWearable(resumenMock.alertas_recientes[0], 'RESUELTA');
    expect(wearableMock.actualizarEstadoAlerta).toHaveBeenCalledWith(5, 'RESUELTA');
    expect(comp.wearableResumen()?.alertas_activas).toBe(0);
    injector.destroy();
  });
});
