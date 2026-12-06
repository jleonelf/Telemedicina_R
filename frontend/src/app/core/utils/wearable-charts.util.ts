import { SerieDiariaBiometricaOut, SerieHorariaFcOut } from '../models/wearable.models';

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

const MESES_CORTOS = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

function formatFechaCorta(fechaIso: string): string {
  const parts = fechaIso.split('-');
  if (parts.length !== 3) return fechaIso.slice(5);
  const monthIdx = Number(parts[1]) - 1;
  const day = Number(parts[2]);
  const mes = MESES_CORTOS[monthIdx] ?? parts[1];
  return `${day} ${mes}`;
}

export interface ChartAxisTick {
  y: number;
  label: string;
}

export interface RichHrPoint {
  key: string;
  x: number;
  y: number;
  yMin: number | null;
  yMax: number | null;
  valor: number;
  minDia: number | null;
  maxDia: number | null;
  fecha: string;
  etiqueta: string;
  detalleFecha: string;
  lecturas: number | null;
  mostrarEtiquetaX: boolean;
  estado: 'normal' | 'alerta' | 'critico';
  color: string;
}

export interface RichHrChart {
  width: number;
  height: number;
  padLeft: number;
  padRight: number;
  padTop: number;
  padBottom: number;
  baselineY: number;
  polyline: string;
  areaPath: string;
  puntos: RichHrPoint[];
  yTicks: ChartAxisTick[];
  minVal: number;
  maxVal: number;
  normalBand: { yTop: number; height: number; minLpm: number; maxLpm: number } | null;
  criticalY: number | null;
  showValueLabels: boolean;
}

export function buildRichHeartRateChart(
  series: SerieDiariaBiometricaOut[],
  umbrales?: { fc_min_lpm: number; fc_max_lpm: number; fc_critica_max_lpm: number } | null,
): RichHrChart {
  const width = 420;
  const height = 196;
  const padLeft = 44;
  const padRight = 18;
  const padTop = 22;
  const padBottom = 32;
  const usableW = width - padLeft - padRight;
  const usableH = height - padTop - padBottom;
  const baselineY = padTop + usableH;

  const valid = series.filter(
    (s): s is SerieDiariaBiometricaOut & { fc_promedio_lpm: number } =>
      typeof s.fc_promedio_lpm === 'number' && s.fc_promedio_lpm > 0,
  );

  if (valid.length === 0) {
    return {
      width,
      height,
      padLeft,
      padRight,
      padTop,
      padBottom,
      baselineY,
      polyline: '',
      areaPath: '',
      puntos: [],
      yTicks: [],
      minVal: 0,
      maxVal: 0,
      normalBand: null,
      criticalY: null,
      showValueLabels: true,
    };
  }

  const allVals: number[] = [];
  for (const v of valid) {
    allVals.push(v.fc_promedio_lpm);
    if (typeof v.fc_min_lpm === 'number' && v.fc_min_lpm > 0) allVals.push(v.fc_min_lpm);
    if (typeof v.fc_max_lpm === 'number' && v.fc_max_lpm > 0) allVals.push(v.fc_max_lpm);
  }
  if (umbrales) {
    allVals.push(umbrales.fc_min_lpm, umbrales.fc_max_lpm);
  }

  const rawMin = Math.min(...allVals);
  const rawMax = Math.max(...allVals);
  const minVal = Math.max(30, Math.floor((rawMin - 10) / 10) * 10);
  const maxVal = Math.min(220, Math.ceil((rawMax + 10) / 10) * 10);
  const span = Math.max(20, maxVal - minVal);

  const toY = (val: number): number =>
    Number((padTop + usableH - ((val - minVal) / span) * usableH).toFixed(1));

  // 4–5 evenly spaced Y ticks
  const tickCount = 4;
  const yTicks: ChartAxisTick[] = [];
  for (let i = 0; i <= tickCount; i++) {
    const val = Math.round(minVal + (span * i) / tickCount);
    yTicks.push({ y: toY(val), label: `${val}` });
  }

  let normalBand: RichHrChart['normalBand'] = null;
  let criticalY: number | null = null;
  if (umbrales) {
    const bandTop = toY(Math.min(maxVal, umbrales.fc_max_lpm));
    const bandBottom = toY(Math.max(minVal, umbrales.fc_min_lpm));
    if (bandBottom > bandTop) {
      normalBand = {
        yTop: bandTop,
        height: Number((bandBottom - bandTop).toFixed(1)),
        minLpm: umbrales.fc_min_lpm,
        maxLpm: umbrales.fc_max_lpm,
      };
    }
    if (umbrales.fc_critica_max_lpm >= minVal && umbrales.fc_critica_max_lpm <= maxVal) {
      criticalY = toY(umbrales.fc_critica_max_lpm);
    }
  }

  const xStep = valid.length > 7 ? Math.ceil(valid.length / 6) : 1;
  const puntos: RichHrPoint[] = valid.map((item, idx) => {
    const x =
      valid.length === 1
        ? Number((padLeft + usableW / 2).toFixed(1))
        : valid.length === 2
          ? Number((padLeft + usableW * (idx === 0 ? 0.24 : 0.76)).toFixed(1))
          : Number((padLeft + (idx / (valid.length - 1)) * usableW).toFixed(1));
    const valor = Math.round(item.fc_promedio_lpm);
    const y = toY(item.fc_promedio_lpm);
    const minDia = typeof item.fc_min_lpm === 'number' && item.fc_min_lpm > 0 ? Math.round(item.fc_min_lpm) : null;
    const maxDia = typeof item.fc_max_lpm === 'number' && item.fc_max_lpm > 0 ? Math.round(item.fc_max_lpm) : null;

    let estado: RichHrPoint['estado'] = 'normal';
    let color = '#0f766e';
    if (umbrales) {
      if (valor >= umbrales.fc_critica_max_lpm || valor < umbrales.fc_min_lpm - 10) {
        estado = 'critico';
        color = '#e11d48';
      } else if (valor > umbrales.fc_max_lpm || valor < umbrales.fc_min_lpm) {
        estado = 'alerta';
        color = '#d97706';
      }
    }

    const etiqueta = formatFechaCorta(item.fecha);
    const mostrarEtiquetaX =
      idx === 0 || idx === valid.length - 1 || idx % xStep === 0;

    return {
      key: item.fecha,
      x,
      y,
      yMin: minDia != null ? toY(minDia) : null,
      yMax: maxDia != null ? toY(maxDia) : null,
      valor,
      minDia,
      maxDia,
      fecha: item.fecha,
      etiqueta,
      detalleFecha: `${etiqueta} (${item.fecha})`,
      lecturas: null,
      mostrarEtiquetaX,
      estado,
      color,
    };
  });

  const polyline = puntos.map((p) => `${p.x},${p.y}`).join(' ');
  const areaPath =
    puntos.length >= 2
      ? `M ${puntos[0].x},${baselineY} ` +
        puntos.map((p) => `L ${p.x},${p.y}`).join(' ') +
        ` L ${puntos[puntos.length - 1].x},${baselineY} Z`
      : '';

  return {
    width,
    height,
    padLeft,
    padRight,
    padTop,
    padBottom,
    baselineY,
    polyline,
    areaPath,
    puntos,
    yTicks,
    minVal,
    maxVal,
    normalBand,
    criticalY,
    showValueLabels: puntos.length <= 10,
  };
}

