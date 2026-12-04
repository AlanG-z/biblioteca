import { supabase } from '#lib/supabase.js';
import { hoyISO, diasEntre } from '#lib/utils/fechas.js';
import { PRECIO_PRESTAMO, calcularInteres } from '#lib/utils/costos.js';

/**
 * @typedef {object} LibroPrestamo
 * @property {number} id
 * @property {string} titulo
 * @property {string} autor
 * @property {string | null} portada
 * @property {string | null} categoria
 */

/**
 * @typedef {object} Prestamo
 * @property {number} id
 * @property {string} usuarioId
 * @property {string} usuarioNombre
 * @property {string | null} usuarioEmail
 * @property {LibroPrestamo | null} libro
 * @property {string} fechaPrestamo
 * @property {string} fechaPrevista
 * @property {string | null} fechaReal
 * @property {string} estado
 * @property {number} diasAtraso
 * @property {number} diasRestantes
 * @property {number} precioBase
 * @property {number} interes
 * @property {number} total
 * @property {string | null} registradoPorId
 * @property {string | null} registradoPorNombre
 */

/** Columnas de la tabla; los nombres de usuario se resuelven con un mapa de perfiles. */
const COLUMNAS =
  'id, usuario_id, registrado_por, fecha_prestamo, fecha_devolucion_prevista, ' +
  'fecha_devolucion_real, estado, libros(id, titulo, autor, portada, categorias(nombre))';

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
 * Aplana el libro y su categoría para que el préstamo tenga todo lo necesario.
 * @param {any} valor
 * @returns {LibroPrestamo | null}
 */
function normalizarLibro(valor) {
  const libro = desanidar(valor);
  if (!libro) return null;

  return {
    id: libro.id,
    titulo: libro.titulo,
    autor: libro.autor,
    portada: libro.portada,
    categoria: desanidar(libro.categorias)?.nombre ?? null
  };
}

/**
 * Mapa id → perfil para resolver nombres de clientes y administradores.
 * @returns {Promise<Map<string, any>>}
 */
async function getPerfilesMap() {
  const { data, error } = await supabase.from('perfiles').select('id, nombre, email, rol');
  if (error) throw new Error(error.message);

  /** @type {Map<string, any>} */
  const mapa = new Map();
  for (const perfil of data ?? []) mapa.set(perfil.id, perfil);
  return mapa;
}

/**
 * Convierte la fila de la base al formato que usan los componentes.
 * @param {any} fila
 * @param {Map<string, any>} perfiles
 * @returns {Prestamo}
 */
function normalizarPrestamo(fila, perfiles) {
  const libro = normalizarLibro(fila.libros);
  const usuario = perfiles.get(fila.usuario_id);
  const registrador = fila.registrado_por ? perfiles.get(fila.registrado_por) : null;
  const hoy = hoyISO();

  let estado = fila.estado;
  let diasAtraso = 0;
  let diasRestantes = 0;

  if (fila.fecha_devolucion_real === null) {
    // el estado "atrasado" se calcula acá, así no depende de ejecutar marcar_atrasados()
    diasAtraso = Math.max(0, diasEntre(fila.fecha_devolucion_prevista, hoy));
    diasRestantes = Math.max(0, diasEntre(hoy, fila.fecha_devolucion_prevista));
    estado = diasAtraso > 0 ? 'atrasado' : 'activo';
  } else {
    // devolución tardía: el interés queda fijo según los días transcurridos
    estado = 'devuelto';
    diasAtraso = Math.max(
      0,
      diasEntre(fila.fecha_devolucion_prevista, fila.fecha_devolucion_real)
    );
  }

  const interes = calcularInteres(fila.fecha_devolucion_prevista, fila.fecha_devolucion_real);

  return {
    id: fila.id,
    usuarioId: fila.usuario_id,
    usuarioNombre: usuario?.nombre ?? 'Cliente sin nombre',
    usuarioEmail: usuario?.email ?? null,
    libro,
    fechaPrestamo: fila.fecha_prestamo,
    fechaPrevista: fila.fecha_devolucion_prevista,
    fechaReal: fila.fecha_devolucion_real,
    estado,
    diasAtraso,
    diasRestantes,
    precioBase: PRECIO_PRESTAMO,
    interes,
    total: PRECIO_PRESTAMO + interes,
    registradoPorId: fila.registrado_por ?? null,
    registradoPorNombre: fila.registrado_por
      ? (registrador?.nombre ?? 'Administrador eliminado')
      : null
  };
}

