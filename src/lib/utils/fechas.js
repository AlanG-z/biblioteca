const MS_POR_DIA = 24 * 60 * 60 * 1000;

/**
 * Fecha de hoy en formato YYYY-MM-DD (hora local)
 * @returns {string}
 */
export function hoyISO() {
  return new Date().toLocaleDateString('en-CA');
}

/** @param {string} iso */
function aUTC(iso) {
  const [anio, mes, dia] = iso.split('-').map(Number);
  return Date.UTC(anio, mes - 1, dia);
}

/**
 * Días entre dos fechas YYYY-MM-DD (positivo si "hasta" es posterior a "desde")
 * @param {string} desde
 * @param {string} hasta
 * @returns {number}
 */
export function diasEntre(desde, hasta) {
  return Math.round((aUTC(hasta) - aUTC(desde)) / MS_POR_DIA);
}

/**
 * Suma (o resta) días a una fecha YYYY-MM-DD y devuelve el mismo formato.
 * @param {string} iso
 * @param {number} dias
 * @returns {string}
 */
export function sumarDias(iso, dias) {
  const [anio, mes, dia] = iso.split('-').map(Number);
  const fecha = new Date(Date.UTC(anio, mes - 1, dia + dias));
  return fecha.toISOString().slice(0, 10);
}