<script>
  import { onMount } from 'svelte';

  import { getPrestamos } from '#lib/api/prestamos.js';
  import { formatearFecha, formatearMonto } from '#lib/utils/formato.js';
  import { INTERES_POR_DIA } from '#lib/utils/costos.js';
  import EstadoBadge from '#lib/components/prestamos/EstadoBadge.svelte';

  /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
  let prestamos = $state([]);
  let cargando = $state(true);
  let actualizando = $state(false);
  let error = $state('');

  let busqueda = $state('');
  let filtro = $state('todos');

  /** @type {{ valor: string, etiqueta: string }[]} */
  const filtros = [
    { valor: 'todos', etiqueta: 'Todos' },
    { valor: 'en-curso', etiqueta: 'En curso' },
    { valor: 'devueltos', etiqueta: 'Devueltos' }
  ];

  let conInteres = $derived(prestamos.filter((prestamo) => prestamo.diasAtraso > 0));
  let enCurso = $derived(conInteres.filter((prestamo) => prestamo.fechaReal === null));
  let devueltos = $derived(conInteres.filter((prestamo) => prestamo.fechaReal !== null));

  let totalInteres = $derived(
    conInteres.reduce((suma, prestamo) => suma + prestamo.interes, 0)
  );
  let totalInteresEnCurso = $derived(
    enCurso.reduce((suma, prestamo) => suma + prestamo.interes, 0)
  );
  let totalInteresDevuelto = $derived(
    devueltos.reduce((suma, prestamo) => suma + prestamo.interes, 0)
  );
  let totalACobrar = $derived(conInteres.reduce((suma, prestamo) => suma + prestamo.total, 0));

  let visibles = $derived.by(() => {
    const texto = busqueda.trim().toLowerCase();

    return conInteres.filter((prestamo) => {
      if (filtro === 'en-curso' && prestamo.fechaReal !== null) return false;
      if (filtro === 'devueltos' && prestamo.fechaReal === null) return false;
      if (!texto) return true;

      return (
        prestamo.usuarioNombre.toLowerCase().includes(texto) ||
        (prestamo.libro?.titulo ?? '').toLowerCase().includes(texto) ||
        (prestamo.libro?.autor ?? '').toLowerCase().includes(texto)
      );
    });
  });

  /** @param {string} valor */
  function contar(valor) {
    if (valor === 'en-curso') return enCurso.length;
    if (valor === 'devueltos') return devueltos.length;
    return conInteres.length;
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
        'No se pudieron cargar los intereses. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
      actualizando = false;
    }
  }

  onMount(() => {
    cargar();
  });

  function limpiarFiltros() {
    busqueda = '';
    filtro = 'todos';
  }
</script>

