<script>
  import { onMount } from 'svelte';

  import { getMultas, pagarMulta } from '#lib/api/multas.js';
  import { confirmar } from '#lib/stores/confirmacion.svelte.js';
  import { formatearFecha, formatearMonto } from '#lib/utils/formato.js';

  /** @type {import('#lib/api/multas.js').Multa[]} */
  let multas = $state([]);
  let cargando = $state(true);
  let actualizando = $state(false);
  let error = $state('');
  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  /** @type {number | null} */
  let procesandoId = $state(null);

  let busqueda = $state('');
  let filtro = $state('todas');

  /** @type {{ valor: string, etiqueta: string }[]} */
  const filtros = [
    { valor: 'todas', etiqueta: 'Todas' },
    { valor: 'pendientes', etiqueta: 'Pendientes' },
    { valor: 'pagadas', etiqueta: 'Pagadas' }
  ];

  let pendientes = $derived(multas.filter((multa) => !multa.pagada));
  let pagadas = $derived(multas.filter((multa) => multa.pagada));
  let totalPendiente = $derived(pendientes.reduce((suma, multa) => suma + multa.monto, 0));
  let totalCobrado = $derived(pagadas.reduce((suma, multa) => suma + multa.monto, 0));

  let visibles = $derived.by(() => {
    const texto = busqueda.trim().toLowerCase();

    return multas.filter((multa) => {
      if (filtro === 'pendientes' && multa.pagada) return false;
      if (filtro === 'pagadas' && !multa.pagada) return false;
      if (!texto) return true;

      return (
        multa.usuarioNombre.toLowerCase().includes(texto) ||
        (multa.libro?.titulo ?? '').toLowerCase().includes(texto) ||
        (multa.libro?.autor ?? '').toLowerCase().includes(texto)
      );
    });
  });

  /** @param {string} valor */
  function contar(valor) {
    if (valor === 'pendientes') return pendientes.length;
    if (valor === 'pagadas') return pagadas.length;
    return multas.length;
  }

  /** @param {boolean} [silencioso] */
  async function cargar(silencioso = false) {
    if (!silencioso) cargando = true;
    actualizando = true;
    error = '';

    try {
      multas = await getMultas();
    } catch (e) {
      error =
        'No se pudieron cargar las multas. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
      actualizando = false;
    }
  }

  onMount(() => {
    cargar();
  });

  /** @param {import('#lib/api/multas.js').Multa} multa */
  async function pagar(multa) {
    mensaje = null;
    const titulo = multa.libro?.titulo ?? 'este libro';

    const acepto = await confirmar({
      titulo: 'Registrar pago',
      mensaje: `¿Confirmás el pago de ${formatearMonto(multa.monto)} de la multa por "${titulo}" a nombre de ${multa.usuarioNombre}? Una vez registrado no se puede deshacer.`,
      textoOk: 'Registrar pago'
    });

    if (!acepto) return;

    procesandoId = multa.id;
    try {
      const { error: err } = await pagarMulta(multa.id);

      if (err) {
        mensaje = { tipo: 'error', texto: err };
        return;
      }

      mensaje = {
        tipo: 'ok',
        texto: `Se registró el pago de ${formatearMonto(multa.monto)} por "${titulo}".`
      };

      await cargar(true);
    } finally {
      procesandoId = null;
    }
  }

  function limpiarFiltros() {
    busqueda = '';
    filtro = 'todas';
  }
</script>

