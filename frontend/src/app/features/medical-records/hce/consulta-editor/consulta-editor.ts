import { Component, OnInit, inject, signal, computed } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { CommonModule } from '@angular/common';
import { ActivatedRoute, Router, RouterModule } from '@angular/router';
import {
  NonNullableFormBuilder,
  ReactiveFormsModule,
  Validators,
  FormsModule
} from '@angular/forms';
import { HceService } from '../../../../core/services/hce.service';
import { PatientService } from '../../../../core/services/patient.service';
import { AuthService } from '../../../../core/services/auth.service';
import { WearableService } from '../../../../core/services/wearable.service';
import { Header } from '../../../../shared/components/header/header';
import { Footer } from '../../../../shared/components/footer/footer';
import {
  ConsultaCreateRequest,
  DiagnosticoCreate,
  TipoDiagnostico,
  Cie10Item
} from '../../../../core/models/hce.models';
import { ResumenBiometricoOut } from '../../../../core/models/wearable.models';
import { buscarCie10 } from '../data/cie10-catalog';

@Component({
  selector: 'app-consulta-editor',
  standalone: true,
  imports: [CommonModule, RouterModule, ReactiveFormsModule, FormsModule, Header, Footer],
  templateUrl: './consulta-editor.html',
  styleUrl: './consulta-editor.css'
})
export class ConsultaEditor implements OnInit {
  private readonly fb = inject(NonNullableFormBuilder);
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

  readonly idPaciente = signal<number>(0);
  readonly idCita = signal<number>(0);
  readonly wearableResumen = signal<ResumenBiometricoOut | null>(null);
  readonly fcDesdeWearable = signal<boolean>(false);
  readonly resumenWearableInsertado = signal<boolean>(false);
  // Lista dinámica de diagnósticos CIE-10 asignados a esta consulta
  readonly diagnosticos = signal<DiagnosticoCreate[]>([]);

  // Búsqueda interactiva CIE-10
  readonly terminoBusquedaCie = signal<string>('');
  readonly tipoDiagnosticoSeleccionado = signal<TipoDiagnostico>('DEFINITIVO');
  readonly sugerenciasCie = computed(() => buscarCie10(this.terminoBusquedaCie()));

  // Formulario reactivo fuertemente tipado alineado a Pydantic
  readonly form = this.fb.group({
    id_cita: [0, [Validators.required, Validators.min(1)]],
    motivo_consulta: ['', [Validators.required, Validators.minLength(5)]],
    sintomas: ['', [Validators.required, Validators.minLength(5)]],
    examen_fisico: [''],
    // Signos Vitales
    presion_sistolica_mmhg: [null as number | null, [Validators.min(50), Validators.max(260)]],
    presion_diastolica_mmhg: [null as number | null, [Validators.min(30), Validators.max(160)]],
    frecuencia_cardiaca_lpm: [null as number | null, [Validators.min(30), Validators.max(250)]],
    temperatura_corporal_c: [null as number | null, [Validators.min(30.0), Validators.max(45.0)]],
    saturacion_oxigeno_pct: [null as number | null, [Validators.min(50), Validators.max(100)]],
    peso_kg: [null as number | null, [Validators.min(1.0), Validators.max(350.0)]],
    talla_cm: [null as number | null, [Validators.min(30.0), Validators.max(250.0)]],
    // SOAP y Plan
    evolucion: ['', [Validators.required, Validators.minLength(10)]],
    plan_medico: ['', [Validators.required, Validators.minLength(5)]],
    observaciones: ['']
  });

  // Señales reactivas desde los inputs (FormControl.value no es signal y no dispara computed).
  private readonly pesoKg = toSignal(this.form.controls.peso_kg.valueChanges, {
    initialValue: null as number | null,
  });
  private readonly tallaCm = toSignal(this.form.controls.talla_cm.valueChanges, {
    initialValue: null as number | null,
  });
  private readonly presionSis = toSignal(this.form.controls.presion_sistolica_mmhg.valueChanges, {
    initialValue: null as number | null,
  });
  private readonly presionDia = toSignal(this.form.controls.presion_diastolica_mmhg.valueChanges, {
    initialValue: null as number | null,
  });
  private readonly tempCorp = toSignal(this.form.controls.temperatura_corporal_c.valueChanges, {
    initialValue: null as number | null,
  });
  private readonly spo2Sig = toSignal(this.form.controls.saturacion_oxigeno_pct.valueChanges, {
    initialValue: null as number | null,
  });
  private readonly fcSig = toSignal(this.form.controls.frecuencia_cardiaca_lpm.valueChanges, {
    initialValue: null as number | null,
  });

