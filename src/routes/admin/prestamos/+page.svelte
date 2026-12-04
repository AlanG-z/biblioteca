<script>
  import { onMount } from 'svelte';

  import { getPrestamos, registrarDevolucion } from '#lib/api/prestamos.js';
  import { confirmar } from '#lib/stores/confirmacion.svelte.js';
  import { formatearFecha, formatearMonto } from '#lib/utils/formato.js';

  /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
  let prestamos = $state([]);
  let cargando = $state(true);
  let actualizando = $state(false);
  let error = $state('');
  /** @type {{ tipo: 'ok' | 'aviso' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  /** @type {number | null} */
  let procesandoId = $state(null);

  let busqueda = $state('');
  let filtro = $state('todos');

  const POR_PAGINA = 10;
  let pagina = $state(1);

  /** @type {{ valor: string, etiqueta: string }[]} */
  const filtros = [
    { valor: 'todos', etiqueta: 'Todos' },
    { valor: 'activo', etiqueta: 'Activos' },
    { valor: 'atrasado', etiqueta: 'Atrasados' },
    { valor: 'devuelto', etiqueta: 'Devueltos' }
  ];

  let visibles = $derived.by(() => {
    const texto = busqueda.trim().toLowerCase();

    return prestamos.filter((prestamo) => {
      if (filtro !== 'todos' && prestamo.estado !== filtro) return false;
      if (!texto) return true;

      return (
        prestamo.usuarioNombre.toLowerCase().includes(texto) ||
        (prestamo.libro?.titulo ?? '').toLowerCase().includes(texto) ||
        (prestamo.libro?.autor ?? '').toLowerCase().includes(texto)
      );
    });
  });

  let totalPaginas = $derived(Math.max(1, Math.ceil(visibles.length / POR_PAGINA)));

  let visiblesPagina = $derived(
    visibles.slice((pagina - 1) * POR_PAGINA, pagina * POR_PAGINA)
  );

  // si cambian los filtros o se devuelve un préstamo, la página actual puede quedar fuera de rango
  $effect(() => {
    if (pagina > totalPaginas) pagina = totalPaginas;
  });

  let activos = $derived(prestamos.filter((p) => p.estado === 'activo').length);
  let atrasados = $derived(prestamos.filter((p) => p.estado === 'atrasado').length);
  let devueltos = $derived(prestamos.filter((p) => p.estado === 'devuelto').length);
  let conInteres = $derived(
    prestamos.filter((p) => p.fechaReal === null && p.diasAtraso > 0)
  );
  let totalInteres = $derived(conInteres.reduce((suma, prestamo) => suma + prestamo.interes, 0));

  /** @param {string} valor */
  function contar(valor) {
    if (valor === 'todos') return prestamos.length;
    return prestamos.filter((prestamo) => prestamo.estado === valor).length;
  }

  /** @param {boolean} [silencioso] */
  async function cargar(silencioso = false) {
    if (!silencioso) cargando = true;
    actualizando = true;
    error = '';

    try {
      prestamos = await getPrestamos();
    } catch (e) {
      error =
        'No se pudieron cargar los préstamos. ' +
        (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
      actualizando = false;
    }
  }

  onMount(() => {
    cargar();
  });

  /** @param {import('#lib/api/prestamos.js').Prestamo} prestamo */
  async function devolver(prestamo) {
    mensaje = null;
    const titulo = prestamo.libro?.titulo ?? 'este libro';

    const acepto = await confirmar({
      titulo: 'Registrar devolución',
      mensaje:
        prestamo.diasAtraso > 0
          ? `¿Registrar la devolución de "${titulo}"? Tiene ${prestamo.diasAtraso} ${
              prestamo.diasAtraso === 1 ? 'día' : 'días'
            } de atraso. El total a cobrar es ${formatearMonto(
              prestamo.total
            )}: ${formatearMonto(prestamo.precioBase)} del préstamo más ${formatearMonto(
              prestamo.interes
            )} de interés.`
          : `¿Registrar la devolución de "${titulo}" a nombre de ${prestamo.usuarioNombre}? El total a cobrar es ${formatearMonto(prestamo.total)}.`,
      textoOk: 'Registrar devolución'
    });

    if (!acepto) return;

    procesandoId = prestamo.id;
    try {
      const { error: err } = await registrarDevolucion(prestamo.id);

      if (err) {
        mensaje = { tipo: 'error', texto: err };
        return;
      }

      mensaje = {
        tipo: 'ok',
        texto:
          `Se registró la devolución de "${titulo}". Total a cobrar: ${formatearMonto(
            prestamo.total
          )}.` +
          (prestamo.interes > 0
            ? ` Incluye ${formatearMonto(prestamo.interes)} de interés por atraso.`
            : '')
      };

      await cargar(true);
    } finally {
      procesandoId = null;
    }
  }

  function limpiarFiltros() {
    busqueda = '';
    filtro = 'todos';
    pagina = 1;
  }
</script>

<svelte:head>
  <title>Préstamos · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin" class="volver">← Volver a la administración</a>

  <div class="encabezado">
    <div>
      <h1 class="titulo-seccion">Préstamos</h1>
      <p class="subtitulo-seccion">
        Registrá préstamos a nombre de los clientes, editá sus datos y cargá las devoluciones.
      </p>
    </div>

    <a class="btn btn-primario" href="/admin/prestamos/nuevo">+ Registrar préstamo</a>
  </div>

  <div class="resumen">
    <div class="card resumen-item">
      <span class="resumen-num">{prestamos.length}</span>
      <span class="resumen-etiqueta">Total</span>
    </div>
    <div class="card resumen-item exito">
      <span class="resumen-num">{activos}</span>
      <span class="resumen-etiqueta">Activos</span>
    </div>
    <div class="card resumen-item error">
      <span class="resumen-num">{atrasados}</span>
      <span class="resumen-etiqueta">Atrasados</span>
    </div>
    <div class="card resumen-item neutro">
      <span class="resumen-num">{devueltos}</span>
      <span class="resumen-etiqueta">Devueltos</span>
    </div>
    <div class="card resumen-item advertencia">
      <span class="resumen-num">{formatearMonto(totalInteres)}</span>
      <span class="resumen-etiqueta">Interés acumulado</span>
    </div>
  </div>

  <div class="barra">
    <div class="buscador">
      <span class="lupa" aria-hidden="true">🔍</span>
      <input
        type="search"
        placeholder="Buscar por usuario, título o autor..."
        aria-label="Buscar préstamos"
        bind:value={busqueda}
        oninput={() => (pagina = 1)}
      />
    </div>

    <div class="tabs" role="tablist" aria-label="Filtrar préstamos">
      {#each filtros as f (f.valor)}
        <button
          type="button"
          role="tab"
          aria-selected={filtro === f.valor}
          class:activa={filtro === f.valor}
          onclick={() => {
            filtro = f.valor;
            pagina = 1;
          }}
        >
          {f.etiqueta}
          <span class="cuenta">{contar(f.valor)}</span>
        </button>
      {/each}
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
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando préstamos...</p>
  {:else if prestamos.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">📋</span>
      <p>Todavía no hay préstamos registrados. Registrá el primero desde el panel.</p>
      <a class="btn btn-acento" href="/admin/prestamos/nuevo">Registrar préstamo</a>
    </div>
  {:else if visibles.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🔎</span>
      <p>No hay préstamos que coincidan con la búsqueda o el filtro elegido.</p>
      <button type="button" class="btn btn-secundario" onclick={limpiarFiltros}>
        Limpiar filtros
      </button>
    </div>
  {:else}
    <p class="conteo">
      {#if visibles.length === 1}
        1 préstamo
      {:else}
        Mostrando {(pagina - 1) * POR_PAGINA + 1} a {Math.min(
          pagina * POR_PAGINA,
          visibles.length
        )} de {visibles.length} préstamos
      {/if}
    </p>

    <div class="tabla-contenedor card tabla-cards" class:actualizando>
      <table>
        <thead>
          <tr>
            <th>Usuario</th>
            <th>Registrado por</th>
            <th>Libro</th>
            <th>Prestado</th>
            <th>Vence</th>
            <th>Devuelto</th>
            <th>Interés</th>
            <th>Total</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#each visiblesPagina as prestamo (prestamo.id)}
            <tr>
              <td class="usuario">
                <a href={`/admin/clientes/${prestamo.usuarioId}`}>{prestamo.usuarioNombre}</a>
              </td>
              <td class="registrador" data-label="Registrado por">
                {prestamo.registradoPorNombre ?? '—'}
              </td>
              <td class="libro" data-label="Libro">
                <span class="titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                <span class="autor">{prestamo.libro?.autor ?? '—'}</span>
              </td>
              <td class="fecha" data-label="Prestado">
                {formatearFecha(prestamo.fechaPrestamo)}
              </td>
              <td class="fecha" class:vencida={prestamo.estado === 'atrasado'} data-label="Vence">
                {formatearFecha(prestamo.fechaPrevista)}
              </td>
              <td class="fecha" data-label="Devuelto">{formatearFecha(prestamo.fechaReal)}</td>
              <td data-label="Interés">
                {#if prestamo.interes > 0}
                  <span class="interes">
                    {formatearMonto(prestamo.interes)}
                    <small>
                      {prestamo.diasAtraso} {prestamo.diasAtraso === 1 ? 'día' : 'días'}
                      {prestamo.fechaReal === null ? 'en curso' : 'de atraso'}
                    </small>
                  </span>
                {:else}
                  <span class="sin-dato">—</span>
                {/if}
              </td>
              <td class="total" data-label="Total">{formatearMonto(prestamo.total)}</td>
              <td class="acciones" data-label="Acciones">
                {#if prestamo.fechaReal === null}
                  <div class="botones-fila">
                    <a
                      class="btn btn-secundario btn-chico"
                      href={`/admin/prestamos/${prestamo.id}/editar`}
                    >
                      Editar
                    </a>
                    <button
                      type="button"
                      class="btn btn-secundario btn-chico"
                      disabled={procesandoId === prestamo.id}
                      onclick={() => devolver(prestamo)}
                    >
                      {procesandoId === prestamo.id ? 'Registrando...' : 'Registrar devolución'}
                    </button>
                  </div>
                {:else}
                  <span class="sin-dato">—</span>
                {/if}
              </td>
            </tr>
          {/each}
        </tbody>
      </table>
    </div>

    {#if totalPaginas > 1}
      <nav class="paginacion" aria-label="Paginación de préstamos">
        <button
          type="button"
          class="btn btn-secundario btn-chico"
          disabled={pagina === 1}
          onclick={() => (pagina -= 1)}
        >
          ← Anterior
        </button>

        <span class="pagina-info">Página {pagina} de {totalPaginas}</span>

        <button
          type="button"
          class="btn btn-secundario btn-chico"
          disabled={pagina === totalPaginas}
          onclick={() => (pagina += 1)}
        >
          Siguiente →
        </button>
      </nav>
    {/if}
  {/if}
</section>

<style>
  .pagina {
    max-width: 1300px;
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
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 0.75rem;
    margin-bottom: 1.25rem;
  }

  @media (min-width: 640px) {
    .resumen {
      grid-template-columns: repeat(5, minmax(0, 1fr));
    }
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

  .resumen-item.error {
    border-left-color: var(--color-error);
  }

  .resumen-item.neutro {
    border-left-color: var(--color-primario);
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
    flex: 1 1 240px;
    min-width: 0;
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
    transition: border-color var(--transicion), box-shadow var(--transicion);
  }

  .buscador input:focus {
    outline: none;
    border-color: var(--color-primario);
    box-shadow: 0 0 0 3px rgb(27 67 50 / 0.15);
  }

  .tabs {
    display: flex;
    flex-wrap: wrap;
    gap: 0.35rem;
    padding: 0.3rem;
    background: var(--superficie-2);
    border: 1px solid var(--borde);
    border-radius: var(--radio-pill);
  }

  .tabs button {
    display: inline-flex;
    align-items: center;
    gap: 0.35rem;
    min-height: 36px;
    padding: 0.4rem 0.85rem;
    border: none;
    border-radius: var(--radio-pill);
    background: transparent;
    color: var(--texto-suave);
    font-size: 0.875rem;
    font-weight: 600;
    cursor: pointer;
    transition: background var(--transicion), color var(--transicion), box-shadow var(--transicion);
  }

  .tabs button:hover {
    color: var(--texto);
  }

  .tabs button.activa {
    background: var(--color-primario);
    color: #fff;
    box-shadow: var(--sombra-sm);
  }

  .cuenta {
    padding: 0 0.35rem;
    border-radius: var(--radio-pill);
    background: rgb(100 116 139 / 0.16);
    font-size: 0.75rem;
    font-variant-numeric: tabular-nums;
  }

  .tabs button.activa .cuenta {
    background: rgb(255 255 255 / 0.22);
  }

  .mensaje {
    margin-bottom: 1.25rem;
  }

  .estado .spinner {
    margin-right: 0.4rem;
    vertical-align: -0.15em;
  }

  .estado.error {
    background: none;
    color: var(--color-error-texto);
  }

  .conteo {
    margin: 0 0 0.6rem;
    font-size: 0.875rem;
    font-weight: 500;
    color: var(--texto-tenue);
  }

  .tabla-contenedor {
    overflow-x: auto;
    transition: opacity var(--transicion);
  }

  .paginacion {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: center;
    gap: 1rem;
    margin-top: 1.25rem;
  }

  .pagina-info {
    font-size: 0.9rem;
    font-weight: 600;
    color: var(--texto-suave);
    font-variant-numeric: tabular-nums;
  }

  .actualizando {
    opacity: 0.55;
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

  tbody tr {
    transition: background var(--transicion);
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

  .usuario {
    font-weight: 600;
    color: var(--color-titulos);
    white-space: nowrap;
  }

  .usuario a {
    color: inherit;
  }

  .registrador {
    font-size: 0.85rem;
    color: var(--texto-suave);
    white-space: nowrap;
  }

  .libro {
    min-width: 180px;
  }

  .titulo {
    display: block;
    font-weight: 600;
    color: var(--color-titulos);
  }

  .autor {
    display: block;
    margin-top: 0.1rem;
    font-size: 0.8rem;
    color: var(--texto-tenue);
    font-style: italic;
  }

  .fecha {
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--texto-suave);
  }

  .fecha.vencida {
    color: var(--color-error-texto);
    font-weight: 600;
  }

  .interes {
    display: inline-flex;
    flex-direction: column;
    gap: 0.1rem;
    padding: 0.25rem 0.6rem;
    border: 1px solid var(--color-error-borde);
    border-radius: var(--radio-sm);
    background: var(--color-error-suave);
    color: var(--color-error-texto);
    font-size: 0.85rem;
    font-weight: 600;
    white-space: nowrap;
  }

  .interes small {
    font-size: 0.7rem;
    font-weight: 600;
    opacity: 0.85;
    text-transform: uppercase;
    letter-spacing: 0.04em;
  }

  .total {
    font-weight: 700;
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--color-titulos);
  }

  .sin-dato {
    color: var(--texto-tenue);
  }

  .acciones {
    white-space: nowrap;
  }

  .botones-fila {
    display: flex;
    flex-wrap: wrap;
    gap: 0.35rem;
  }
</style>