/**
 * Traduce los errores de las RPC de préstamos.
 * @param {any} error
 * @returns {string}
 */
function traducirError(error) {
  if (error?.code === '42501') {
    return 'No tenés permisos para esta acción.';
  }
  return error?.message ?? 'Ocurrió un error inesperado.';
}

/**
 * Todos los préstamos, con el cliente y el administrador que los registró.
 * @returns {Promise<Prestamo[]>}
 */
export async function getPrestamos() {
  const [consulta, perfiles] = await Promise.all([
    supabase
      .from('prestamos')
      .select(COLUMNAS)
      .order('fecha_prestamo', { ascending: false })
      .order('id', { ascending: false }),
    getPerfilesMap()
  ]);

  if (consulta.error) throw new Error(consulta.error.message);
  return (consulta.data ?? []).map((fila) => normalizarPrestamo(fila, perfiles));
}

/**
 * Préstamos de un cliente, del más reciente al más antiguo.
 * @param {string} usuarioId
 * @returns {Promise<Prestamo[]>}
 */
export async function getPrestamosDeUsuario(usuarioId) {
  const [consulta, perfiles] = await Promise.all([
    supabase
      .from('prestamos')
      .select(COLUMNAS)
      .eq('usuario_id', usuarioId)
      .order('fecha_prestamo', { ascending: false })
      .order('id', { ascending: false }),
    getPerfilesMap()
  ]);

  if (consulta.error) throw new Error(consulta.error.message);
  return (consulta.data ?? []).map((fila) => normalizarPrestamo(fila, perfiles));
}

/**
 * @param {number} id
 * @returns {Promise<Prestamo | null>}
 */
export async function getPrestamo(id) {
  const [consulta, perfiles] = await Promise.all([
    supabase.from('prestamos').select(COLUMNAS).eq('id', id).maybeSingle(),
    getPerfilesMap()
  ]);

  if (consulta.error) throw new Error(consulta.error.message);
  return consulta.data ? normalizarPrestamo(consulta.data, perfiles) : null;
}

/**
 * Registra un préstamo a nombre de un cliente.
 * @param {{ usuarioId: string, libroId: number, fechaPrestamo: string, fechaPrevista: string }} datos
 * @returns {Promise<{ prestamo: any, error: string | null }>}
 */
export async function crearPrestamo({ usuarioId, libroId, fechaPrestamo, fechaPrevista }) {
  const { data, error } = await supabase.rpc('crear_prestamo', {
    p_usuario_id: usuarioId,
    p_libro_id: libroId,
    p_fecha_prestamo: fechaPrestamo,
    p_fecha_devolucion_prevista: fechaPrevista
  });

  return {
    prestamo: data ?? null,
    error: error ? traducirError(error) : null
  };
}

/**
 * Edita un préstamo que todavía no fue devuelto.
 * @param {{ id: number, usuarioId: string, libroId: number, fechaPrestamo: string, fechaPrevista: string }} datos
 * @returns {Promise<{ prestamo: any, error: string | null }>}
 */
export async function editarPrestamo({ id, usuarioId, libroId, fechaPrestamo, fechaPrevista }) {
  const { data, error } = await supabase.rpc('editar_prestamo', {
    p_id: id,
    p_usuario_id: usuarioId,
    p_libro_id: libroId,
    p_fecha_prestamo: fechaPrestamo,
    p_fecha_devolucion_prevista: fechaPrevista
  });

  return {
    prestamo: data ?? null,
    error: error ? traducirError(error) : null
  };
}

/**
 * Registra la devolución y repone el stock del libro.
 * @param {number} prestamoId
 * @returns {Promise<{ error: string | null }>}
 */
export async function registrarDevolucion(prestamoId) {
  const { data, error } = await supabase.rpc('devolver_prestamo', { p_id: prestamoId });

  if (error) return { error: traducirError(error) };
  if (!data) return { error: 'No se pudo registrar la devolución.' };

  return { error: null };
}