  // Cálculo reactivo del IMC
  readonly imcCalculado = computed(() => {
    const peso = Number(this.pesoKg() ?? this.form.controls.peso_kg.value);
    const talla = Number(this.tallaCm() ?? this.form.controls.talla_cm.value);
    if (!Number.isFinite(peso) || peso <= 0 || !Number.isFinite(talla) || talla <= 0) {
      return null;
    }
    const tallaM = talla / 100;
    const imc = peso / (tallaM * tallaM);
    return Math.round(imc * 100) / 100;
  });

  // Alerta reactiva de presión arterial
  readonly alertaPresion = computed(() => {
    const sis = Number(this.presionSis() ?? this.form.controls.presion_sistolica_mmhg.value);
    const dia = Number(this.presionDia() ?? this.form.controls.presion_diastolica_mmhg.value);
    if (!Number.isFinite(sis) || !Number.isFinite(dia) || !sis || !dia) return null;
    if (sis >= 140 || dia >= 90) {
      return { nivel: 'CRITICO', texto: 'Hipertensión / Alerta Clínica', color: 'bg-[#ffdad6] text-[#93000a] border-[#ba1a1a]' };
    }
    if (sis >= 120 || dia >= 80) {
      return { nivel: 'ALTO', texto: 'Prehipertensión / Observación', color: 'bg-amber-50 text-amber-800 border-amber-300' };
    }
    return { nivel: 'NORMAL', texto: 'Presión Arterial Normal', color: 'bg-emerald-50 text-emerald-800 border-emerald-300' };
  });

  // Alerta reactiva de temperatura
  readonly alertaTemperatura = computed(() => {
    const temp = Number(this.tempCorp() ?? this.form.controls.temperatura_corporal_c.value);
    if (!Number.isFinite(temp) || !temp) return null;
    if (temp >= 37.5) {
      return { nivel: 'CRITICO', texto: 'Febrícula / Fiebre', color: 'bg-[#ffdad6] text-[#93000a] border-[#ba1a1a]' };
    }
    if (temp < 35.5) {
      return { nivel: 'ALTO', texto: 'Hipotermia', color: 'bg-cyan-50 text-cyan-800 border-cyan-300' };
    }
    return { nivel: 'NORMAL', texto: 'Afebril (Normal)', color: 'bg-emerald-50 text-emerald-800 border-emerald-300' };
  });

  // Alerta reactiva de oxígeno
  readonly alertaSpo2 = computed(() => {
    const spo2 = Number(this.spo2Sig() ?? this.form.controls.saturacion_oxigeno_pct.value);
    if (!Number.isFinite(spo2) || !spo2) return null;
    if (spo2 < 90) {
      return { nivel: 'CRITICO', texto: 'Hipoxia Severa', color: 'bg-[#ffdad6] text-[#93000a] border-[#ba1a1a]' };
    }
    if (spo2 < 95) {
      return { nivel: 'ALTO', texto: 'Hipoxia Leve', color: 'bg-amber-50 text-amber-800 border-amber-300' };
    }
    return { nivel: 'NORMAL', texto: 'Saturación Óptima', color: 'bg-emerald-50 text-emerald-800 border-emerald-300' };
  });

