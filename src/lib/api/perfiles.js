import { supabase } from '#lib/supabase.js';

/**
 * @typedef {object} Perfil
 * @property {string} id
 * @property {string} nombre
 * @property {string | null} email
 * @property {'admin' | 'superadmin' | 'cliente'} rol
 * @property {boolean} [activo]
 */

const COLUMNAS = 'id, nombre, email, rol, activo';

/**
 * Traduce los errores de las RPC de clientes.
 * @param {any} error
 * @returns {string}
 */
function traducirError(error) {
  if (error?.code === '42501') {
    return 'No tenés permisos para esta acción.';
  }
  if (error?.code === '23505') {
    return 'Ya existe un usuario con ese email.';
  }
  return error?.message ?? 'Ocurrió un error inesperado.';
}

/**
 * Todos los perfiles (sólo admin/superadmin).
 * @returns {Promise<Perfil[]>}
 */
export async function getPerfiles() {
  const { data, error } = await supabase
    .from('perfiles')
    .select(COLUMNAS)
    .order('nombre');

  if (error) throw new Error(error.message);
  return data ?? [];
}

/**
 * Fichas de clientes, ordenadas por nombre.
 * @returns {Promise<Perfil[]>}
 */
export async function getClientes() {
  const { data, error } = await supabase
    .from('perfiles')
    .select(COLUMNAS)
    .eq('rol', 'cliente')
    .order('nombre');

  if (error) throw new Error(error.message);
  return data ?? [];
}

/**
 * @param {string} id
 * @returns {Promise<Perfil | null>}
 */
export async function getPerfil(id) {
  const { data, error } = await supabase
    .from('perfiles')
    .select(COLUMNAS)
    .eq('id', id)
    .maybeSingle();

  if (error) throw new Error(error.message);
  return data ?? null;
}

/**
 * Crea una ficha de cliente (sin cuenta de Auth).
 * @param {string} nombre
 * @param {string} email
 * @returns {Promise<{ perfil: Perfil | null, error: string | null }>}
 */
export async function crearCliente(nombre, email) {
  const { data, error } = await supabase.rpc('crear_cliente', {
    p_nombre: nombre,
    p_email: email
  });

  return {
    perfil: data ?? null,
    error: error ? traducirError(error) : null
  };
}

/**
 * Actualiza nombre y email de una ficha de cliente.
 * @param {string} id
 * @param {string} nombre
 * @param {string} email
 * @returns {Promise<{ perfil: Perfil | null, error: string | null }>}
 */
export async function actualizarCliente(id, nombre, email) {
  const { data, error } = await supabase.rpc('actualizar_cliente', {
    p_id: id,
    p_nombre: nombre,
    p_email: email
  });

  return {
    perfil: data ?? null,
    error: error ? traducirError(error) : null
  };
}
