/**
 * Roles del sistema interno.
 * - `admin`: gestiona libros, clientes y préstamos.
 * - `superadmin`: además audita la actividad de los admins y ve reportes.
 * - `cliente`: ficha de la biblioteca; no inicia sesión.
 */

/** @typedef {'admin' | 'superadmin' | 'cliente'} Rol */

/** @type {Rol[]} */
export const ROLES = ['admin', 'superadmin', 'cliente'];

/**
 * ¿El rol puede entrar al panel?
 * @param {string | null | undefined} rol
 * @returns {boolean}
 */
export function esRolAdmin(rol) {
  return rol === 'admin' || rol === 'superadmin';
}

/**
 * @param {string | null | undefined} rol
 * @returns {boolean}
 */
export function esSuperadmin(rol) {
  return rol === 'superadmin';
}