  // Alerta reactiva de frecuencia cardíaca (usa umbrales personalizados del wearable si existen)
  readonly alertaFrecuenciaCardiaca = computed(() => {
    const fc = Number(this.fcSig() ?? this.form.controls.frecuencia_cardiaca_lpm.value);
    if (!Number.isFinite(fc) || !fc) return null;
    const umb = this.wearableResumen()?.umbrales;
    const min = umb?.fc_min_lpm ?? 50;
    const max = umb?.fc_max_lpm ?? 105;
    const crit = umb?.fc_critica_max_lpm ?? 130;
    if (fc >= crit || fc < min - 10) {
      return { nivel: 'CRITICO', texto: `FC Crítica (${fc} lpm)`, color: 'bg-[#ffdad6] text-[#93000a] border-[#ba1a1a]' };
    }
    if (fc > max || fc < min) {
      return { nivel: 'ALTO', texto: `FC Fuera de Rango (${min}–${max})`, color: 'bg-amber-50 text-amber-800 border-amber-300' };
    }
    return { nivel: 'NORMAL', texto: `FC Normal (${min}–${max} lpm)`, color: 'bg-emerald-50 text-emerald-800 border-emerald-300' };
  });

  ngOnInit(): void {
    // Validar acceso exclusivo a médicos
    if (!this.authService.isDoctor()) {
      this.router.navigate(['/']);
      return;
    }

    const idParam = this.route.snapshot.paramMap.get('id');
    if (idParam) {
      const id = Number(idParam);
      this.idPaciente.set(id);
      this.patientService.getPatientById(id).subscribe();
      this.hceService.getHistoriaClinica(id).subscribe();
      this.cargarWearablePaciente(id);
    }

    // Tomar id_cita si viene por query param (ej: ?id_cita=1)
    const citaQuery = this.route.snapshot.queryParamMap.get('id_cita');
    if (citaQuery) {
      const citaId = Number(citaQuery);
      this.idCita.set(citaId);
      this.form.controls.id_cita.setValue(citaId);
      // La atención iniciada desde una cita conserva su vínculo de origen.
      // getRawValue() mantiene este valor en el payload aunque el control esté bloqueado.
      this.form.controls.id_cita.disable();
    }
  }

  private cargarWearablePaciente(idPaciente: number): void {
    if (!this.wearableService || idPaciente <= 0) return;
    this.wearableService.getResumenPaciente(idPaciente, 7).subscribe({
      next: (res) => {
        const tieneDatos =
          res.fc_ultima_lpm != null ||
          res.sueno_ultima_noche_min != null ||
          res.pasos_hoy != null ||
          res.series_diarias.length > 0;
        if (!tieneDatos && !res.vinculacion) return;
        this.wearableResumen.set(res);
        // Prellenar frecuencia cardíaca automáticamente si el médico aún no ingresó una
        if (
          res.fc_ultima_lpm != null &&
          !this.form.controls.frecuencia_cardiaca_lpm.dirty &&
          this.form.controls.frecuencia_cardiaca_lpm.value == null
        ) {
          this.form.controls.frecuencia_cardiaca_lpm.setValue(Math.round(res.fc_ultima_lpm));
          this.fcDesdeWearable.set(true);
        }
      },
      error: () => {
        // Silencioso: la atención puede continuar aunque no haya telemetría wearable
      },
    });
  }

  aplicarFcWearable(): void {
    const fc = this.wearableResumen()?.fc_ultima_lpm;
    if (fc == null) return;
    this.form.controls.frecuencia_cardiaca_lpm.setValue(Math.round(fc));
    this.fcDesdeWearable.set(true);
  }

