<script>
  import { onMount } from 'svelte';

  import { getLibros } from '#lib/api/libros.js';
  import { getPrestamos } from '#lib/api/prestamos.js';
  import { hoyISO } from '#lib/utils/fechas.js';
  import { formatearFecha, formatearMonto } from '#lib/utils/formato.js';
  import { sesion } from '#lib/stores/sesion.svelte.js';
  import { esSuperadmin } from '#lib/utils/roles.js';
  import EstadoBadge from '#lib/components/prestamos/EstadoBadge.svelte';

  /**
   * @typedef {object} LibroDashboard
   * @property {number} id
   * @property {string} titulo
   * @property {string} autor
   * @property {string} categoria
   * @property {number} ejemplares
   * @property {number} ejemplaresTotal
   * @property {boolean} disponible
   */

  /** @type {LibroDashboard[]} */
  let libros = $state([]);
  /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
  let prestamos = $state([]);

  let cargando = $state(true);
  let actualizando = $state(false);
  /** @type {string[]} */
  let errores = $state([]);

  const fechaHoy = formatearFecha(hoyISO());

  let activos = $derived(prestamos.filter((prestamo) => prestamo.estado === 'activo'));
  let atrasados = $derived(prestamos.filter((prestamo) => prestamo.estado === 'atrasado'));
  let porVencer = $derived(
    activos.filter((prestamo) => prestamo.diasRestantes > 0 && prestamo.diasRestantes <= 3)
  );
  let pendientes = $derived(
    prestamos.filter((prestamo) => prestamo.fechaReal === null && prestamo.diasAtraso > 0)
  );

  let totalInteres = $derived(pendientes.reduce((suma, prestamo) => suma + prestamo.interes, 0));
  let ejemplaresTotales = $derived(
    libros.reduce((suma, libro) => suma + libro.ejemplaresTotal, 0)
  );
  let ejemplaresDisponibles = $derived(libros.reduce((suma, libro) => suma + libro.ejemplares, 0));
  let sinDisponibles = $derived(libros.filter((libro) => !libro.disponible));

  let atrasadosOrdenados = $derived(
    [...atrasados].sort((a, b) => b.diasAtraso - a.diasAtraso).slice(0, 5)
  );
  let interesesPendientes = $derived(
    [...pendientes].sort((a, b) => b.interes - a.interes).slice(0, 5)
  );
  let ultimosPrestamos = $derived(prestamos.slice(0, 5));
  let librosSinStock = $derived(
    [...sinDisponibles].sort((a, b) => a.titulo.localeCompare(b.titulo)).slice(0, 5)
  );

  /** @param {import('#lib/api/prestamos.js').Prestamo} prestamo */
  function porVencerBadge(prestamo) {
    return (
      prestamo.estado === 'activo' && prestamo.diasRestantes > 0 && prestamo.diasRestantes <= 3
    );
  }

  async function cargar() {
    const hayDatos = libros.length > 0 || prestamos.length > 0;
    if (hayDatos) actualizando = true;
    else cargando = true;

    errores = [];

    const [resultadoLibros, resultadoPrestamos] = await Promise.allSettled([
      getLibros(),
      getPrestamos()
    ]);

    /** @type {string[]} */
    const fallidos = [];

    if (resultadoLibros.status === 'fulfilled') libros = resultadoLibros.value;
    else fallidos.push('libros');

    if (resultadoPrestamos.status === 'fulfilled') prestamos = resultadoPrestamos.value;
    else fallidos.push('préstamos');

    errores = fallidos;
    cargando = false;
    actualizando = false;
  }

  onMount(() => {
    cargar();
  });
</script>

<svelte:head>
  <title>Panel · Admin · Biblioteca</title>
</svelte:head>

