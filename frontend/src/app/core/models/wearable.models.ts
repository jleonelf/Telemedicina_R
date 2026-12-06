export type TipoMetrica =
  | 'HEART_RATE'
  | 'SLEEP_DURATION'
  | 'SLEEP_DEEP'
  | 'SLEEP_LIGHT'
  | 'SLEEP_REM'
  | 'SLEEP_AWAKE'
  | 'STEPS'
  | 'DISTANCE_M'
  | 'ACTIVE_CALORIES';

export type FuenteCanal = 'HEALTH_CONNECT' | 'ZEPP_CSV' | 'MANUAL';
export type EstadoDispositivo = 'ACTIVO' | 'DESCONECTADO';
export type EstadoAlerta = 'ACTIVA' | 'RECONOCIDA' | 'RESUELTA';

export interface WearableVinculacionRequest {
  canal: FuenteCanal;
  modelo_dispositivo: string;
  app_fuente_nombre?: string | null;
  consentimiento_otorgado: boolean;
  estado: EstadoDispositivo;
}

export interface WearableVinculacionOut {
  id_dispositivo: number;
  id_clinica: number;
  id_paciente: number;
  canal: string;
  modelo_dispositivo: string;
  app_fuente_nombre?: string | null;
  consentimiento_otorgado: boolean;
  fecha_consentimiento: string;
  estado: string;
  ultima_sincronizacion_utc?: string | null;
}

export interface LecturaBiometricaIn {
  tipo_metrica: TipoMetrica;
  valor_numerico: number;
  unidad: string;
  inicio_utc: string;
  fin_utc: string;
  fuente_canal: FuenteCanal;
  origen_paquete?: string | null;
}

export interface WearableSyncRequest {
  modelo_dispositivo: string;
  app_fuente_nombre?: string | null;
  canal: FuenteCanal;
  lecturas: LecturaBiometricaIn[];
}

export interface AlertaBiometricaOut {
  id_alerta: number;
  id_clinica: number;
  id_paciente: number;
  id_lectura?: number | null;
  tipo_alerta: string;
  severidad: string;
  estado: string;
  titulo: string;
  descripcion: string;
  valor_detectado: number;
  umbral_referencia: number;
  id_notificacion?: number | null;
  revisada_por_usuario_id?: number | null;
  fecha_revision_utc?: string | null;
  created_at: string;
}

export interface WearableSyncResponse {
  insertadas: number;
  duplicadas: number;
  total_recibidas: number;
  alertas_generadas: AlertaBiometricaOut[];
  ultima_sincronizacion_utc: string;
}

export interface UmbralBiometricoOut {
  id_umbral?: number | null;
  id_clinica: number;
  id_paciente: number;
  fc_min_lpm: number;
  fc_max_lpm: number;
  fc_critica_max_lpm: number;
  sueno_min_minutos: number;
  dias_sueno_bajo_consecutivos: number;
  pasos_meta_diaria: number;
  actualizado_por_usuario_id?: number | null;
  updated_at?: string | null;
}

export interface UmbralBiometricoUpdateRequest {
  fc_min_lpm: number;
  fc_max_lpm: number;
  fc_critica_max_lpm: number;
  sueno_min_minutos: number;
  dias_sueno_bajo_consecutivos: number;
  pasos_meta_diaria: number;
}

export interface AlertaEstadoUpdateRequest {
  estado: 'RECONOCIDA' | 'RESUELTA';
}

export interface SerieDiariaBiometricaOut {
  fecha: string;
  fc_promedio_lpm?: number | null;
  fc_min_lpm?: number | null;
  fc_max_lpm?: number | null;
  sueno_minutos?: number | null;
  pasos_total?: number | null;
  distancia_m?: number | null;
  calorias_activas?: number | null;
}

export interface SerieHorariaFcOut {
  hora_iso: string;
  fecha: string;
  hora: string;
  fc_promedio_lpm: number;
  fc_min_lpm: number;
  fc_max_lpm: number;
  lecturas: number;
}

export interface ResumenBiometricoOut {
  id_paciente: number;
  dias: number;
  vinculacion?: WearableVinculacionOut | null;
  umbrales: UmbralBiometricoOut;
  fc_ultima_lpm?: number | null;
  fc_ultima_utc?: string | null;
  fc_promedio_lpm?: number | null;
  fc_min_lpm?: number | null;
  fc_max_lpm?: number | null;
  sueno_promedio_min?: number | null;
  sueno_ultima_noche_min?: number | null;
  pasos_promedio_diario?: number | null;
  pasos_hoy?: number | null;
  alertas_activas: number;
  alertas_recientes: AlertaBiometricaOut[];
  series_diarias: SerieDiariaBiometricaOut[];
  series_horarias_fc?: SerieHorariaFcOut[];
}
