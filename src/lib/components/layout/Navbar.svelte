<script>
  import { goto } from '$app/navigation';
  import { page } from '$app/state';
  import { sesion } from '#lib/stores/sesion.svelte.js';
  import { tema, alternarTema } from '#lib/stores/tema.svelte.js';
  import { salir } from '#lib/api/auth.js';
  import { esRolAdmin, esSuperadmin } from '#lib/utils/roles.js';

  let abierto = $state(false);
  let menuAdmin = $state(false);
  let menuUsuario = $state(false);

  const enlacesAdmin = $derived([
    { href: '/admin', texto: 'Panel' },
    { href: '/admin/prestamos', texto: 'Préstamos' },
    { href: '/admin/libros', texto: 'Libros' },
    { href: '/admin/clientes', texto: 'Clientes' },
    ...(esSuperadmin(sesion.perfil?.rol) ? [
      { href: '/admin/categorias', texto: 'Categorías' },
      { href: '/admin/administradores', texto: 'Administradores' },
      { href: '/admin/reportes', texto: 'Reportes' }
    ] : [])
  ]);

  const enAdmin = $derived(page.url.pathname === '/admin' || page.url.pathname.startsWith('/admin/'));

  /** @param {string} href */
  function activa(href) {
    return page.url.pathname === href || page.url.pathname.startsWith(href + '/');
  }

  function alternarMenuAdmin() {
    menuAdmin = !menuAdmin;
    menuUsuario = false;
  }

  function alternarMenuUsuario() {
    menuUsuario = !menuUsuario;
    menuAdmin = false;
  }

  function cerrarMenus() {
    menuAdmin = false;
    menuUsuario = false;
  }

  function alNavegar() {
    abierto = false;
    cerrarMenus();
  }

  function cambiarTema() {
    alternarTema();
    cerrarMenus();
  }

  /** @param {MouseEvent} evento */
  function alClicVentana(evento) {
    const objetivo = evento.target;
    if (!(objetivo instanceof Element)) return;
    if (!objetivo.closest('.desplegable')) cerrarMenus();
  }

  /** @param {KeyboardEvent} evento */
  function alTeclear(evento) {
    if (evento.key === 'Escape') cerrarMenus();
  }

  async function cerrarSesion() {
    alNavegar();
    await salir();
    goto('/login');
  }
</script>