<svelte:head>
  <title>Intereses · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin" class="volver">← Volver a la administración</a>

  <div class="encabezado">
    <div>
      <h1 class="titulo-seccion">Intereses</h1>
      <p class="subtitulo-seccion">
        Interés acumulado por devoluciones atrasadas: {formatearMonto(INTERES_POR_DIA)} por día.
      </p>
    </div>
  </div>

  <div class="resumen">
    <div class="card resumen-item advertencia">
      <span class="resumen-num">{enCurso.length}</span>
      <span class="resumen-etiqueta">En curso</span>
    </div>
    <div class="card resumen-item error">
      <span class="resumen-num">{formatearMonto(totalInteresEnCurso)}</span>
      <span class="resumen-etiqueta">Interés en curso</span>
    </div>
    <div class="card resumen-item exito">
      <span class="resumen-num">{formatearMonto(totalInteresDevuelto)}</span>
      <span class="resumen-etiqueta">Interés ya devengado</span>
    </div>
    <div class="card resumen-item neutro">
      <span class="resumen-num">{formatearMonto(totalACobrar)}</span>
      <span class="resumen-etiqueta">Total de préstamos</span>
    </div>
  </div>

  <div class="barra">
    <div class="buscador">
      <span class="lupa" aria-hidden="true">🔍</span>
      <input
        type="search"
        placeholder="Buscar por usuario, título o autor..."
        aria-label="Buscar intereses"
        bind:value={busqueda}
      />
    </div>

    <div class="tabs" role="tablist" aria-label="Filtrar intereses">
      {#each filtros as f (f.valor)}
        <button
          type="button"
          role="tab"
          aria-selected={filtro === f.valor}
          class:activa={filtro === f.valor}
          onclick={() => (filtro = f.valor)}
        >
          {f.etiqueta}
          <span class="cuenta">{contar(f.valor)}</span>
        </button>
      {/each}
    </div>
  </div>

  {#if error}
    <p class="estado error" role="alert">{error}</p>
  {:else if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando intereses...</p>
  {:else if conInteres.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🧾</span>
      <p>
        No hay intereses acumulados. Se generan cuando un libro se devuelve después de la fecha
        prevista o mientras sigue sin devolverse.
      </p>
      <a class="btn btn-acento" href="/admin/prestamos">Ir a préstamos</a>
    </div>
  {:else if visibles.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🔎</span>
      <p>No hay intereses que coincidan con la búsqueda o el filtro elegido.</p>
      <button type="button" class="btn btn-secundario" onclick={limpiarFiltros}>
        Limpiar filtros
      </button>
    </div>
  {:else}
    <p class="conteo">
      {visibles.length} {visibles.length === 1 ? 'préstamo con interés' : 'préstamos con interés'} ·
      Total acumulado: {formatearMonto(totalInteres)}
    </p>

    <div class="tabla-contenedor card tabla-cards" class:actualizando>
      <table>
        <thead>
          <tr>
            <th>Usuario</th>
            <th>Libro</th>
            <th>Vence</th>
            <th>Devuelto</th>
            <th>Días de atraso</th>
            <th>Interés</th>
            <th>Total</th>
            <th>Estado</th>
          </tr>
        </thead>
        <tbody>
          {#each visibles as prestamo (prestamo.id)}
            <tr>
              <td class="usuario">{prestamo.usuarioNombre}</td>
              <td class="libro" data-label="Libro">
                <span class="titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                <span class="autor">{prestamo.libro?.autor ?? '—'}</span>
              </td>
              <td class="fecha" data-label="Vence">
                {formatearFecha(prestamo.fechaPrevista)}
              </td>
              <td class="fecha" data-label="Devuelto">{formatearFecha(prestamo.fechaReal)}</td>
              <td class="num" data-label="Días de atraso">
                {prestamo.diasAtraso} {prestamo.diasAtraso === 1 ? 'día' : 'días'}
              </td>
              <td class="interes" data-label="Interés">{formatearMonto(prestamo.interes)}</td>
              <td class="total" data-label="Total">{formatearMonto(prestamo.total)}</td>
              <td data-label="Estado">
                <EstadoBadge estado={prestamo.estado} />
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
    max-width: 1120px;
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
      grid-template-columns: repeat(4, minmax(0, 1fr));
    }
  }

  .resumen-item {
    display: flex;
    flex-direction: column;
    gap: 0.15rem;
    padding: 0.9rem 1rem;
    border-left: 4px solid var(--borde-fuerte);
  }

  .resumen-item.advertencia {
    border-left-color: var(--color-advertencia);
  }

  .resumen-item.error {
    border-left-color: var(--color-error);
  }

  .resumen-item.exito {
    border-left-color: var(--color-exito);
  }

  .resumen-item.neutro {
    border-left-color: var(--color-primario);
  }

  .resumen-num {
    font-family: var(--fuente-titulos);
    font-size: 1.45rem;
    font-weight: 700;
    line-height: 1.2;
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

  .fecha,
  .num {
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--texto-suave);
  }

  .interes {
    font-weight: 700;
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--color-error-texto);
  }

  .total {
    font-weight: 700;
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--color-titulos);
  }
</style>