<section class="panel contenedor">
  <div class="cabecera">
    <div>
      <h1 class="titulo-seccion">Panel de administración</h1>
      <p class="subtitulo-seccion">Resumen de la biblioteca · {fechaHoy}</p>
    </div>

    <button
      type="button"
      class="btn btn-secundario btn-chico"
      onclick={cargar}
      disabled={cargando || actualizando}
    >
      {#if cargando || actualizando}
        <span class="spinner" aria-hidden="true"></span> Actualizando...
      {:else}
        Actualizar
      {/if}
    </button>
  </div>

  {#if errores.length > 0}
    <p class="mensaje aviso" role="alert">
      No se pudieron cargar algunos datos: {errores.join(', ')}. Probá de nuevo con “Actualizar”.
    </p>
  {/if}

  {#if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> DescargarCargando el panel...</p>
  {:else}
    <div class="kpis" class:actualizando>
      <a class="card kpi" href="/admin/libros">
        <span class="kpi-icono" aria-hidden="true">📚</span>
        <span class="kpi-valor">{libros.length}</span>
        <span class="kpi-etiqueta">Categorías</span>
        <span class="kpi-detalle">
          {ejemplaresDisponibles} de {ejemplaresTotales} ejemplares disponibles
        </span>
      </a>

      <a class="card kpi exito" href="/admin/prestamos">
        <span class="kpi-icono" aria-hidden="true">📋</span>
        <span class="kpi-valor">{activos.length}</span>
        <span class="kpi-etiqueta">Préstamos activos</span>
        <span class="kpi-detalle">
          {porVencer.length} {porVencer.length === 1 ? 'vence' : 'vencen'} en los próximos 3 días
        </span>
      </a>

      <a class="card kpi error" href="/admin/prestamos">
        <span class="kpi-icono" aria-hidden="true">⏰</span>
        <span class="kpi-valor">{atrasados.length}</span>
        <span class="kpi-etiqueta">Atrasados</span>
        <span class="kpi-detalle">
          {atrasados.length === 0 ? 'Todo al día' : 'Requieren devolución'}
        </span>
      </a>

      <a class="card kpi advertencia" href="/admin/intereses">
        <span class="kpi-icono" aria-hidden="true">🧾</span>
        <span class="kpi-valor">{formatearMonto(totalInteres)}</span>
        <span class="kpi-etiqueta">Interés acumulado</span>
        <span class="kpi-detalle">
          {pendientes.length} {pendientes.length === 1 ? 'préstamo atrasado' : 'préstamos atrasados'}
        </span>
      </a>
    </div>

    <div class="grid-doble" class:actualizando>
      <section class="seccion card">
        <div class="seccion-cabecera">
          <h2>Préstamos atrasados</h2>
          <a href="/admin/prestamos">Ver todos →</a>
        </div>

        {#if atrasados.length === 0}
          <p class="vacio-mini">✓ No hay préstamos atrasados.</p>
        {:else}
          <ul class="lista-mini">
            {#each atrasadosOrdenados as prestamo (prestamo.id)}
              <li>
                <div class="item-info">
                  <span class="item-titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                  <span class="item-meta">{prestamo.usuarioNombre}</span>
                </div>
                <span class="dias">
                  {prestamo.diasAtraso} {prestamo.diasAtraso === 1 ? 'día' : 'días'}
                </span>
              </li>
            {/each}
          </ul>

          {#if atrasados.length > 5}
            <p class="mas">y {atrasados.length - 5} más…</p>
          {/if}
        {/if}
      </section>

      <section class="seccion card">
        <div class="seccion-cabecera">
          <h2>Intereses por atraso</h2>
          <a href="/admin/intereses">Ver todos →</a>
        </div>

        {#if pendientes.length === 0}
          <p class="vacio-mini">✓ No hay intereses acumulados.</p>
        {:else}
          <p class="seccion-sub">
            Total acumulado: <strong>{formatearMonto(totalInteres)}</strong>
          </p>

          <ul class="lista-mini">
            {#each interesesPendientes as prestamo (prestamo.id)}
              <li>
                <div class="item-info">
                  <span class="item-titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                  <span class="item-meta">
                    {prestamo.usuarioNombre} · {prestamo.diasAtraso}
                    {prestamo.diasAtraso === 1 ? 'día' : 'días'} de atraso
                  </span>
                </div>
                <span class="monto">{formatearMonto(prestamo.interes)}</span>
              </li>
            {/each}
          </ul>

          {#if pendientes.length > 5}
            <p class="mas">y {pendientes.length - 5} más…</p>
          {/if}
        {/if}
      </section>
    </div>

    <div class="grid-doble" class:actualizando>
      <section class="seccion card">
        <div class="seccion-cabecera">
          <h2>Últimos préstamos</h2>
          <a href="/admin/prestamos">Ver todos →</a>
        </div>

        {#if ultimosPrestamos.length === 0}
          <p class="vacio-mini">Todavía no hay préstamos registrados.</p>
        {:else}
          <ul class="lista-mini">
            {#each ultimosPrestamos as prestamo (prestamo.id)}
              <li>
                <div class="item-info">
                  <span class="item-titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                  <span class="item-meta">
                    {prestamo.usuarioNombre} · {formatearFecha(prestamo.fechaPrestamo)}
                  </span>
                </div>
                <EstadoBadge estado={prestamo.estado} porVencer={porVencerBadge(prestamo)} />
              </li>
            {/each}
          </ul>
        {/if}
      </section>

      <section class="seccion card">
        <div class="seccion-cabecera">
          <h2>Sin ejemplares disponibles</h2>
          <a href="/admin/libros">Gestionar →</a>
        </div>

        {#if sinDisponibles.length === 0}
          <p class="vacio-mini">✓ Todos los títulos tienen al menos un ejemplar disponible.</p>
        {:else}
          <ul class="lista-mini">
            {#each librosSinStock as libro (libro.id)}
              <li>
                <div class="item-info">
                  <span class="item-titulo">{libro.titulo}</span>
                  <span class="item-meta">{libro.autor} · {libro.categoria}</span>
                </div>
                <span class="stock">0 / {libro.ejemplaresTotal}</span>
              </li>
            {/each}
          </ul>

          {#if sinDisponibles.length > 5}
            <p class="mas">y {sinDisponibles.length - 5} más…</p>
          {/if}
        {/if}
      </section>
    </div>

    <div class="accesos-bloque">
      <h2 class="titulo-bloque">Accesos rápidos</h2>

      <div class="accesos">
        <a class="card acceso" href="/admin/libros">
          <span class="icono" aria-hidden="true">📚</span>
          <strong>Libros</strong>
          <small>Ver, editar y eliminar libros del catálogo</small>
          <span class="flecha">→</span>
        </a>

        <a class="card acceso" href="/admin/libros/nuevo">
          <span class="icono" aria-hidden="true">➕</span>
          <strong>Agregar libro</strong>
          <small>Cargá un título nuevo con sus ejemplares</small>
          <span class="flecha">→</span>
        </a>

        <a class="card acceso" href="/admin/prestamos">
          <span class="icono" aria-hidden="true">📋</span>
          <strong>Préstamos</strong>
          <small>Registrá altas, editá datos y cargá devoluciones</small>
          <span class="flecha">→</span>
        </a>

        <a class="card acceso" href="/admin/prestamos/nuevo">
          <span class="icono" aria-hidden="true">➕</span>
          <strong>Registrar préstamo</strong>
          <small>Elegí un cliente y un libro disponible</small>
          <span class="flecha">→</span>
        </a>

        <a class="card acceso" href="/admin/clientes">
          <span class="icono" aria-hidden="true">👤</span>
          <strong>Clientes</strong>
          <small>Fichas, préstamos activos y deudas por atraso</small>
          <span class="flecha">→</span>
        </a>

        <a class="card acceso" href="/admin/intereses">
          <span class="icono" aria-hidden="true">🧾</span>
          <strong>Intereses</strong>
          <small>Seguí el interés acumulado por devoluciones atrasadas</small>
          <span class="flecha">→</span>
        </a>

        {#if esSuperadmin(sesion.perfil?.rol)}
          <a class="card acceso" href="/admin/categorias">
            <span class="icono" aria-hidden="true">🏷️</span>
            <strong>Categorías</strong>
            <small>Creá categorías nuevas para clasificar el catálogo</small>
            <span class="flecha">→</span>
          </a>

          <a class="card acceso" href="/admin/administradores">
            <span class="icono" aria-hidden="true">🛡️</span>
            <strong>Administradores</strong>
            <small>Creá, editá y eliminá cuentas de acceso al panel</small>
            <span class="flecha">→</span>
          </a>

          <a class="card acceso" href="/admin/reportes">
            <span class="icono" aria-hidden="true">📊</span>
            <strong>Reportes</strong>
            <small>Actividad por administrador y reporte exportable</small>
            <span class="flecha">→</span>
          </a>
        {/if}
      </div>
    </div>
  {/if}
</section>

<style>
  .panel {
    max-width: 1120px;
    padding-top: 2.5rem;
  }

  .cabecera {
    display: flex;
    flex-wrap: wrap;
    align-items: flex-start;
    justify-content: space-between;
    gap: 1rem;
    margin-bottom: 1.5rem;
  }

  .cabecera p {
    margin-top: 0.35rem;
  }

  .kpis {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
    gap: 1rem;
    margin-bottom: 1.25rem;
  }

  .kpi {
    display: flex;
    flex-direction: column;
    gap: 0.15rem;
    padding: 1.15rem 1.25rem;
    border-left: 4px solid var(--color-primario);
    color: inherit;
    text-decoration: none;
    transition: transform var(--transicion), box-shadow var(--transicion);
  }

  .kpi:hover {
    transform: translateY(-2px);
    box-shadow: var(--sombra);
    color: inherit;
    text-decoration: none;
  }

  .kpi.exito {
    border-left-color: var(--color-exito);
  }

  .kpi.error {
    border-left-color: var(--color-error);
  }

  .kpi.advertencia {
    border-left-color: var(--color-advertencia);
  }

  .kpi-icono {
    font-size: 1.2rem;
    line-height: 1;
  }

  .kpi-valor {
    font-family: var(--fuente-titulos);
    font-size: 2rem;
    font-weight: 700;
    line-height: 1.1;
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }

  .kpi-etiqueta {
    font-size: 0.75rem;
    font-weight: 700;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .kpi-detalle {
    margin-top: 0.15rem;
    font-size: 0.85rem;
    color: var(--texto-suave);
  }

  .grid-doble {
    display: grid;
    gap: 1rem;
    margin-bottom: 1.25rem;
  }

  @media (min-width: 880px) {
    .grid-doble {
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
  }

  .seccion {
    padding: 1.15rem 1.25rem;
  }

  .seccion-cabecera {
    display: flex;
    align-items: baseline;
    justify-content: space-between;
    gap: 0.75rem;
    margin-bottom: 0.6rem;
  }

  .seccion-cabecera h2 {
    font-family: var(--fuente);
    font-size: 1rem;
    font-weight: 700;
    color: var(--color-titulos);
  }

  .seccion-cabecera a {
    font-size: 0.85rem;
    font-weight: 600;
    white-space: nowrap;
  }

  .seccion-sub {
    margin: 0 0 0.35rem;
    font-size: 0.85rem;
    color: var(--texto-suave);
  }

  .lista-mini {
    list-style: none;
    margin: 0;
    padding: 0;
    display: flex;
    flex-direction: column;
  }

  .lista-mini li {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 0.75rem;
    padding: 0.55rem 0;
    border-bottom: 1px solid var(--borde);
  }

  .lista-mini li:last-child {
    padding-bottom: 0;
    border-bottom: none;
  }

  .item-info {
    display: flex;
    flex-direction: column;
    min-width: 0;
  }

  .item-titulo,
  .item-meta {
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .item-titulo {
    font-size: 0.9rem;
    font-weight: 600;
    color: var(--color-titulos);
  }

  .item-meta {
    font-size: 0.78rem;
    color: var(--texto-tenue);
  }

  .dias {
    flex: none;
    padding: 2px 8px;
    border: 1px solid var(--color-error-borde);
    border-radius: var(--radio-pill);
    background: var(--color-error-suave);
    color: var(--color-error-texto);
    font-size: 0.78rem;
    font-weight: 700;
    white-space: nowrap;
  }

  .monto {
    flex: none;
    font-size: 0.85rem;
    font-weight: 700;
    color: var(--color-error-texto);
    white-space: nowrap;
  }

  .stock {
    flex: none;
    padding: 2px 8px;
    border: 1px solid var(--color-advertencia-borde);
    border-radius: var(--radio-pill);
    background: var(--color-advertencia-suave);
    color: var(--color-advertencia-texto);
    font-size: 0.78rem;
    font-weight: 700;
    white-space: nowrap;
  }

  .vacio-mini {
    margin: 0;
    padding: 0.35rem 0;
    font-size: 0.875rem;
    color: var(--texto-suave);
  }

  .mas {
    margin: 0.6rem 0 0;
    font-size: 0.78rem;
    color: var(--texto-tenue);
  }

  .actualizando {
    opacity: 0.55;
    transition: opacity var(--transicion);
  }

  .accesos-bloque {
    margin-top: 1.75rem;
  }

  .titulo-bloque {
    margin-bottom: 0.9rem;
    font-family: var(--fuente);
    font-size: 1rem;
    font-weight: 700;
    color: var(--color-titulos);
  }

  .accesos {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
    gap: 1.25rem;
  }

  .acceso {
    display: flex;
    flex-direction: column;
    gap: 0.35rem;
    padding: 1.5rem;
    color: inherit;
    text-decoration: none;
    position: relative;
    transition: transform var(--transicion), box-shadow var(--transicion), border-color var(--transicion);
  }

  .acceso:hover {
    transform: translateY(-4px);
    box-shadow: var(--sombra-lg);
    border-color: var(--color-primario-borde);
    color: inherit;
    text-decoration: none;
  }

  .icono {
    display: grid;
    place-items: center;
    width: 3rem;
    height: 3rem;
    margin-bottom: 0.5rem;
    border-radius: var(--radio);
    background: var(--color-primario-suave);
    font-size: 1.5rem;
  }

  .acceso strong {
    font-size: 1.125rem;
    font-weight: 700;
    color: var(--color-titulos);
    letter-spacing: -0.01em;
  }

  .acceso small {
    color: var(--texto-suave);
    font-size: 0.875rem;
  }

  .flecha {
    position: absolute;
    top: 1.5rem;
    right: 1.5rem;
    color: var(--texto-tenue);
    font-size: 1.1rem;
    transition: transform var(--transicion), color var(--transicion);
  }

  .acceso:hover .flecha {
    transform: translateX(4px);
    color: var(--color-primario-texto);
  }

  .estado .spinner {
    margin-right: 0.4rem;
    vertical-align: -0.15em;
  }

  .mensaje {
    margin-bottom: 1.25rem;
  }
</style>