<header class="navbar">
  <nav class="barra contenedor" aria-label="Principal">
    <a class="logo" href="/">
      <span class="logo-caja" aria-hidden="true">B</span>
      <span class="logo-textos">
        <strong>Biblioteca</strong>
        <small>Préstamo de libros</small>
      </span>
    </a>

    <button
      class="hamburguesa"
      type="button"
      aria-label="Abrir menú"
      aria-expanded={abierto}
      onclick={() => (abierto = !abierto)}
    >
      <span></span><span></span><span></span>
    </button>

    <div class="menu" class:abierto>
      <div class="enlaces">
        <a href="/" class:activa={activa('/')} onclick={alNavegar}>Inicio</a>
        <a href="/catalogo" class:activa={activa('/catalogo')} onclick={alNavegar}>Catálogo</a>

        {#if esRolAdmin(sesion.perfil?.rol)}
          <div class="desplegable">
            <button
              type="button"
              class="enlace-boton"
              class:activa={enAdmin}
              aria-expanded={menuAdmin}
              aria-haspopup="menu"
              onclick={alternarMenuAdmin}
            >
              Administración
              <span class="chevron" class:girado={menuAdmin} aria-hidden="true">▾</span>
            </button>

            {#if menuAdmin}
              <div class="panel" role="menu" aria-label="Administración">
                {#each enlacesAdmin as enlace (enlace.href)}
                  <a
                    href={enlace.href}
                    role="menuitem"
                    class:activa={activa(enlace.href)}
                    aria-current={activa(enlace.href) ? 'page' : undefined}
                    onclick={alNavegar}
                  >
                    {enlace.texto}
                  </a>
                {/each}
              </div>
            {/if}
          </div>
        {/if}
      </div>

      <div class="sesion">
        {#if sesion.usuario}
          <div class="desplegable desplegable-usuario">
            <button
              type="button"
              class="usuario-boton"
              aria-expanded={menuUsuario}
              aria-haspopup="menu"
              onclick={alternarMenuUsuario}
            >
              <span class="avatar" aria-hidden="true">
                {(sesion.perfil?.nombre ?? '?').charAt(0).toUpperCase()}
              </span>
              <span class="usuario-nombre">{sesion.perfil?.nombre ?? '...'}</span>
              <span class="chevron" class:girado={menuUsuario} aria-hidden="true">▾</span>
            </button>

            {#if menuUsuario}
              <div class="panel panel-usuario" role="menu" aria-label="Cuenta">
                <div class="usuario-cabecera">
                  <span class="avatar" aria-hidden="true">
                    {(sesion.perfil?.nombre ?? '?').charAt(0).toUpperCase()}
                  </span>
                  <span class="usuario-datos">
                    <strong>{sesion.perfil?.nombre ?? '...'}</strong>
                    <small>{esSuperadmin(sesion.perfil?.rol) ? 'Superadmin' : 'Administrador'}</small>
                  </span>
                </div>

                <button type="button" class="panel-item" role="menuitem" onclick={cambiarTema}>
                  <span class="panel-icono" aria-hidden="true">
                    {tema.actual === 'oscuro' ? '☀️' : '🌙'}
                  </span>
                  {tema.actual === 'oscuro' ? 'Modo claro' : 'Modo oscuro'}
                </button>

                <button type="button" class="panel-item peligro" role="menuitem" onclick={cerrarSesion}>
                  <span class="panel-icono" aria-hidden="true">⏻</span>
                  Salir
                </button>
              </div>
            {/if}
          </div>
        {:else if !sesion.cargando}
          <a class="btn btn-primario btn-chico" href="/login" onclick={alNavegar}>Ingresar</a>
        {/if}
      </div>
    </div>

    {#if !sesion.usuario}
      <button
        class="tema"
        type="button"
        onclick={alternarTema}
        aria-label={tema.actual === 'oscuro' ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro'}
        title={tema.actual === 'oscuro' ? 'Modo claro' : 'Modo oscuro'}
      >
        {tema.actual === 'oscuro' ? '☀️' : '🌙'}
      </button>
    {/if}
  </nav>
</header>

<svelte:window onclick={alClicVentana} onkeydown={alTeclear} />

<style>
  .navbar {
    position: sticky;
    top: 0;
    z-index: 50;
    background: var(--superficie);
    border-bottom: 1px solid var(--borde);
  }

  .barra {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 1rem;
    min-height: 64px;
    padding-block: 0.5rem;
  }

  .logo {
    display: inline-flex;
    align-items: center;
    gap: 0.65rem;
    color: var(--texto);
    text-decoration: none;
  }

  .logo:hover {
    color: var(--texto);
    text-decoration: none;
  }

  .logo-caja {
    display: grid;
    place-items: center;
    width: 2.25rem;
    height: 2.25rem;
    border-radius: var(--radio-sm);
    background: var(--color-primario);
    color: #fff;
    font-family: var(--fuente-titulos);
    font-size: 1.2rem;
    font-weight: 700;
  }

  .logo-textos {
    display: flex;
    flex-direction: column;
    line-height: 1.15;
  }

  .logo-textos strong {
    font-family: var(--fuente-titulos);
    font-size: 1.1rem;
    font-weight: 700;
  }

  .logo-textos small {
    font-size: 0.62rem;
    font-weight: 600;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .hamburguesa {
    display: none;
    flex-direction: column;
    justify-content: center;
    gap: 4px;
    width: 44px;
    height: 44px;
    margin-left: auto;
    padding: 10px;
    border: 1px solid var(--borde);
    border-radius: var(--radio-input);
    background: var(--superficie);
    cursor: pointer;
  }

  .hamburguesa span {
    display: block;
    height: 2px;
    width: 100%;
    border-radius: 2px;
    background: var(--texto);
    transition:
      transform var(--transicion),
      opacity var(--transicion);
  }

  .menu {
    display: flex;
    flex: 1;
    align-items: center;
    gap: 1.25rem;
  }

  .enlaces {
    display: flex;
    align-items: center;
    gap: 0.3rem;
    margin-left: auto;
  }

  .enlaces a,
  .enlace-boton {
    display: inline-flex;
    align-items: center;
    gap: 0.3rem;
    padding: 0.45rem 0.85rem;
    border: 0;
    border-radius: var(--radio-pill);
    background: transparent;
    color: var(--texto-cuerpo);
    font-family: inherit;
    font-size: 0.9375rem;
    font-weight: 500;
    text-decoration: none;
    cursor: pointer;
    transition:
      background var(--transicion),
      color var(--transicion);
  }

  .enlaces a:hover,
  .enlace-boton:hover {
    background: var(--superficie-2);
    color: var(--texto);
    text-decoration: none;
  }

  .enlaces a.activa,
  .enlace-boton.activa {
    background: var(--color-primario-suave); /* píldora verde suave */
    color: var(--color-primario-texto);
    font-weight: 600;
  }

  .chevron {
    display: inline-block;
    font-size: 0.7rem;
    line-height: 1;
    transition: transform var(--transicion);
  }

  .chevron.girado {
    transform: rotate(180deg);
  }

  .desplegable {
    position: relative;
  }

  .panel {
    position: absolute;
    top: calc(100% + 0.35rem);
    left: 0;
    z-index: 60;
    display: flex;
    flex-direction: column;
    gap: 0.1rem;
    min-width: 13rem;
    padding: 0.35rem;
    background: var(--superficie);
    border: 1px solid var(--borde);
    border-radius: var(--radio);
    box-shadow: var(--sombra-card);
  }

  .panel a,
  .panel-item {
    display: flex;
    align-items: center;
    gap: 0.5rem;
    width: 100%;
    padding: 0.55rem 0.75rem;
    border: 0;
    border-radius: var(--radio-sm);
    background: transparent;
    color: var(--texto-cuerpo);
    font-family: inherit;
    font-size: 0.9rem;
    font-weight: 500;
    text-align: left;
    text-decoration: none;
    cursor: pointer;
    transition:
      background var(--transicion),
      color var(--transicion);
  }

  .panel a:hover,
  .panel-item:hover {
    background: var(--superficie-2);
    color: var(--texto);
    text-decoration: none;
  }

  .panel a.activa {
    background: var(--color-primario-suave);
    color: var(--color-primario-texto);
    font-weight: 600;
  }

  .panel-item.peligro {
    color: var(--color-error-texto);
  }

  .panel-item.peligro:hover {
    background: var(--color-error-suave);
    color: var(--color-error-texto);
  }

  .panel-icono {
    width: 1.15rem;
    font-size: 0.95rem;
    text-align: center;
  }

  .tema {
    display: grid;
    place-items: center;
    flex: none;
    width: 44px;
    height: 44px;
    padding: 0;
    border: 1px solid var(--borde);
    border-radius: var(--radio-pill);
    background: var(--superficie-2);
    font-size: 1.15rem;
    line-height: 1;
    cursor: pointer;
    transition:
      background var(--transicion),
      border-color var(--transicion),
      transform var(--transicion);
  }

  .tema:hover {
    background: var(--superficie-hover);
    border-color: var(--color-primario);
    transform: translateY(-1px);
  }

  .sesion {
    display: flex;
    align-items: center;
    gap: 0.6rem;
    padding-left: 1.25rem;
    border-left: 1px solid var(--borde);
  }

  .usuario-boton {
    display: inline-flex;
    align-items: center;
    gap: 0.5rem;
    max-width: 16rem;
    padding: 0.3rem 0.65rem 0.3rem 0.3rem;
    border: 1px solid transparent;
    border-radius: var(--radio-pill);
    background: transparent;
    color: var(--texto-cuerpo);
    font-family: inherit;
    font-size: 0.875rem;
    font-weight: 600;
    cursor: pointer;
    transition:
      background var(--transicion),
      border-color var(--transicion);
  }

  .usuario-boton:hover {
    background: var(--superficie-2);
    border-color: var(--borde);
  }

  .usuario-nombre {
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .avatar {
    display: grid;
    place-items: center;
    flex: none;
    width: 1.875rem;
    height: 1.875rem;
    border-radius: 50%;
    background: var(--color-primario);
    color: #fff;
    font-size: 0.8rem;
    font-weight: 700;
  }

  .desplegable-usuario .panel-usuario {
    right: 0;
    left: auto;
    min-width: 15rem;
  }

  .usuario-cabecera {
    display: flex;
    align-items: center;
    gap: 0.6rem;
    padding: 0.5rem 0.75rem 0.7rem;
    margin-bottom: 0.2rem;
    border-bottom: 1px solid var(--borde);
  }

  .usuario-datos {
    display: flex;
    flex-direction: column;
    min-width: 0;
    line-height: 1.25;
  }

  .usuario-datos strong {
    overflow: hidden;
    font-size: 0.9rem;
    color: var(--texto);
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .usuario-datos small {
    font-size: 0.72rem;
    letter-spacing: 0.05em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  @media (max-width: 860px) {
    .hamburguesa {
      display: flex;
    }

    .menu {
      display: none;
      flex-basis: 100%;
      flex-direction: column;
      align-items: stretch;
      gap: 0.75rem;
      padding-top: 0.75rem;
      margin-top: 0.25rem;
      border-top: 1px solid var(--borde);
    }

    .menu.abierto {
      display: flex;
    }

    .enlaces {
      flex-direction: column;
      align-items: stretch;
      gap: 0.15rem;
      margin-left: 0;
    }

    .enlaces a,
    .enlace-boton {
      justify-content: space-between;
      width: 100%;
      min-height: 44px;
      padding: 0.65rem 0.75rem;
      border-radius: var(--radio-sm);
    }

    .panel {
      position: static;
      min-width: 0;
      margin-top: 0.25rem;
      background: var(--superficie-2);
      border-color: transparent;
      box-shadow: none;
    }

    .panel a,
    .panel-item {
      min-height: 44px;
    }

    .sesion {
      margin-left: 0;
      padding-left: 0;
      border-left: none;
      flex-wrap: wrap;
    }

    .desplegable-usuario,
    .usuario-boton {
      width: 100%;
    }

    .usuario-boton {
      justify-content: flex-start;
      min-height: 44px;
    }

    .usuario-boton .chevron {
      margin-left: auto;
    }

    .desplegable-usuario .panel-usuario {
      right: auto;
      left: 0;
      min-width: 0;
    }
  }
</style>
