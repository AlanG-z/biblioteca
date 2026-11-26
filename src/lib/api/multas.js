import { supabase } from '#lib/supabase.js';
import { hoyISO } from '#lib/utils/fechas.js';

/**
 * @typedef {object} LibroMulta
 * @property {number} id
 * @property {string} titulo
 * @property {string} autor
 */

/**
 * @typedef {object} Multa
 * @property {number} id
 * @property {number} prestamoId
 * @property {number} diasAtraso
 * @property {number} monto
 * @property {boolean} pagada
 * @property {string | null} fechaPago
 * @property {string} usuarioNombre
 * @property {LibroMulta | null} libro
 * @property {string | null} fechaPrestamo
 * @property {string | null} fechaPrevista
 * @property {string | null} fechaReal
 */

/**
 * Las relaciones 1 a 1 de PostgREST pueden venir como objeto, arreglo o null.
 * @param {any} valor
 * @returns {any}
 */
function desanidar(valor) {
  if (Array.isArray(valor)) return valor[0] ?? null;
  return valor ?? null;
}

/**
 * Convierte la fila de la base al formato que usan los componentes.
 * @param {any} fila
 * @returns {Multa}
 */
function normalizarMulta(fila) {
  const prestamo = desanidar(fila.prestamos);
  const libro = desanidar(prestamo?.libros);
  const perfil = desanidar(prestamo?.perfiles);

  return {
    id: fila.id,
    prestamoId: fila.prestamo_id,
    diasAtraso: Number(fila.dias_atraso),
    monto: Number(fila.monto),
    pagada: fila.pagada,
    fechaPago: fila.fecha_pago ?? null,
    usuarioNombre: perfil?.nombre ?? 'Usuario sin nombre',
    libro,
    fechaPrestamo: prestamo?.fecha_prestamo ?? null,
    fechaPrevista: prestamo?.fecha_devolucion_prevista ?? null,
    fechaReal: prestamo?.fecha_devolucion_real ?? null
  };
}

const COLUMNAS =
  'id, prestamo_id, dias_atraso, monto, pagada, fecha_pago, ' +
  'prestamos(id, fecha_prestamo, fecha_devolucion_prevista, fecha_devolucion_real, ' +
  'libros(id, titulo, autor), perfiles(nombre))';

/** Todas las multas, primero las pendientes y después las pagadas (solo admin) */
export async function getMultas() {
  const { data, error } = await supabase
    .from('multas')
    .select(COLUMNAS)
    .order('pagada', { ascending: true })
    .order('id', { ascending: false });

  if (error) throw new Error(error.message);
  return data.map(normalizarMulta);
}

/**
 * Marca una multa como pagada con la fecha de hoy.
 * @param {number} multaId
 * @returns {Promise<{ error: string | null }>}
 */
export async function pagarMulta(multaId) {
  const { data, error } = await supabase
    .from('multas')
    .update({ pagada: true, fecha_pago: hoyISO() })
    .eq('id', multaId)
    .eq('pagada', false)
    .select('id');

  if (error) {
    if (error.code === '42501') {
      return { error: 'No tenés permisos para registrar pagos de multas.' };
    }
    return { error: error.message };
  }

  // RLS no devuelve error cuando bloquea: simplemente no actualiza ninguna fila
  if (!data || data.length === 0) {
    return { error: 'No se pudo registrar el pago. ¿Tenés permisos de administrador?' };
  }

  return { error: null };
}