export function buildRichHourlyHeartRateChart(
  seriesHorarias: SerieHorariaFcOut[],
  umbrales?: { fc_min_lpm: number; fc_max_lpm: number; fc_critica_max_lpm: number } | null,
): RichHrChart {
  const width = 420;
  const height = 196;
  const padLeft = 44;
  const padRight = 18;
  const padTop = 22;
  const padBottom = 32;
  const usableW = width - padLeft - padRight;
  const usableH = height - padTop - padBottom;
  const baselineY = padTop + usableH;

  const valid = seriesHorarias.filter((s) => s.fc_promedio_lpm > 0);
  if (valid.length === 0) {
    return {
      width,
      height,
      padLeft,
      padRight,
      padTop,
      padBottom,
      baselineY,
      polyline: '',
      areaPath: '',
      puntos: [],
      yTicks: [],
      minVal: 0,
      maxVal: 0,
      normalBand: null,
      criticalY: null,
      showValueLabels: true,
    };
  }

  const allVals: number[] = [];
  for (const v of valid) {
    allVals.push(v.fc_promedio_lpm, v.fc_min_lpm, v.fc_max_lpm);
  }
  if (umbrales) {
    allVals.push(umbrales.fc_min_lpm, umbrales.fc_max_lpm);
  }

  const rawMin = Math.min(...allVals);
  const rawMax = Math.max(...allVals);
  const minVal = Math.max(30, Math.floor((rawMin - 10) / 10) * 10);
  const maxVal = Math.min(220, Math.ceil((rawMax + 10) / 10) * 10);
  const span = Math.max(20, maxVal - minVal);

  const toY = (val: number): number =>
    Number((padTop + usableH - ((val - minVal) / span) * usableH).toFixed(1));

  const tickCount = 4;
  const yTicks: ChartAxisTick[] = [];
  for (let i = 0; i <= tickCount; i++) {
    const val = Math.round(minVal + (span * i) / tickCount);
    yTicks.push({ y: toY(val), label: `${val}` });
  }

  let normalBand: RichHrChart['normalBand'] = null;
  let criticalY: number | null = null;
  if (umbrales) {
    const bandTop = toY(Math.min(maxVal, umbrales.fc_max_lpm));
    const bandBottom = toY(Math.max(minVal, umbrales.fc_min_lpm));
    if (bandBottom > bandTop) {
      normalBand = {
        yTop: bandTop,
        height: Number((bandBottom - bandTop).toFixed(1)),
        minLpm: umbrales.fc_min_lpm,
        maxLpm: umbrales.fc_max_lpm,
      };
    }
    if (umbrales.fc_critica_max_lpm >= minVal && umbrales.fc_critica_max_lpm <= maxVal) {
      criticalY = toY(umbrales.fc_critica_max_lpm);
    }
  }

  const multiDia = new Set(valid.map((v) => v.fecha)).size > 1;
  const xStep = valid.length > 6 ? Math.ceil(valid.length / 5) : 1;

  const puntos: RichHrPoint[] = valid.map((item, idx) => {
    const x =
      valid.length === 1
        ? Number((padLeft + usableW / 2).toFixed(1))
        : Number((padLeft + (idx / (valid.length - 1)) * usableW).toFixed(1));
    const valor = Math.round(item.fc_promedio_lpm);
    const y = toY(item.fc_promedio_lpm);
    const minDia = Math.round(item.fc_min_lpm);
    const maxDia = Math.round(item.fc_max_lpm);

    let estado: RichHrPoint['estado'] = 'normal';
    let color = '#0f766e';
    if (umbrales) {
      if (valor >= umbrales.fc_critica_max_lpm || valor < umbrales.fc_min_lpm - 10) {
        estado = 'critico';
        color = '#e11d48';
      } else if (valor > umbrales.fc_max_lpm || valor < umbrales.fc_min_lpm) {
        estado = 'alerta';
        color = '#d97706';
      }
    }

    const diaCorto = formatFechaCorta(item.fecha);
    const prevDia = idx > 0 ? valid[idx - 1].fecha : null;
    const etiqueta = multiDia && (idx === 0 || item.fecha !== prevDia)
      ? `${diaCorto} ${item.hora}`
      : item.hora;
    const mostrarEtiquetaX =
      idx === 0 || idx === valid.length - 1 || idx % xStep === 0;

    return {
      key: item.hora_iso,
      x,
      y,
      yMin: toY(minDia),
      yMax: toY(maxDia),
      valor,
      minDia,
      maxDia,
      fecha: item.fecha,
      etiqueta,
      detalleFecha: `${diaCorto} · ${item.hora}`,
      lecturas: item.lecturas,
      mostrarEtiquetaX,
      estado,
      color,
    };
  });

  const polyline = puntos.map((p) => `${p.x},${p.y}`).join(' ');
  const areaPath =
    puntos.length >= 2
      ? `M ${puntos[0].x},${baselineY} ` +
        puntos.map((p) => `L ${p.x},${p.y}`).join(' ') +
        ` L ${puntos[puntos.length - 1].x},${baselineY} Z`
      : '';

  return {
    width,
    height,
    padLeft,
    padRight,
    padTop,
    padBottom,
    baselineY,
    polyline,
    areaPath,
    puntos,
    yTicks,
    minVal,
    maxVal,
    normalBand,
    criticalY,
    showValueLabels: puntos.length <= 8,
  };
}

