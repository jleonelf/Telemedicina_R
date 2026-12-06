import { SerieDiariaBiometricaOut } from '../models/wearable.models';

export interface SvgPunto {
  x: number;
  y: number;
  valor: number;
  fecha: string;
  etiqueta: string;
}

export interface SvgBarra {
  x: number;
  y: number;
  width: number;
  height: number;
  horas: number;
  fecha: string;
  etiqueta: string;
}

/**
 * Calcula puntos SVG (viewBox 320x120) para la polilínea de frecuencia cardíaca.
 */
export function buildHeartRateChart(series: SerieDiariaBiometricaOut[]): {
  polyline: string;
  puntos: SvgPunto[];
  minVal: number;
  maxVal: number;
} {
  const valid = series.filter(
    (s): s is SerieDiariaBiometricaOut & { fc_promedio_lpm: number } =>
      typeof s.fc_promedio_lpm === 'number' && s.fc_promedio_lpm > 0,
  );
  if (valid.length === 0) {
    return { polyline: '', puntos: [], minVal: 0, maxVal: 0 };
  }

  const values = valid.map((v) => v.fc_promedio_lpm);
  const rawMin = Math.min(...values);
  const rawMax = Math.max(...values);
  const minVal = Math.max(30, Math.floor((rawMin - 8) / 5) * 5);
  const maxVal = Math.min(220, Math.ceil((rawMax + 8) / 5) * 5);
  const span = Math.max(10, maxVal - minVal);

  const w = 320;
  const h = 120;
  const padX = 14;
  const padY = 14;
  const usableW = w - padX * 2;
  const usableH = h - padY * 2;

  const puntos: SvgPunto[] = valid.map((item, idx) => {
    const x =
      valid.length === 1
        ? w / 2
        : Number((padX + (idx / (valid.length - 1)) * usableW).toFixed(1));
    const ratio = (item.fc_promedio_lpm - minVal) / span;
    const y = Number((padY + usableH - ratio * usableH).toFixed(1));
    return {
      x,
      y,
      valor: Math.round(item.fc_promedio_lpm),
      fecha: item.fecha,
      etiqueta: item.fecha.slice(5),
    };
  });

  const polyline = puntos.map((p) => `${p.x},${p.y}`).join(' ');
  return { polyline, puntos, minVal, maxVal };
}

/**
 * Calcula barras SVG (viewBox 320x120) para las horas de sueño por noche.
 */
export function buildSleepChart(series: SerieDiariaBiometricaOut[]): SvgBarra[] {
  const valid = series.filter(
    (s): s is SerieDiariaBiometricaOut & { sueno_minutos: number } =>
      typeof s.sueno_minutos === 'number' && s.sueno_minutos > 0,
  );
  if (valid.length === 0) return [];

  const maxHoras = Math.max(
    8,
    ...valid.map((v) => v.sueno_minutos / 60),
  );
  const w = 320;
  const h = 120;
  const padX = 12;
  const padY = 14;
  const usableW = w - padX * 2;
  const usableH = h - padY * 2;
  const step = usableW / valid.length;
  const barW = Math.max(8, Math.min(28, step * 0.62));

  return valid.map((item, idx) => {
    const horas = Number((item.sueno_minutos / 60).toFixed(1));
    const barH = Math.max(4, (horas / maxHoras) * usableH);
    const x = Number((padX + idx * step + (step - barW) / 2).toFixed(1));
    const y = Number((padY + usableH - barH).toFixed(1));
    return {
      x,
      y,
      width: Number(barW.toFixed(1)),
      height: Number(barH.toFixed(1)),
      horas,
      fecha: item.fecha,
      etiqueta: item.fecha.slice(5),
    };
  });
}
