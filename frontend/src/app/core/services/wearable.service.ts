import { Injectable, inject } from '@angular/core';
import { HttpClient, HttpParams } from '@angular/common/http';
import { Observable } from 'rxjs';
import { environment } from '../../../environments/environment';
import {
  AlertaBiometricaOut,
  AlertaEstadoUpdateRequest,
  ResumenBiometricoOut,
  UmbralBiometricoOut,
  UmbralBiometricoUpdateRequest,
  WearableSyncRequest,
  WearableSyncResponse,
  WearableVinculacionOut,
  WearableVinculacionRequest,
} from '../models/wearable.models';

@Injectable({ providedIn: 'root' })
export class WearableService {
  private readonly http = inject(HttpClient);
  private readonly baseUrl = `${environment.apiUrl}/api/v1/wearables`;

  getMiVinculacion(): Observable<WearableVinculacionOut | null> {
    return this.http.get<WearableVinculacionOut | null>(`${this.baseUrl}/mi-vinculacion`);
  }

  vincular(payload: WearableVinculacionRequest): Observable<WearableVinculacionOut> {
    return this.http.post<WearableVinculacionOut>(`${this.baseUrl}/vincular`, payload);
  }

  syncLecturas(payload: WearableSyncRequest): Observable<WearableSyncResponse> {
    return this.http.post<WearableSyncResponse>(`${this.baseUrl}/sync`, payload);
  }

  getMiResumen(dias: 7 | 30 = 7): Observable<ResumenBiometricoOut> {
    const params = new HttpParams().set('dias', String(dias));
    return this.http.get<ResumenBiometricoOut>(`${this.baseUrl}/mi-resumen`, { params });
  }

  getMisAlertas(soloActivas = false): Observable<AlertaBiometricaOut[]> {
    const params = new HttpParams().set('solo_activas', String(soloActivas));
    return this.http.get<AlertaBiometricaOut[]>(`${this.baseUrl}/mis-alertas`, { params });
  }

  actualizarEstadoAlerta(
    idAlerta: number,
    estado: AlertaEstadoUpdateRequest['estado'],
  ): Observable<AlertaBiometricaOut> {
    return this.http.patch<AlertaBiometricaOut>(`${this.baseUrl}/alertas/${idAlerta}/estado`, {
      estado,
    });
  }

  getResumenPaciente(idPaciente: number, dias: 7 | 30 = 7): Observable<ResumenBiometricoOut> {
    const params = new HttpParams().set('dias', String(dias));
    return this.http.get<ResumenBiometricoOut>(
      `${this.baseUrl}/pacientes/${idPaciente}/resumen`,
      { params },
    );
  }

  actualizarUmbralesPaciente(
    idPaciente: number,
    payload: UmbralBiometricoUpdateRequest,
  ): Observable<UmbralBiometricoOut> {
    return this.http.put<UmbralBiometricoOut>(
      `${this.baseUrl}/pacientes/${idPaciente}/umbrales`,
      payload,
    );
  }
}