export interface RichBarItem {
  x: number;
  y: number;
  centerX: number;
  width: number;
  height: number;
  valor: number;
  valorLabel: string;
  fecha: string;
  etiqueta: string;
  cumpleMeta: boolean;
}

export interface RichBarChart {
  width: number;
  height: number;
  padLeft: number;
  padRight: number;
  padTop: number;
  padBottom: number;
  baselineY: number;
  barras: RichBarItem[];
  yTicks: ChartAxisTick[];
  goalY: number | null;
  goalLabel: string;
  showValueLabels: boolean;
}

export function buildRichSleepChart(
  series: SerieDiariaBiometricaOut[],
  metaMinutos = 420,
): RichBarChart {
  const width = 420;
  const height = 196;
  const padLeft = 40;
  const padRight = 18;
  const padTop = 22;
  const padBottom = 32;
  const usableW = width - padLeft - padRight;
  const usableH = height - padTop - padBottom;
  const baselineY = padTop + usableH;
  const metaHoras = Number((metaMinutos / 60).toFixed(1));

  const valid = series.filter(
    (s): s is SerieDiariaBiometricaOut & { sueno_minutos: number } =>
      typeof s.sueno_minutos === 'number' && s.sueno_minutos > 0,
  );

  if (valid.length === 0) {
    return {
      width,
      height,
      padLeft,
      padRight,
      padTop,
      padBottom,
      baselineY,
      barras: [],
      yTicks: [],
      goalY: null,
      goalLabel: `${metaHoras}h`,
      showValueLabels: true,
    };
  }

  const maxData = Math.max(...valid.map((v) => v.sueno_minutos / 60), metaHoras);
  const maxHoras = Math.max(8, Math.ceil(maxData / 2) * 2);
  const toY = (hVal: number): number =>
    Number((padTop + usableH - (hVal / maxHoras) * usableH).toFixed(1));

  const yTicks: ChartAxisTick[] = [];
  const stepH = maxHoras <= 8 ? 2 : Math.ceil(maxHoras / 4);
  for (let hVal = 0; hVal <= maxHoras; hVal += stepH) {
    yTicks.push({ y: toY(hVal), label: `${hVal}h` });
  }

  const step = usableW / valid.length;
  const barW = Math.max(14, Math.min(44, step * 0.48));

  const barras: RichBarItem[] = valid.map((item, idx) => {
    const horas = Number((item.sueno_minutos / 60).toFixed(1));
    const barH = Math.max(6, (horas / maxHoras) * usableH);
    const x = Number((padLeft + idx * step + (step - barW) / 2).toFixed(1));
    const y = Number((baselineY - barH).toFixed(1));
    return {
      x,
      y,
      centerX: Number((x + barW / 2).toFixed(1)),
      width: Number(barW.toFixed(1)),
      height: Number(barH.toFixed(1)),
      valor: horas,
      valorLabel: `${horas} h`,
      fecha: item.fecha,
      etiqueta: formatFechaCorta(item.fecha),
      cumpleMeta: horas >= metaHoras,
    };
  });

  return {
    width,
    height,
    padLeft,
    padRight,
    padTop,
    padBottom,
    baselineY,
    barras,
    yTicks,
    goalY: metaHoras > 0 && metaHoras <= maxHoras ? toY(metaHoras) : null,
    goalLabel: `Meta ${metaHoras}h`,
    showValueLabels: barras.length <= 12,
  };
}

