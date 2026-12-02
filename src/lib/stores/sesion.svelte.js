import { supabase } from '#lib/supabase.js';
import { esRolAdmin } from '#lib/utils/roles.js';

/**
 * @typedef {object} Perfil
 * @property {string} [id]      uuid del perfil
 * @property {string} [nombre]  Nombre visible del usuario
 * @property {string} [email]   Email de contacto
 * @property {string} [rol]     'admin' | 'superadmin' | 'cliente'
 */

/**
 * Estado global de la sesión (reactivo con runes).
 *
 * @type {{ usuario: import('@supabase/supabase-js').User | null, perfil: Perfil | null, cargando: boolean }}
 */
export const sesion = $state({
  usuario: null,   // usuario de Supabase Auth
  perfil: null,    // fila de la tabla perfiles (nombre, rol...)
  cargando: true   // true hasta saber si hay sesión guardada
});

/**
 * @param {string} userId
 * @returns {Promise<Perfil | null>}
 */
export async function cargarPerfil(userId) {
  const { data } = await supabase.from('perfiles').select('*').eq('id', userId).single();
  sesion.perfil = data ?? null;
  return sesion.perfil;
}

/**
 * Carga el perfil y cierra la sesión si no es administrativa.
 * @param {string} userId
 */
async function cargarYValidarPerfil(userId) {
  const perfil = await cargarPerfil(userId);

  if (perfil && !esRolAdmin(perfil.rol)) {
    await supabase.auth.signOut();
    sesion.usuario = null;
    sesion.perfil = null;
  }
}

let iniciado = false;

/** Se llama una sola vez al arrancar la app */
export async function iniciarSesionStore() {
  if (iniciado) return;
  iniciado = true;

  const { data } = await supabase.auth.getSession();
  sesion.usuario = data.session?.user ?? null;

  if (sesion.usuario) await cargarYValidarPerfil(sesion.usuario.id);
  sesion.cargando = false;

  // Se dispara al ingresar, salir o vencer la sesión
  supabase.auth.onAuthStateChange((_evento, session) => {
    sesion.usuario = session?.user ?? null;
    if (session?.user) {
      // setTimeout evita bloquear el callback con otra llamada a Supabase
      setTimeout(() => cargarYValidarPerfil(session.user.id), 0);
    } else {
      sesion.perfil = null;
    }
  });
}
