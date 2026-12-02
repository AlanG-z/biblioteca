import { supabase } from '#lib/supabase.js';
import { esRolAdmin } from '#lib/utils/roles.js';

/**
 * Traduce los errores más comunes de Supabase
 * @param {{ message: string }} error
 */
function traducirError(error) {
  /** @type {Record<string, string>} */
  const mensajes = {
    'Invalid login credentials': 'Email o contraseña incorrectos',
    'Email not confirmed': 'Tenés que confirmar tu email antes de ingresar',
    'User already registered': 'Ya existe una cuenta con ese email',
    'Password should be at least 6 characters': 'La contraseña debe tener al menos 6 caracteres'
  };
  return mensajes[error.message] ?? error.message;
}

/**
 * Ingreso al panel interno. Sólo se permite a `admin` y `superadmin`:
 * si la cuenta es de cliente se cierra la sesión en el acto.
 * @param {string} email
 * @param {string} password
 */
export async function ingresar(email, password) {
  const { data, error } = await supabase.auth.signInWithPassword({ email, password });

  if (error) {
    return { usuario: null, error: traducirError(error) };
  }

  const { data: perfil } = await supabase
    .from('perfiles')
    .select('id, nombre, rol')
    .eq('id', data.user.id)
    .single();

  if (!perfil || !esRolAdmin(perfil.rol)) {
    await supabase.auth.signOut();
    return {
      usuario: null,
      error: 'Esta aplicación es de uso interno. Sólo administradores pueden ingresar.'
    };
  }

  return { usuario: data.user, error: null };
}

export async function salir() {
  await supabase.auth.signOut();
}