export function buildRichStepsChart(
  series: SerieDiariaBiometricaOut[],
  metaPasos = 6000,
): RichBarChart {
  const width = 860;
  const height = 186;
  const padLeft = 48;
  const padRight = 20;
  const padTop = 22;
  const padBottom = 30;
  const usableW = width - padLeft - padRight;
  const usableH = height - padTop - padBottom;
  const baselineY = padTop + usableH;

  const valid = series.filter(
    (s): s is SerieDiariaBiometricaOut & { pasos_total: number } =>
      typeof s.pasos_total === 'number' && s.pasos_total > 0,
  );

  if (valid.length === 0) {
    return {
      width,
      height,
      padLeft,
      padRight,
      padTop,
      padBottom,
      baselineY,
      barras: [],
      yTicks: [],
      goalY: null,
      goalLabel: `Meta ${metaPasos}`,
      showValueLabels: true,
    };
  }

  const maxData = Math.max(...valid.map((v) => v.pasos_total), metaPasos);
  const maxPasos = Math.max(2000, Math.ceil(maxData / 2000) * 2000);
  const toY = (val: number): number =>
    Number((padTop + usableH - (val / maxPasos) * usableH).toFixed(1));

  const yTicks: ChartAxisTick[] = [];
  for (let i = 0; i <= 4; i++) {
    const val = Math.round((maxPasos * i) / 4);
    const label = val === 0 ? '0' : val >= 1000 ? `${(val / 1000).toFixed(val % 1000 === 0 ? 0 : 1)}k` : `${val}`;
    yTicks.push({ y: toY(val), label });
  }

  const step = usableW / valid.length;
  const barW = Math.max(16, Math.min(54, step * 0.42));

  const barras: RichBarItem[] = valid.map((item, idx) => {
    const pasos = Math.round(item.pasos_total);
    const barH = Math.max(6, (pasos / maxPasos) * usableH);
    const x = Number((padLeft + idx * step + (step - barW) / 2).toFixed(1));
    const y = Number((baselineY - barH).toFixed(1));
    return {
      x,
      y,
      centerX: Number((x + barW / 2).toFixed(1)),
      width: Number(barW.toFixed(1)),
      height: Number(barH.toFixed(1)),
      valor: pasos,
      valorLabel: pasos.toLocaleString('es-BO'),
      fecha: item.fecha,
      etiqueta: formatFechaCorta(item.fecha),
      cumpleMeta: pasos >= metaPasos,
    };
  });

  return {
    width,
    height,
    padLeft,
    padRight,
    padTop,
    padBottom,
    baselineY,
    barras,
    yTicks,
    goalY: metaPasos > 0 && metaPasos <= maxPasos ? toY(metaPasos) : null,
    goalLabel: `Meta ${metaPasos.toLocaleString('es-BO')}`,
    showValueLabels: barras.length <= 14,
  };
}
