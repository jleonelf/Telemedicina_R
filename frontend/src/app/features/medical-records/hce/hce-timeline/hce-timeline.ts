import { Component, OnInit, inject, signal, computed } from '@angular/core';
import { CommonModule } from '@angular/common';
import { ActivatedRoute, Router, RouterModule } from '@angular/router';
import { FormsModule } from '@angular/forms';
import { HceService } from '../../../../core/services/hce.service';
import { PatientService } from '../../../../core/services/patient.service';
import { AuthService } from '../../../../core/services/auth.service';
import { WearableService } from '../../../../core/services/wearable.service';
import { Header } from '../../../../shared/components/header/header';
import { Footer } from '../../../../shared/components/footer/footer';
import { ConsultaResponse } from '../../../../core/models/hce.models';
import {
  AlertaBiometricaOut,
  ResumenBiometricoOut,
  UmbralBiometricoUpdateRequest,
} from '../../../../core/models/wearable.models';
import {
  RichBarItem,
  RichHrPoint,
  buildRichHeartRateChart,
  buildRichHourlyHeartRateChart,
  buildRichSleepChart,
  buildRichStepsChart,
} from '../../../../core/utils/wearable-charts.util';

@Component({
  selector: 'app-hce-timeline',
  standalone: true,
  imports: [CommonModule, RouterModule, FormsModule, Header, Footer],
  templateUrl: './hce-timeline.html',
  styleUrl: './hce-timeline.css',
})
export class HceTimeline implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  readonly hceService = inject(HceService);
  readonly patientService = inject(PatientService);
  readonly authService = inject(AuthService);
  private readonly wearableService = inject(WearableService, { optional: true });

  /** Prefijo '' o '/admin' según dónde esté montada esta vista. */
  get adminBase(): string {
    return this.router.url.startsWith('/admin') ? '/admin' : '';
  }

  readonly idPaciente = signal<number>(0);  readonly consultaExpandidaId = signal<number | null>(null);
  readonly filtroTexto = signal<string>('');

  // Panel RPM Wearable
  readonly wearableDias = signal<7 | 30>(7);
  readonly wearableResumen = signal<ResumenBiometricoOut | null>(null);
  readonly wearableCargando = signal<boolean>(false);
  readonly modalUmbralesAbierto = signal<boolean>(false);
  readonly guardandoUmbrales = signal<boolean>(false);
  readonly umbralesError = signal<string | null>(null);
  readonly umbralesForm = signal<UmbralBiometricoUpdateRequest>({
    fc_min_lpm: 50,
    fc_max_lpm: 105,
    fc_critica_max_lpm: 130,
    sueno_min_minutos: 240,
    dias_sueno_bajo_consecutivos: 3,
    pasos_meta_diaria: 6000,
  });

  // Interacción gráficas RPM Wearable en HCE
  readonly modoPulso = signal<'hora' | 'dia'>('hora');
  readonly hoveredHr = signal<RichHrPoint | null>(null);
  readonly hoveredSleep = signal<RichBarItem | null>(null);
  readonly hoveredSteps = signal<RichBarItem | null>(null);

  readonly tienePulsoPorHora = computed(
    () => (this.wearableResumen()?.series_horarias_fc?.length ?? 0) > 0,
  );

  readonly hrChart = computed(() => {
    const r = this.wearableResumen();
    const umbrales = r?.umbrales ?? null;
    if (this.modoPulso() === 'hora' && (r?.series_horarias_fc?.length ?? 0) > 0) {
      return buildRichHourlyHeartRateChart(r?.series_horarias_fc ?? [], umbrales);
    }
    return buildRichHeartRateChart(r?.series_diarias ?? [], umbrales);
  });

  readonly sleepChart = computed(() =>
    buildRichSleepChart(
      this.wearableResumen()?.series_diarias ?? [],
      this.wearableResumen()?.umbrales?.sueno_min_minutos ?? 420,
    ),
  );

  // Alias mantenido para compatibilidad con specs existentes
  readonly sleepBars = computed(() => this.sleepChart().barras);

  readonly stepsChart = computed(() =>
    buildRichStepsChart(
      this.wearableResumen()?.series_diarias ?? [],
      this.wearableResumen()?.umbrales?.pasos_meta_diaria ?? 6000,
    ),
  );

  readonly pasosProgresoPct = computed(() => {
    const r = this.wearableResumen();
    if (!r || !r.umbrales?.pasos_meta_diaria) return 0;
    const base = r.pasos_hoy ?? r.pasos_promedio_diario ?? 0;
    return Math.min(100, Math.round((base / r.umbrales.pasos_meta_diaria) * 100));
  });

  readonly fcEstadoActual = computed<'normal' | 'alerta' | 'critico' | 'sin_datos'>(() => {
    const r = this.wearableResumen();
    const fc = r?.fc_ultima_lpm;
    if (fc == null || !r?.umbrales) return 'sin_datos';
    if (fc >= r.umbrales.fc_critica_max_lpm || fc < r.umbrales.fc_min_lpm - 10) return 'critico';
    if (fc > r.umbrales.fc_max_lpm || fc < r.umbrales.fc_min_lpm) return 'alerta';
    return 'normal';
  });

  cambiarModoPulso(modo: 'hora' | 'dia'): void {
    if (this.modoPulso() === modo) return;
    this.hoveredHr.set(null);
    this.modoPulso.set(modo);
  }

  // Consultas filtradas por texto de búsqueda (motivo, diagnóstico o síntoma)
  readonly consultasFiltradas = computed(() => {
    const historia = this.hceService.historiaActual();
    if (!historia || !historia.consultas) return [];
    const q = this.filtroTexto().toLowerCase().trim();
    if (!q) return historia.consultas;

    return historia.consultas.filter((c) => {
      const enMotivo = c.motivo_consulta?.toLowerCase().includes(q);
      const enSintomas = c.sintomas?.toLowerCase().includes(q);
      const enEvolucion = c.evolucion?.toLowerCase().includes(q);
      const enDiagnosticos = c.diagnosticos?.some(
        (d) => d.codigo_cie.toLowerCase().includes(q) || d.descripcion.toLowerCase().includes(q),
      );
      return enMotivo || enSintomas || enEvolucion || enDiagnosticos;
    });
  });

  ngOnInit(): void {
    const idParam = this.route.snapshot.paramMap.get('id');
    if (idParam) {
      const id = Number(idParam);
      this.idPaciente.set(id);
      this.cargarDatos(id);
    }
  }

  cargarDatos(idPaciente: number): void {
    // Cargar paciente si no está en memoria. El paciente usa su endpoint
    // propio (/me): el detalle por ID es solo-staff y le daría 403.
    if (this.authService.isPaciente()) {
      this.patientService.getMyProfile().subscribe();
    } else {
      this.patientService.getPatientById(idPaciente).subscribe();
    }
    // Cargar historia clínica consolidada
    this.hceService.getHistoriaClinica(idPaciente).subscribe();
    this.cargarResumenWearable(idPaciente, this.wearableDias());
  }

  cargarResumenWearable(idPaciente: number, dias: 7 | 30 = this.wearableDias()): void {
    if (!this.wearableService || idPaciente <= 0) return;
    this.wearableCargando.set(true);
    const req$ = this.authService.isPaciente()
      ? this.wearableService.getMiResumen(dias)
      : this.wearableService.getResumenPaciente(idPaciente, dias);
    req$.subscribe({
      next: (res) => {
        this.wearableResumen.set(res);
        this.wearableCargando.set(false);
      },
      error: () => {
        this.wearableCargando.set(false);
      },
    });
  }

  cambiarVentanaWearable(dias: 7 | 30): void {
    if (this.wearableDias() === dias) return;
    this.wearableDias.set(dias);
    if (this.idPaciente() > 0) {
      this.cargarResumenWearable(this.idPaciente(), dias);
    }
  }

  actualizarEstadoAlertaWearable(
    alerta: AlertaBiometricaOut,
    estado: 'RECONOCIDA' | 'RESUELTA',
  ): void {
    if (!this.wearableService) return;
    this.wearableService.actualizarEstadoAlerta(alerta.id_alerta, estado).subscribe({
      next: (updated) => {
        this.wearableResumen.update((curr) => {
          if (!curr) return curr;
          const alertas_recientes = curr.alertas_recientes.map((a) =>
            a.id_alerta === updated.id_alerta ? updated : a,
          );
          const alertas_activas = alertas_recientes.filter((a) => a.estado === 'ACTIVA').length;
          return { ...curr, alertas_recientes, alertas_activas };
        });
      },
    });
  }

  abrirModalUmbrales(): void {
    const u = this.wearableResumen()?.umbrales;
    if (u) {
      this.umbralesForm.set({
        fc_min_lpm: u.fc_min_lpm,
        fc_max_lpm: u.fc_max_lpm,
        fc_critica_max_lpm: u.fc_critica_max_lpm,
        sueno_min_minutos: u.sueno_min_minutos,
        dias_sueno_bajo_consecutivos: u.dias_sueno_bajo_consecutivos,
        pasos_meta_diaria: u.pasos_meta_diaria,
      });
    }
    this.umbralesError.set(null);
    this.modalUmbralesAbierto.set(true);
  }

  cerrarModalUmbrales(): void {
    this.modalUmbralesAbierto.set(false);
    this.umbralesError.set(null);
  }

  actualizarCampoUmbral<K extends keyof UmbralBiometricoUpdateRequest>(
    campo: K,
    valor: number,
  ): void {
    this.umbralesForm.update((f) => ({ ...f, [campo]: Number(valor) }));
  }

  guardarUmbrales(): void {
    const form = this.umbralesForm();
    if (!(form.fc_min_lpm < form.fc_max_lpm && form.fc_max_lpm < form.fc_critica_max_lpm)) {
      this.umbralesError.set(
        'Debe cumplirse FC mínima < FC alerta máxima < FC crítica máxima.',
      );
      return;
    }
    if (!this.wearableService || this.idPaciente() <= 0) return;

    this.guardandoUmbrales.set(true);
    this.umbralesError.set(null);
    this.wearableService.actualizarUmbralesPaciente(this.idPaciente(), form).subscribe({
      next: (u) => {
        this.wearableResumen.update((curr) => (curr ? { ...curr, umbrales: u } : curr));
        this.guardandoUmbrales.set(false);
        this.modalUmbralesAbierto.set(false);
      },
      error: (err) => {
        this.guardandoUmbrales.set(false);
        this.umbralesError.set(
          err?.error?.detail || 'No se pudieron actualizar los umbrales clínicos.',
        );
      },
    });
  }

  toggleDetalle(idConsulta: number): void {
    if (this.consultaExpandidaId() === idConsulta) {
      this.consultaExpandidaId.set(null);
    } else {
      this.consultaExpandidaId.set(idConsulta);
    }
  }

  // Acción contextual CU16 (hallazgo 4): la línea de tiempo HCE representa
  // consultas registradas/finalizadas, por eso es el punto de entrada elegido
  // para "Emitir receta" (se documenta la decisión: atenciones ya cerradas con
  // id_consulta e id_paciente conocidos, sin inventar valores ni usar tenant).
  // Solo visible para médico y solo con consulta y paciente válidos.
  puedeEmitirReceta(consulta: ConsultaResponse): boolean {
    return (
      this.authService.isDoctor() &&
      Number.isInteger(consulta.id_consulta) &&
      consulta.id_consulta > 0 &&
      Number.isInteger(this.idPaciente()) &&
      this.idPaciente() > 0
    );
  }

  emitirReceta(consulta: ConsultaResponse): void {
    if (!this.puedeEmitirReceta(consulta)) {
      return;
    }
    void this.router.navigate([`${this.adminBase}/recetas/emitir`], {
      queryParams: { id_consulta: consulta.id_consulta, id_paciente: this.idPaciente() },
    });
  }

  // Helpers biométricos de visualización
  getClasePresion(sistolica?: number | null, diastolica?: number | null): string {
    if (!sistolica || !diastolica) return 'bg-gray-100 text-gray-700';
    if (sistolica >= 140 || diastolica >= 90) {
      return 'bg-[#ffdad6] text-[#93000a] border border-[#ba1a1a]';
    }
    if (sistolica >= 120 || diastolica >= 80) {
      return 'bg-amber-50 text-amber-800 border border-amber-300';
    }
    return 'bg-emerald-50 text-emerald-800 border border-emerald-300';
  }

  getClaseTemperatura(temp?: number | null): string {
    if (!temp) return 'bg-gray-100 text-gray-700';
    if (temp >= 37.5) {
      return 'bg-[#ffdad6] text-[#93000a] border border-[#ba1a1a]';
    }
    if (temp < 35.5) {
      return 'bg-cyan-50 text-cyan-800 border border-cyan-300';
    }
    return 'bg-emerald-50 text-emerald-800 border border-emerald-300';
  }

  getClaseSpo2(spo2?: number | null): string {
    if (!spo2) return 'bg-gray-100 text-gray-700';
    if (spo2 < 90) {
      return 'bg-[#ffdad6] text-[#93000a] border border-[#ba1a1a]';
    }
    if (spo2 < 95) {
      return 'bg-amber-50 text-amber-800 border border-amber-300';
    }
    return 'bg-emerald-50 text-emerald-800 border border-emerald-300';
  }

  getClaseImc(imc?: number | null): string {
    if (!imc) return 'bg-gray-100 text-gray-700';
    if (imc >= 30) return 'bg-[#ffdad6] text-[#93000a] font-semibold';
    if (imc >= 25) return 'bg-amber-50 text-amber-800 font-semibold';
    if (imc < 18.5) return 'bg-blue-50 text-blue-800 font-semibold';
    return 'bg-emerald-50 text-emerald-800 font-semibold';
  }

  getEtiquetaImc(imc?: number | null): string {
    if (!imc) return '';
    if (imc >= 30) return 'Obesidad';
    if (imc >= 25) return 'Sobrepeso';
    if (imc < 18.5) return 'Bajo peso';
    return 'Normal';
  }

  calculateAge(birthDate?: string): number {
    if (!birthDate) return 0;
    const today = new Date();
    const birth = new Date(birthDate);
    let age = today.getFullYear() - birth.getFullYear();
    const m = today.getMonth() - birth.getMonth();
    if (m < 0 || (m === 0 && today.getDate() < birth.getDate())) {
      age--;
    }
    return age;
  }
}
