import { hoyISO, diasEntre } from '#lib/utils/fechas.js';

/**
 * Precio base de cada préstamo, en pesos. Se paga al devolver el libro
 * dentro del plazo acordado.
 */
export const PRECIO_PRESTAMO = 2000;

/**
 * Interés que se suma por cada día de atraso, en pesos.
 * Se acumula desde que pasa la fecha de devolución prevista.
 */
export const INTERES_POR_DIA = 100;

/**
 * Días de atraso de un préstamo: desde la fecha prevista hasta la devolución.
 * Si todavía no se devolvió, cuenta hasta hoy.
 * @param {string} fechaPrevista
 * @param {string | null} fechaReal
 * @returns {number}
 */
export function diasDeAtraso(fechaPrevista, fechaReal) {
  return Math.max(0, diasEntre(fechaPrevista, fechaReal ?? hoyISO()));
}

/**
 * Interés acumulado por el atraso de un préstamo.
 * @param {string} fechaPrevista
 * @param {string | null} fechaReal
 * @returns {number}
 */
export function calcularInteres(fechaPrevista, fechaReal) {
  return diasDeAtraso(fechaPrevista, fechaReal) * INTERES_POR_DIA;
}

/**
 * Total a pagar por un préstamo: precio base más el interés acumulado.
 * @param {string} fechaPrevista
 * @param {string | null} fechaReal
 * @returns {number}
 */
export function calcularTotalPrestamo(fechaPrevista, fechaReal) {
  return PRECIO_PRESTAMO + calcularInteres(fechaPrevista, fechaReal);
}