  insertarResumenWearableEnExamen(): void {
    const rpm = this.wearableResumen();
    if (!rpm) return;
    const partes: string[] = [];
    const dispositivo = rpm.vinculacion?.modelo_dispositivo || 'Pulsera Wearable RPM';
    if (rpm.fc_ultima_lpm != null) {
      const rango =
        rpm.fc_min_lpm != null && rpm.fc_max_lpm != null
          ? ` (rango 7d: ${Math.round(rpm.fc_min_lpm)}–${Math.round(rpm.fc_max_lpm)} lpm)`
          : '';
      partes.push(`FC última ${Math.round(rpm.fc_ultima_lpm)} lpm${rango}`);
    }
    if (rpm.sueno_ultima_noche_min != null || rpm.sueno_promedio_min != null) {
      const ultima = rpm.sueno_ultima_noche_min != null
        ? `${(rpm.sueno_ultima_noche_min / 60).toFixed(1)} h`
        : '--';
      const prom = rpm.sueno_promedio_min != null
        ? ` (prom. ${(rpm.sueno_promedio_min / 60).toFixed(1)} h)`
        : '';
      partes.push(`Sueño última noche ${ultima}${prom}`);
    }
    if (rpm.pasos_hoy != null || rpm.pasos_promedio_diario != null) {
      const hoy = rpm.pasos_hoy != null ? Math.round(rpm.pasos_hoy).toLocaleString('es-BO') : '--';
      const prom = rpm.pasos_promedio_diario != null
        ? ` (prom. ${Math.round(rpm.pasos_promedio_diario).toLocaleString('es-BO')}/día)`
        : '';
      partes.push(`Pasos hoy ${hoy}${prom}`);
    }
    if (rpm.alertas_activas > 0) {
      partes.push(`Alertas biométricas activas: ${rpm.alertas_activas}`);
    }
    if (partes.length === 0) return;

    const linea = `[Telemetría ${dispositivo}] ${partes.join(' · ')}.`;
    const actual = (this.form.controls.examen_fisico.value || '').trim();
    if (actual.includes(linea)) return;
    this.form.controls.examen_fisico.setValue(actual ? `${actual}\n${linea}` : linea);
    this.resumenWearableInsertado.set(true);
  }

  agregarDiagnostico(item: Cie10Item): void {
    // Evitar duplicados por código
    const yaExiste = this.diagnosticos().some(d => d.codigo_cie === item.codigo);
    if (yaExiste) {
      return;
    }

    const nuevoDiag: DiagnosticoCreate = {
      codigo_cie: item.codigo,
      descripcion: item.descripcion,
      tipo: this.tipoDiagnosticoSeleccionado(),
      observaciones: ''
    };

    this.diagnosticos.update(list => [...list, nuevoDiag]);
    this.terminoBusquedaCie.set('');
  }

  eliminarDiagnostico(index: number): void {
    this.diagnosticos.update(list => list.filter((_, i) => i !== index));
  }

  cambiarTipoDiagnostico(index: number, nuevoTipo: TipoDiagnostico): void {
    this.diagnosticos.update(list => {
      const copia = [...list];
      copia[index] = { ...copia[index], tipo: nuevoTipo };
      return copia;
    });
  }

  guardarConsulta(): void {
    if (this.form.invalid) {
      this.form.markAllAsTouched();
      return;
    }

    if (this.diagnosticos().length === 0) {
      return; // Bloqueado por regla de negocio
    }

    const val = this.form.getRawValue();

    // Armar signos vitales sólo si se ingresó algún dato
    const tieneSignos =
      val.presion_sistolica_mmhg ||
      val.presion_diastolica_mmhg ||
      val.frecuencia_cardiaca_lpm ||
      val.temperatura_corporal_c ||
      val.saturacion_oxigeno_pct ||
      val.peso_kg ||
      val.talla_cm;

    const payload: ConsultaCreateRequest = {
      id_cita: Number(val.id_cita),
      motivo_consulta: val.motivo_consulta.trim(),
      sintomas: val.sintomas.trim(),
      examen_fisico: val.examen_fisico ? val.examen_fisico.trim() : null,
      signos_vitales: tieneSignos
        ? {
            presion_sistolica_mmhg: val.presion_sistolica_mmhg,
            presion_diastolica_mmhg: val.presion_diastolica_mmhg,
            frecuencia_cardiaca_lpm: val.frecuencia_cardiaca_lpm,
            temperatura_corporal_c: val.temperatura_corporal_c,
            saturacion_oxigeno_pct: val.saturacion_oxigeno_pct,
            peso_kg: val.peso_kg,
            talla_cm: val.talla_cm,
            indice_masa_corporal: this.imcCalculado()
          }
        : null,
      evolucion: val.evolucion.trim(),
      plan_medico: val.plan_medico.trim(),
      observaciones: val.observaciones ? val.observaciones.trim() : null,
      diagnosticos: this.diagnosticos()
    };

    this.hceService.registrarConsulta(this.idPaciente(), payload).subscribe({
      next: () => {
        // Redireccionar al historial cronológico del paciente
        this.router.navigate([this.adminBase + '/pacientes', this.idPaciente(), 'hce']);
      }
    });
  }
}
