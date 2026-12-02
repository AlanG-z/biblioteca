<script>
import { page } from '$app/state';
import { sesion } from '#lib/stores/sesion.svelte.js';
import { esRolAdmin, esSuperadmin } from '#lib/utils/roles.js';

const enlaces = $derived([
  { href: '/admin', texto: 'Dashboard' },
  { href: '/admin/libros', texto: 'Libros' },
  { href: '/admin/libros/nuevo', texto: 'Agregar libro' },
  { href: '/admin/prestamos', texto: 'Préstamos' },
  { href: '/admin/prestamos/nuevo', texto: 'Nuevo préstamo' },
  { href: '/admin/clientes', texto: 'Clientes' },
  { href: '/admin/intereses', texto: 'Intereses' },
  ...(esSuperadmin(sesion.perfil?.rol) ? [{ href: '/admin/reportes', texto: 'Reportes' }] : [])
]);

/** @param {string} href */
function activa(href) {
  return href === '/admin'
    ? page.url.pathname === '/admin'
    : page.url.pathname.startsWith(href);
}
</script>

{#if esRolAdmin(sesion.perfil?.rol)}
  <nav class="navbar-admin" aria-label="Administración">
    <div class="barra-admin contenedor">
      <span class="etiqueta">
        {esSuperadmin(sesion.perfil?.rol) ? 'Superadmin' : 'Administración'}
      </span>
      <div class="enlaces-admin">
        {#each enlaces as enlace (enlace.href)}
          <a
            href={enlace.href}
            class:activa={activa(enlace.href)}
            aria-current={activa(enlace.href) ? 'page' : undefined}
          >
            {enlace.texto}
          </a>
        {/each}
      </div>
    </div>
  </nav>
{/if}

<style>
  .navbar-admin {
    background: var(--superficie);
    border-bottom: 1px solid var(--borde);
  }

  .barra-admin {
    display: flex;
    align-items: center;
    gap: 1.25rem;
    min-height: 58px;
  }

  .etiqueta {
    flex: none;
    padding-right: 1.25rem;
    border-right: 1px solid var(--borde);
    color: var(--texto);
    font-size: 0.75rem;
    font-weight: 800;
    letter-spacing: 0.12em;
    text-transform: uppercase;
  }

  .enlaces-admin {
    display: flex;
    align-items: center;
    gap: 0.25rem;
  }

  .enlaces-admin a {
    display: inline-flex;
    align-items: center;
    min-height: 38px;
    padding: 0.45rem 0.75rem;
    border-radius: var(--radio-pill);
    color: var(--texto-cuerpo);
    font-size: 0.875rem;
    font-weight: 600;
    text-decoration: none;
    white-space: nowrap;
    transition:
      background var(--transicion),
      color var(--transicion),
      transform var(--transicion);
  }

  .enlaces-admin a:hover {
    background: var(--superficie-hover);
    color: var(--texto);
    text-decoration: none;
  }

  .enlaces-admin a.activa {
    background: var(--color-primario);
    color: #fff;
    box-shadow: 0 3px 8px rgb(27 67 50 / 0.18);
  }

  .enlaces-admin a.activa:hover {
    background: var(--color-primario-hover);
    color: #fff;
  }

  @media (max-width: 860px) {
    .barra-admin {
      align-items: flex-start;
      flex-direction: column;
      gap: 0.35rem;
      padding-block: 0.65rem;
    }

    .etiqueta {
      padding-right: 0;
      border-right: 0;
    }

    .enlaces-admin {
      width: 100%;
      overflow-x: auto;
      padding-bottom: 0.25rem;
      scrollbar-width: thin;
    }
  }
</style>
