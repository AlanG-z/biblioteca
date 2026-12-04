<script>
  import { onMount } from 'svelte';
  import { getClientes } from '#lib/api/perfiles.js';
  import { getPrestamos } from '#lib/api/prestamos.js';
  import { formatearMonto } from '#lib/utils/formato.js';

  /** @type {import('#lib/api/perfiles.js').Perfil[]} */
  let clientes = $state([]);
  /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
  let prestamos = $state([]);

  let cargando = $state(true);
  let error = $state('');
  let busqueda = $state('');

  const POR_PAGINA = 10;
  let pagina = $state(1);

  let filas = $derived.by(() => {
    const texto = busqueda.trim().toLowerCase();

    return clientes
      .filter(
        (cliente) =>
          !texto ||
          cliente.nombre.toLowerCase().includes(texto) ||
          (cliente.email ?? '').toLowerCase().includes(texto)
      )
      .map((cliente) => {
        const suyos = prestamos.filter((prestamo) => prestamo.usuarioId === cliente.id);
        const activos = suyos.filter((prestamo) => prestamo.fechaReal === null);
        const atrasados = activos.filter((prestamo) => prestamo.estado === 'atrasado');
        const devueltos = suyos.filter((prestamo) => prestamo.fechaReal !== null);

        return {
          ...cliente,
          totalPrestamos: suyos.length,
          activos: activos.length,
          atrasados: atrasados.length,
          devueltos: devueltos.length,
          interesPendiente: activos.reduce((suma, prestamo) => suma + prestamo.interes, 0)
        };
      });
  });

  let conPrestamos = $derived(filas.filter((fila) => fila.activos > 0).length);
  let conAtrasos = $derived(filas.filter((fila) => fila.atrasados > 0).length);

  let totalPaginas = $derived(Math.max(1, Math.ceil(filas.length / POR_PAGINA)));

  let filasPagina = $derived(
    filas.slice((pagina - 1) * POR_PAGINA, pagina * POR_PAGINA)
  );

  // si cambia la búsqueda, la página actual puede quedar fuera de rango
  $effect(() => {
    if (pagina > totalPaginas) pagina = totalPaginas;
  });

  async function cargar() {
    cargando = true;
    error = '';
    try {
      const [fichas, lista] = await Promise.all([getClientes(), getPrestamos()]);
      clientes = fichas;
      prestamos = lista;
    } catch (e) {
      error = 'No se pudieron cargar los clientes. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  }

  onMount(cargar);
</script>

<svelte:head>
  <title>Clientes · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin" class="volver">← Volver a la administración</a>

  <div class="encabezado">
    <div>
      <h1 class="titulo-seccion">Clientes</h1>
      <p class="subtitulo-seccion">
        Fichas de los lectores. Cada préstamo se registra a nombre de un cliente.
      </p>
    </div>

    <a class="btn btn-primario" href="/admin/clientes/nuevo">+ Nuevo cliente</a>
  </div>

  <div class="resumen">
    <div class="card resumen-item">
      <span class="resumen-num">{clientes.length}</span>
      <span class="resumen-etiqueta">Clientes</span>
    </div>
    <div class="card resumen-item exito">
      <span class="resumen-num">{conPrestamos}</span>
      <span class="resumen-etiqueta">Con préstamos activos</span>
    </div>
    <div class="card resumen-item error">
      <span class="resumen-num">{conAtrasos}</span>
      <span class="resumen-etiqueta">Con atrasos</span>
    </div>
  </div>

  <div class="barra">
    <div class="buscador">
      <span class="lupa" aria-hidden="true">🔍</span>
      <input
        type="search"
        placeholder="Buscar por nombre o email..."
        aria-label="Buscar clientes"
        bind:value={busqueda}
        oninput={() => (pagina = 1)}
      />
    </div>
  </div>

  {#if error}
    <p class="estado error" role="alert">{error}</p>
  {:else if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando clientes...</p>
  {:else if clientes.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">👤</span>
      <p>Todavía no hay clientes cargados. Creá la primera ficha para poder prestar libros.</p>
      <a class="btn btn-acento" href="/admin/clientes/nuevo">Crear cliente</a>
    </div>
  {:else if filas.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🔎</span>
      <p>No hay clientes que coincidan con la búsqueda.</p>
      <button
        type="button"
        class="btn btn-secundario"
        onclick={() => {
          busqueda = '';
          pagina = 1;
        }}
      >
        Limpiar búsqueda
      </button>
    </div>
  {:else}
    <p class="conteo">
      {#if filas.length === 1}
        1 cliente
      {:else}
        Mostrando {(pagina - 1) * POR_PAGINA + 1} a {Math.min(
          pagina * POR_PAGINA,
          filas.length
        )} de {filas.length} clientes
      {/if}
    </p>

    <div class="tabla-contenedor card tabla-cards">
      <table>
        <thead>
          <tr>
            <th>Cliente</th>
            <th>Email</th>
            <th>Préstamos</th>
            <th>Activos</th>
            <th>Atrasados</th>
            <th>Interés pendiente</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#each filasPagina as cliente (cliente.id)}
            <tr>
              <td class="nombre">
                <a href={`/admin/clientes/${cliente.id}`}>{cliente.nombre}</a>
              </td>
              <td class="email" data-label="Email">{cliente.email ?? '—'}</td>
              <td class="num" data-label="Préstamos">{cliente.totalPrestamos}</td>
              <td class="num" data-label="Activos">{cliente.activos}</td>
              <td class="num" data-label="Atrasados">
                {#if cliente.atrasados > 0}
                  <span class="badge error">{cliente.atrasados}</span>
                {:else}
                  <span class="sin-dato">—</span>
                {/if}
              </td>
              <td class="monto" data-label="Interés pendiente">
                {cliente.interesPendiente > 0 ? formatearMonto(cliente.interesPendiente) : '—'}
              </td>
              <td class="acciones" data-label="Acciones">
                <a class="btn btn-secundario btn-chico" href={`/admin/clientes/${cliente.id}`}>
                  Ver dashboard
                </a>
              </td>
            </tr>
          {/each}
        </tbody>
      </table>
    </div>

    {#if totalPaginas > 1}
      <nav class="paginacion" aria-label="Paginación de clientes">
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
    max-width: 1100px;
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

  .resumen-item.error {
    border-left-color: var(--color-error);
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

  .conteo {
    margin: 0 0 0.6rem;
    font-size: 0.875rem;
    font-weight: 500;
    color: var(--texto-tenue);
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

  .nombre a {
    color: inherit;
  }

  .email {
    color: var(--texto-suave);
    font-size: 0.875rem;
  }

  .num {
    font-variant-numeric: tabular-nums;
    font-weight: 600;
    color: var(--texto-suave);
  }

  .monto {
    font-variant-numeric: tabular-nums;
    color: var(--texto-suave);
    white-space: nowrap;
  }

  .badge.error {
    display: inline-block;
    min-width: 1.5rem;
    padding: 1px 0.4rem;
    border: 1px solid var(--color-error-borde);
    border-radius: var(--radio-pill);
    background: var(--color-error-suave);
    color: var(--color-error-texto);
    font-size: 0.8rem;
    font-weight: 700;
    text-align: center;
  }

  .sin-dato {
    color: var(--texto-tenue);
  }

  .acciones {
    white-space: nowrap;
  }

  .estado .spinner {
    margin-right: 0.4rem;
    vertical-align: -0.15em;
  }

  .estado.error {
    background: none;
    color: var(--color-error-texto);
  }
</style>
