<script>
  import { onMount } from 'svelte';
  import { getAdmins, eliminarAdmin } from '#lib/api/perfiles.js';
  import { confirmar } from '#lib/stores/confirmacion.svelte.js';

  /** @type {import('#lib/api/perfiles.js').Perfil[]} */
  let admins = $state([]);
  let cargando = $state(true);
  let error = $state('');
  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  /** @type {string | null} */
  let procesandoId = $state(null);

  let busqueda = $state('');

  let visibles = $derived.by(() => {
    const texto = busqueda.trim().toLowerCase();
    if (!texto) return admins;
    return admins.filter(
      (admin) =>
        admin.nombre.toLowerCase().includes(texto) ||
        (admin.email ?? '').toLowerCase().includes(texto)
    );
  });

  let totalAdmins = $derived(admins.filter((a) => a.rol === 'admin').length);
  let totalSuperadmins = $derived(admins.filter((a) => a.rol === 'superadmin').length);

  /** @param {boolean} [silencioso] */
  async function cargar(silencioso = false) {
    if (!silencioso) cargando = true;
    error = '';
    try {
      admins = await getAdmins();
    } catch (e) {
      error =
        'No se pudieron cargar los administradores. ' +
        (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  }

  onMount(() => {
    cargar();
  });

  /** @param {import('#lib/api/perfiles.js').Perfil} admin */
  async function eliminar(admin) {
    mensaje = null;

    const acepto = await confirmar({
      titulo: 'Eliminar administrador',
      mensaje: `¿Eliminar la cuenta de ${admin.nombre}? La persona perderá el acceso al panel y esta acción no se puede deshacer.`,
      textoOk: 'Eliminar',
      peligro: true
    });

    if (!acepto) return;

    procesandoId = admin.id;
    try {
      const { error: err } = await eliminarAdmin(admin.id);

      if (err) {
        mensaje = { tipo: 'error', texto: err };
        return;
      }

      mensaje = { tipo: 'ok', texto: `Se eliminó al administrador ${admin.nombre}.` };
      await cargar(true);
    } finally {
      procesandoId = null;
    }
  }
</script>

<svelte:head>
  <title>Administradores · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin" class="volver">← Volver a la administración</a>

  <div class="encabezado">
    <div>
      <h1 class="titulo-seccion">Administradores</h1>
      <p class="subtitulo-seccion">
        Creá, editá y eliminá cuentas de acceso al panel. Sólo el superadmin puede gestionarlas.
      </p>
    </div>

    <a class="btn btn-primario" href="/admin/administradores/nuevo">+ Nuevo administrador</a>
  </div>

  <div class="resumen">
    <div class="card resumen-item">
      <span class="resumen-num">{admins.length}</span>
      <span class="resumen-etiqueta">Cuentas de acceso</span>
    </div>
    <div class="card resumen-item exito">
      <span class="resumen-num">{totalAdmins}</span>
      <span class="resumen-etiqueta">Administradores</span>
    </div>
    <div class="card resumen-item advertencia">
      <span class="resumen-num">{totalSuperadmins}</span>
      <span class="resumen-etiqueta">Superadmins</span>
    </div>
  </div>

  <div class="barra">
    <div class="buscador">
      <span class="lupa" aria-hidden="true">🔍</span>
      <input
        type="search"
        placeholder="Buscar por nombre o email..."
        aria-label="Buscar administradores"
        bind:value={busqueda}
      />
    </div>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
    </p>
  {/if}

  {#if error}
    <p class="estado error" role="alert">{error}</p>
  {:else if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando administradores...</p>
  {:else if admins.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🛡️</span>
      <p>Todavía no hay administradores cargados.</p>
      <a class="btn btn-acento" href="/admin/administradores/nuevo">Crear administrador</a>
    </div>
  {:else if visibles.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🔎</span>
      <p>No hay administradores que coincidan con la búsqueda.</p>
      <button type="button" class="btn btn-secundario" onclick={() => (busqueda = '')}>
        Limpiar búsqueda
      </button>
    </div>
  {:else}
    <div class="tabla-contenedor card tabla-cards">
      <table>
        <thead>
          <tr>
            <th>Nombre</th>
            <th>Email</th>
            <th>Rol</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#each visibles as admin (admin.id)}
            <tr>
              <td class="nombre">{admin.nombre}</td>
              <td class="email" data-label="Email">{admin.email ?? '—'}</td>
              <td data-label="Rol">
                {#if admin.rol === 'superadmin'}
                  <span class="badge advertencia">Superadmin</span>
                {:else}
                  <span class="badge exito">Administrador</span>
                {/if}
              </td>
              <td class="acciones" data-label="Acciones">
                {#if admin.rol === 'admin'}
                  <div class="botones-fila">
                    <a
                      class="btn btn-secundario btn-chico"
                      href={`/admin/administradores/${admin.id}/editar`}
                    >
                      Editar
                    </a>
                    <button
                      type="button"
                      class="btn btn-peligro btn-chico"
                      disabled={procesandoId === admin.id}
                      onclick={() => eliminar(admin)}
                    >
                      {procesandoId === admin.id ? 'Eliminando...' : 'Eliminar'}
                    </button>
                  </div>
                {:else}
                  <span class="sin-dato">Protegido</span>
                {/if}
              </td>
            </tr>
          {/each}
        </tbody>
      </table>
    </div>
  {/if}
</section>

<style>
  .pagina {
    max-width: 1000px;
    padding-top: 2.5rem;
  }

  .encabezado {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 0.75rem;
    margin: 1rem 0 1.5rem;
  }

  .encabezado p {
    margin-top: 0.35rem;
  }

  .resumen {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 0.75rem;
    margin-bottom: 1.25rem;
  }

  .resumen-item {
    display: flex;
    flex-direction: column;
    gap: 0.15rem;
    padding: 0.9rem 1rem;
    border-left: 4px solid var(--borde-fuerte);
  }

  .resumen-item.exito {
    border-left-color: var(--color-exito);
  }

  .resumen-item.advertencia {
    border-left-color: var(--color-advertencia);
  }

  .resumen-num {
    font-family: var(--fuente-titulos);
    font-size: 1.6rem;
    font-weight: 700;
    line-height: 1.1;
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }

  .resumen-etiqueta {
    font-size: 0.8rem;
    font-weight: 600;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .barra {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 0.9rem;
    padding: 1rem;
    margin-bottom: 1.25rem;
    background: var(--superficie);
    border: 1px solid var(--borde);
    border-radius: var(--radio);
    box-shadow: var(--sombra-sm);
  }

  .buscador {
    position: relative;
    flex: 1 1 260px;
    display: flex;
    align-items: center;
  }

  .lupa {
    position: absolute;
    left: 0.8rem;
    font-size: 0.9rem;
    opacity: 0.6;
    pointer-events: none;
  }

  .buscador input {
    width: 100%;
    min-height: 44px;
    padding: 0.65rem 0.9rem 0.65rem 2.4rem;
    border: 1px solid var(--borde);
    border-radius: var(--radio-input);
    background: var(--superficie);
    color: var(--texto);
    font-size: 1rem;
    box-shadow: var(--sombra-xs);
  }

  .tabla-contenedor {
    overflow-x: auto;
  }

  table {
    width: 100%;
    border-collapse: collapse;
    font-size: 0.95rem;
  }

  th,
  td {
    padding: 0.75rem 0.9rem;
    text-align: left;
    border-bottom: 1px solid var(--borde);
    vertical-align: middle;
  }

  thead th {
    background: var(--color-primario);
    color: #fff;
    font-size: 0.8rem;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    border-bottom: none;
    white-space: nowrap;
  }

  th:first-child {
    border-top-left-radius: var(--radio);
  }

  th:last-child {
    border-top-right-radius: var(--radio);
  }

  tbody tr:nth-child(even) {
    background: var(--superficie-2);
  }

  tbody tr:hover {
    background: var(--color-primario-suave);
  }

  tbody tr:last-child td {
    border-bottom: none;
  }

  .nombre {
    font-weight: 600;
    color: var(--color-titulos);
    white-space: nowrap;
  }

  .email {
    color: var(--texto-suave);
    font-size: 0.875rem;
  }

  .badge {
    display: inline-block;
    padding: 2px 0.6rem;
    border-radius: var(--radio-pill);
    font-size: 0.78rem;
    font-weight: 700;
    white-space: nowrap;
  }

  .badge.exito {
    border: 1px solid var(--color-exito-borde);
    background: var(--color-exito-suave);
    color: var(--color-exito-texto);
  }

  .badge.advertencia {
    border: 1px solid var(--color-advertencia-borde);
    background: var(--color-advertencia-suave);
    color: var(--color-advertencia-texto);
  }

  .sin-dato {
    color: var(--texto-tenue);
    font-size: 0.85rem;
  }

  .acciones {
    white-space: nowrap;
  }

  .botones-fila {
    display: flex;
    flex-wrap: wrap;
    gap: 0.35rem;
  }

  .estado .spinner {
    margin-right: 0.4rem;
    vertical-align: -0.15em;
  }

  .estado.error {
    background: none;
    color: var(--color-error-texto);
  }

  .mensaje {
    margin-bottom: 1.25rem;
  }
</style>
