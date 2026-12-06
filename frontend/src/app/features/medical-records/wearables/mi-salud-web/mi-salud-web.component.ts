import { CommonModule } from '@angular/common';
import { Component, OnInit, computed, inject, signal } from '@angular/core';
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
  buildHeartRateChart,
  buildSleepChart,
} from '../../../../core/utils/wearable-charts.util';

@Component({
  selector: 'app-mi-salud-web',
  standalone: true,
  imports: [CommonModule, FormsModule, RouterModule, Header, Footer],
  templateUrl: './mi-salud-web.component.html',
})
export class MiSaludWebComponent implements OnInit {
  private readonly wearableService = inject(WearableService);

  readonly dias = signal<7 | 30>(7);
  readonly cargando = signal<boolean>(false);
  readonly error = signal<string | null>(null);
  readonly mensajeExito = signal<string | null>(null);
  readonly resumen = signal<ResumenBiometricoOut | null>(null);

  // Registro manual
  readonly mostrarManual = signal<boolean>(false);
  readonly enviandoManual = signal<boolean>(false);
  readonly tipoManual = signal<TipoMetrica>('HEART_RATE');
  readonly valorManual = signal<number | null>(75);

  readonly hrChart = computed(() =>
    buildHeartRateChart(this.resumen()?.series_diarias ?? []),
  );
  readonly sleepBars = computed(() =>
    buildSleepChart(this.resumen()?.series_diarias ?? []),
  );

  ngOnInit(): void {
    this.cargarResumen(this.dias());
  }

  cargarResumen(dias: 7 | 30 = this.dias()): void {
    this.cargando.set(true);
    this.error.set(null);
    this.wearableService.getMiResumen(dias).subscribe({
      next: (res) => {
        this.resumen.set(res);
        this.cargando.set(false);
      },
      error: (err) => {
        this.cargando.set(false);
        this.error.set(
          err?.error?.detail || 'No se pudo cargar tu resumen biométrico wearable.',
        );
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