<svelte:head>
  <title>Multas · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin" class="volver">← Volver a la administración</a>

  <div class="encabezado">
    <div>
      <h1 class="titulo-seccion">Multas</h1>
      <p class="subtitulo-seccion">
        Revisá las multas por devoluciones tardías y registrá los pagos.
      </p>
    </div>
  </div>

  <div class="resumen">
    <div class="card resumen-item error">
      <span class="resumen-num">{pendientes.length}</span>
      <span class="resumen-etiqueta">Pendientes</span>
    </div>
    <div class="card resumen-item error">
      <span class="resumen-num">{formatearMonto(totalPendiente)}</span>
      <span class="resumen-etiqueta">Por cobrar</span>
    </div>
    <div class="card resumen-item exito">
      <span class="resumen-num">{pagadas.length}</span>
      <span class="resumen-etiqueta">Pagadas</span>
    </div>
    <div class="card resumen-item exito">
      <span class="resumen-num">{formatearMonto(totalCobrado)}</span>
      <span class="resumen-etiqueta">Cobrado</span>
    </div>
  </div>

  <div class="barra">
    <div class="buscador">
      <span class="lupa" aria-hidden="true">🔍</span>
      <input
        type="search"
        placeholder="Buscar por usuario, título o autor..."
        aria-label="Buscar multas"
        bind:value={busqueda}
      />
    </div>

    <div class="tabs" role="tablist" aria-label="Filtrar multas">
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

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
    </p>
  {/if}

  {#if error}
    <p class="estado error" role="alert">{error}</p>
  {:else if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando multas...</p>
  {:else if multas.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🧾</span>
      <p>
        No hay multas registradas. Se generan automáticamente cuando un libro se devuelve después
        de la fecha prevista.
      </p>
      <a class="btn btn-acento" href="/admin/prestamos">Ir a préstamos</a>
    </div>
  {:else if visibles.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🔎</span>
      <p>No hay multas que coincidan con la búsqueda o el filtro elegido.</p>
      <button type="button" class="btn btn-secundario" onclick={limpiarFiltros}>
        Limpiar filtros
      </button>
    </div>
  {:else}
    <p class="conteo">{visibles.length} {visibles.length === 1 ? 'multa' : 'multas'}</p>

    <div class="tabla-contenedor card" class:actualizando>
      <table>
        <thead>
          <tr>
            <th>Usuario</th>
            <th>Libro</th>
            <th>Préstamo</th>
            <th>Días de atraso</th>
            <th>Monto</th>
            <th>Estado</th>
            <th>Fecha de pago</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#each visibles as multa (multa.id)}
            <tr>
              <td class="usuario">{multa.usuarioNombre}</td>
              <td class="libro">
                <span class="titulo">{multa.libro?.titulo ?? 'Libro eliminado'}</span>
                <span class="autor">{multa.libro?.autor ?? '—'}</span>
              </td>
              <td class="prestamo">
                <span>Prestado {formatearFecha(multa.fechaPrestamo)}</span>
                <small>Vencía {formatearFecha(multa.fechaPrevista)}</small>
              </td>
              <td class="num">{multa.diasAtraso} {multa.diasAtraso === 1 ? 'día' : 'días'}</td>
              <td class="monto" class:pagada={multa.pagada}>{formatearMonto(multa.monto)}</td>
              <td>
                <span class="estado-multa" class:pagada={multa.pagada}>
                  {multa.pagada ? 'Pagada' : 'Pendiente'}
                </span>
              </td>
              <td class="fecha">{multa.pagada ? formatearFecha(multa.fechaPago) : '—'}</td>
              <td class="acciones">
                {#if multa.pagada}
                  <span class="sin-dato">—</span>
                {:else}
                  <button
                    type="button"
                    class="btn btn-primario btn-chico"
                    disabled={procesandoId === multa.id}
                    onclick={() => pagar(multa)}
                  >
                    {procesandoId === multa.id ? 'Registrando...' : 'Registrar pago'}
                  </button>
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

  .resumen-item.error {
    border-left-color: var(--color-error);
  }

  .resumen-item.exito {
    border-left-color: var(--color-exito);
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

  .prestamo {
    display: flex;
    flex-direction: column;
    gap: 0.1rem;
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--texto-suave);
  }

  .prestamo small {
    font-size: 0.75rem;
    color: var(--texto-tenue);
  }

  .num,
  .fecha {
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--texto-suave);
  }

  .monto {
    font-weight: 700;
    white-space: nowrap;
    font-variant-numeric: tabular-nums;
    color: var(--color-error-texto);
  }

  .monto.pagada {
    color: var(--color-exito-texto);
  }

  .estado-multa {
    display: inline-flex;
    align-items: center;
    gap: 0.35rem;
    padding: 3px 10px;
    border: 1px solid var(--color-error-borde);
    border-radius: var(--radio-pill);
    background: var(--color-error-suave);
    color: var(--color-error-texto);
    font-size: 0.8rem;
    font-weight: 600;
    white-space: nowrap;
  }

  .estado-multa::before {
    content: '';
    width: 7px;
    height: 7px;
    border-radius: 50%;
    background: currentColor;
    opacity: 0.9;
  }

  .estado-multa.pagada {
    border-color: var(--color-exito-borde);
    background: var(--color-exito-suave);
    color: var(--color-exito-texto);
  }

  .sin-dato {
    color: var(--texto-tenue);
  }

  .acciones {
    white-space: nowrap;
  }
</style>
