import { CommonModule } from '@angular/common';
import { Component, OnDestroy, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterModule } from '@angular/router';
import { Footer } from '../../../../shared/components/footer/footer';
import { Header } from '../../../../shared/components/header/header';
import { WearableService } from '../../../../core/services/wearable.service';
import {
  AlertaBiometricaOut,
  ResumenBiometricoOut,
  TipoMetrica,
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
  selector: 'app-mi-salud-web',
  standalone: true,
  imports: [CommonModule, FormsModule, RouterModule, Header, Footer],
  templateUrl: './mi-salud-web.component.html',
})
export class MiSaludWebComponent implements OnInit, OnDestroy {
  private readonly wearableService = inject(WearableService);
  private autoRefreshTimer: ReturnType<typeof setInterval> | null = null;

  readonly dias = signal<7 | 30>(7);
  readonly cargando = signal<boolean>(false);
  readonly refrescando = signal<boolean>(false);
  readonly error = signal<string | null>(null);
  readonly mensajeExito = signal<string | null>(null);
  readonly resumen = signal<ResumenBiometricoOut | null>(null);

  // Registro manual
  readonly mostrarManual = signal<boolean>(false);
  readonly enviandoManual = signal<boolean>(false);
  readonly tipoManual = signal<TipoMetrica>('HEART_RATE');
  readonly valorManual = signal<number | null>(75);

  // Interacción en gráficas
  readonly modoPulso = signal<'hora' | 'dia'>('hora');
  readonly hoveredHr = signal<RichHrPoint | null>(null);
  readonly hoveredSleep = signal<RichBarItem | null>(null);
  readonly hoveredSteps = signal<RichBarItem | null>(null);

  readonly tienePulsoPorHora = computed(
    () => (this.resumen()?.series_horarias_fc?.length ?? 0) > 0,
  );

  readonly hrChart = computed(() => {
    const r = this.resumen();
    const umbrales = r?.umbrales ?? null;
    if (this.modoPulso() === 'hora' && (r?.series_horarias_fc?.length ?? 0) > 0) {
      return buildRichHourlyHeartRateChart(r?.series_horarias_fc ?? [], umbrales);
    }
    return buildRichHeartRateChart(r?.series_diarias ?? [], umbrales);
  });

  cambiarModoPulso(modo: 'hora' | 'dia'): void {
    if (this.modoPulso() === modo) return;
    this.hoveredHr.set(null);
    this.modoPulso.set(modo);
  }
  readonly sleepChart = computed(() =>
    buildRichSleepChart(
      this.resumen()?.series_diarias ?? [],
      this.resumen()?.umbrales?.sueno_min_minutos ?? 420,
    ),
  );
  readonly stepsChart = computed(() =>
    buildRichStepsChart(
      this.resumen()?.series_diarias ?? [],
      this.resumen()?.umbrales?.pasos_meta_diaria ?? 6000,
    ),
  );
  readonly pasosProgresoPct = computed(() => {
    const r = this.resumen();
    if (!r || !r.umbrales?.pasos_meta_diaria) return 0;
    const base = r.pasos_hoy ?? r.pasos_promedio_diario ?? 0;
    return Math.min(100, Math.round((base / r.umbrales.pasos_meta_diaria) * 100));
  });
  readonly fcEstadoActual = computed<'normal' | 'alerta' | 'critico' | 'sin_datos'>(() => {
    const r = this.resumen();
    const fc = r?.fc_ultima_lpm;
    if (fc == null || !r?.umbrales) return 'sin_datos';
    if (fc >= r.umbrales.fc_critica_max_lpm || fc < r.umbrales.fc_min_lpm - 10) return 'critico';
    if (fc > r.umbrales.fc_max_lpm || fc < r.umbrales.fc_min_lpm) return 'alerta';
    return 'normal';
  });

  ngOnInit(): void {
    this.cargarResumen(this.dias());
    this.autoRefreshTimer = setInterval(() => {
      if (!this.cargando() && !this.refrescando()) {
        this.cargarResumen(this.dias(), true);
      }
    }, 20000);
  }

  ngOnDestroy(): void {
    if (this.autoRefreshTimer) {
      clearInterval(this.autoRefreshTimer);
      this.autoRefreshTimer = null;
    }
  }

  cargarResumen(dias: 7 | 30 = this.dias(), silencioso = false): void {
    if (silencioso) {
      this.refrescando.set(true);
    } else {
      this.cargando.set(true);
      this.error.set(null);
    }
    this.wearableService.getMiResumen(dias).subscribe({
      next: (res) => {
        this.resumen.set(res);
        this.cargando.set(false);
        this.refrescando.set(false);
      },
      error: (err) => {
        this.cargando.set(false);
        this.refrescando.set(false);
        if (!silencioso) {
          this.error.set(
            err?.error?.detail || 'No se pudo cargar tu resumen biométrico wearable.',
          );
        }
      },
    });
  }

  cambiarVentana(dias: 7 | 30): void {
    if (this.dias() === dias) return;
    this.dias.set(dias);
    this.cargarResumen(dias);
  }

  actualizarAlerta(
    alerta: AlertaBiometricaOut,
    estado: 'RECONOCIDA' | 'RESUELTA',
  ): void {
    this.wearableService.actualizarEstadoAlerta(alerta.id_alerta, estado).subscribe({
      next: (updated) => {
        this.resumen.update((curr) => {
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

  unidadParaMetrica(tipo: TipoMetrica): string {
    if (tipo === 'HEART_RATE') return 'lpm';
    if (tipo === 'STEPS') return 'pasos';
    return 'min';
  }

  registrarLecturaManual(): void {
    const val = this.valorManual();
    if (val == null || Number.isNaN(val) || val <= 0) {
      this.error.set('Ingresa un valor numérico válido.');
      return;
    }

    const ahora = new Date();
    const inicio = new Date(ahora.getTime() - 60 * 1000);
    const tipo = this.tipoManual();

    this.enviandoManual.set(true);
    this.error.set(null);
    this.mensajeExito.set(null);

    this.wearableService
      .syncLecturas({
        modelo_dispositivo:
          this.resumen()?.vinculacion?.modelo_dispositivo || 'Registro Manual Web',
        app_fuente_nombre: 'Portal Web Paciente',
        canal: 'MANUAL',
        lecturas: [
          {
            tipo_metrica: tipo,
            valor_numerico: Number(val),
            unidad: this.unidadParaMetrica(tipo),
            inicio_utc: inicio.toISOString(),
            fin_utc: ahora.toISOString(),
            fuente_canal: 'MANUAL',
            origen_paquete: 'web-paciente',
          },
        ],
      })
      .subscribe({
        next: (resp) => {
          this.enviandoManual.set(false);
          this.mostrarManual.set(false);
          this.mensajeExito.set(
            `Lectura registrada (${resp.insertadas} nueva, ${resp.alertas_generadas.length} alerta(s)).`,
          );
          this.cargarResumen(this.dias());
        },
        error: (err) => {
          this.enviandoManual.set(false);
          this.error.set(
            err?.error?.detail || 'No se pudo sincronizar la lectura manual.',
          );
        },
      });
  }
}
