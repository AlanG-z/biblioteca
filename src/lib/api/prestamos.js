import { supabase } from '#lib/supabase.js';
import { hoyISO, diasEntre } from '#lib/utils/fechas.js';

/**
 * @typedef {object} MultaPrestamo
 * @property {number} id
 * @property {number} diasAtraso
 * @property {number} monto
 * @property {boolean} pagada
 */

/**
 * @typedef {object} LibroPrestamo
 * @property {number} id
 * @property {string} titulo
 * @property {string} autor
 * @property {string | null} portada
 */

/**
 * @typedef {object} Prestamo
 * @property {number} id
 * @property {string} usuarioNombre
 * @property {LibroPrestamo | null} libro
 * @property {string} fechaPrestamo
 * @property {string} fechaPrevista
 * @property {string | null} fechaReal
 * @property {string} estado
 * @property {number} diasAtraso
 * @property {number} diasRestantes
 * @property {MultaPrestamo | null} multa
 */

/**
 * Llama a la función SQL que descuenta stock, valida multas y crea el préstamo
 * @param {number} libroId
 */
export async function pedirPrestamo(libroId) {
  const { data, error } = await supabase.rpc('pedir_prestamo', { p_libro_id: libroId });
  return { prestamo: data ?? null, error: error ? error.message : null };
}

/**
 * ¿Tiene el usuario al menos una multa impaga?
 * @param {string} usuarioId
 */
export async function tieneMultasImpagas(usuarioId) {
  const { data, error } = await supabase
    .from('prestamos')
    .select('id, multas!inner(id, pagada)')
    .eq('usuario_id', usuarioId)
    .eq('multas.pagada', false)
    .limit(1);

  if (error) throw new Error(error.message);
  return data.length > 0;
}

/**
 * ¿Tiene el usuario un préstamo atrasado? (sin devolver y con la fecha prevista vencida)
 * @param {string} usuarioId
 */
export async function tienePrestamoAtrasado(usuarioId) {
  const { data, error } = await supabase
    .from('prestamos')
    .select('id')
    .eq('usuario_id', usuarioId)
    .is('fecha_devolucion_real', null)
    .lt('fecha_devolucion_prevista', hoyISO())
    .limit(1);

  if (error) throw new Error(error.message);
  return data.length > 0;
}

/**
 * Motivo por el que el usuario no puede pedir un préstamo nuevo, o null si puede.
 * Nunca lanza: si falla la consulta deja pasar y la RPC vuelve a validar en el servidor.
 * @param {string} usuarioId
 * @returns {Promise<string | null>}
 */
export async function motivoBloqueoPrestamo(usuarioId) {
  try {
    const [multaImpaga, atrasado] = await Promise.all([
      tieneMultasImpagas(usuarioId),
      tienePrestamoAtrasado(usuarioId)
    ]);

    if (multaImpaga) {
      return 'Tenés una multa impaga. Hasta que no la pagues no vas a poder pedir libros nuevos.';
    }
    if (atrasado) {
      return 'Tenés un libro atrasado. Devuélvelo antes de pedir un préstamo nuevo.';
    }
  } catch {
    // sin red o sin permisos no bloqueamos: en el servidor la RPC valida igual
  }
  return null;
}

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
 * @returns {Prestamo}
 */
function normalizarPrestamo(fila) {
  const multa = desanidar(fila.multas);
  const libro = desanidar(fila.libros);
  const perfil = desanidar(fila.perfiles);
  const hoy = hoyISO();

  let estado = fila.estado;
  let diasAtraso = 0;
  let diasRestantes = 0;

  if (fila.fecha_devolucion_real === null) {
    // el estado "atrasado" se calcula acá, así no depende de ejecutar marcar_atrasados()
    diasAtraso = Math.max(0, diasEntre(fila.fecha_devolucion_prevista, hoy));
    diasRestantes = Math.max(0, diasEntre(hoy, fila.fecha_devolucion_prevista));
    if (diasAtraso > 0) estado = 'atrasado';
  }

  return {
    id: fila.id,
    usuarioNombre: perfil?.nombre ?? 'Usuario sin nombre',
    libro,
    fechaPrestamo: fila.fecha_prestamo,
    fechaPrevista: fila.fecha_devolucion_prevista,
    fechaReal: fila.fecha_devolucion_real,
    estado,
    diasAtraso,
    diasRestantes,
    multa: multa
      ? {
          id: multa.id,
          diasAtraso: Number(multa.dias_atraso),
          monto: Number(multa.monto),
          pagada: multa.pagada
        }
      : null
  };
}

/** Columnas comunes a "mis préstamos" y al listado de administración */
const COLUMNAS =
  'id, usuario_id, fecha_prestamo, fecha_devolucion_prevista, fecha_devolucion_real, estado, ' +
  'libros(id, titulo, autor, portada), multas(id, dias_atraso, monto, pagada)';

/**
 * Préstamos de un usuario, del más reciente al más antiguo
 * @param {string} usuarioId
 */
export async function getMisPrestamos(usuarioId) {
  const { data, error } = await supabase
    .from('prestamos')
    .select(COLUMNAS)
    .eq('usuario_id', usuarioId)
    .order('fecha_prestamo', { ascending: false })
    .order('id', { ascending: false });

  if (error) throw new Error(error.message);
  return data.map(normalizarPrestamo);
}

/** Todos los préstamos, con el nombre del usuario y del libro (solo admin) */
export async function getPrestamos() {
  const { data, error } = await supabase
    .from('prestamos')
    .select(`${COLUMNAS}, perfiles(nombre)`)
    .order('fecha_prestamo', { ascending: false })
    .order('id', { ascending: false });

  if (error) throw new Error(error.message);
  return data.map(normalizarPrestamo);
}

/**
 * Registra la devolución de un préstamo. La base genera la multa y ajusta el stock
 * cuando la devolución llega después de la fecha prevista.
 * @param {number} prestamoId
 * @returns {Promise<{ error: string | null }>}
 */
export async function registrarDevolucion(prestamoId) {
  const { data, error } = await supabase
    .from('prestamos')
    .update({ fecha_devolucion_real: hoyISO(), estado: 'devuelto' })
    .eq('id', prestamoId)
    .is('fecha_devolucion_real', null)
    .select('id');

  if (error) {
    if (error.code === '42501') {
      return { error: 'No tenés permisos para registrar devoluciones.' };
    }
    return { error: error.message };
  }

  // RLS no devuelve error cuando bloquea: simplemente no actualiza ninguna fila
  if (!data || data.length === 0) {
    return { error: 'No se pudo registrar la devolución. ¿Tenés permisos de administrador?' };
  }

  return { error: null };
}
