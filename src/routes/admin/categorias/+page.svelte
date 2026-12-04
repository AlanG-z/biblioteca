<script>
  import { onMount } from 'svelte';
  import { getCategorias, getLibros, crearCategoria } from '#lib/api/libros.js';

  /** @type {{ id: number, nombre: string }[]} */
  let categorias = $state([]);
  /** @type {any[]} */
  let libros = $state([]);

  let cargando = $state(true);
  let error = $state('');
  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);

  let nombre = $state('');
  let errorNombre = $state('');
  let guardando = $state(false);
  let busqueda = $state('');

  /** @type {Map<number, number>} */
  let conteo = $derived.by(() => {
    /** @type {Map<number, number>} */
    const mapa = new Map();
    for (const libro of libros) {
      if (libro.categoriaId == null) continue;
      mapa.set(libro.categoriaId, (mapa.get(libro.categoriaId) ?? 0) + 1);
    }
    return mapa;
  });

  let visibles = $derived.by(() => {
    const texto = busqueda.trim().toLowerCase();

    return categorias
      .filter((categoria) => !texto || categoria.nombre.toLowerCase().includes(texto))
      .map((categoria) => ({ ...categoria, libros: conteo.get(categoria.id) ?? 0 }));
  });

  async function cargar() {
    cargando = true;
    error = '';

    try {
      const [lista, catalogo] = await Promise.all([getCategorias(), getLibros()]);
      categorias = lista ?? [];
      libros = catalogo;
    } catch (e) {
      error =
        'No se pudieron cargar las categorías. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  }

  onMount(cargar);

  function validar() {
    const texto = nombre.trim();

    if (texto.length < 2) {
      errorNombre = 'Ingresá el nombre de la categoría (mínimo 2 caracteres)';
      return false;
    }
    if (texto.length > 60) {
      errorNombre = 'El nombre no puede superar los 60 caracteres';
      return false;
    }

    errorNombre = '';
    return true;
  }

  /** @param {SubmitEvent} evento */
  async function guardar(evento) {
    evento.preventDefault();
    mensaje = null;
    if (!validar()) return;

    guardando = true;
    try {
      const texto = nombre.trim();
      const { categoria, error: err } = await crearCategoria(texto);

      if (err) {
        mensaje = { tipo: 'error', texto: err };
        return;
      }

      mensaje = {
        tipo: 'ok',
        texto: `Se creó la categoría "${categoria?.nombre ?? texto}".`
      };
      nombre = '';

      if (categoria) {
        categorias = [...categorias, categoria].sort((a, b) =>
          a.nombre.localeCompare(b.nombre, 'es')
        );
      }
    } finally {
      guardando = false;
    }
  }
</script>

<svelte:head>
  <title>Categorías · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin" class="volver">← Volver a la administración</a>

  <div class="encabezado">
    <h1 class="titulo-seccion">Categorías</h1>
    <p class="subtitulo-seccion">
      Clasificá el catálogo. Sólo el superadmin puede crear categorías nuevas.
    </p>
  </div>

  <form class="card formulario" onsubmit={guardar} novalidate>
    <label class="campo">
      Nueva categoría
      <input
        type="text"
        bind:value={nombre}
        maxlength="60"
        placeholder="Ej.: Novela histórica"
        aria-invalid={!!errorNombre}
      />
      {#if errorNombre}<span class="campo-error">{errorNombre}</span>{/if}
    </label>

    <button class="btn btn-primario" type="submit" disabled={guardando}>
      {#if guardando}<span class="spinner" aria-hidden="true"></span>{/if}
      {guardando ? 'Creando...' : 'Agregar categoría'}
    </button>
  </form>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
    </p>
  {/if}

  <div class="barra">
    <div class="buscador">
      <span class="lupa" aria-hidden="true">🔍</span>
      <input
        type="search"
        placeholder="Buscar categoría..."
        aria-label="Buscar categorías"
        bind:value={busqueda}
      />
    </div>
  </div>

  {#if error}
    <p class="estado error" role="alert">{error}</p>
  {:else if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando categorías...</p>
  {:else if categorias.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🏷️</span>
      <p>Todavía no hay categorías. Creá la primera con el formulario de arriba.</p>
    </div>
  {:else if visibles.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">🔎</span>
      <p>No hay categorías que coincidan con la búsqueda.</p>
      <button type="button" class="btn btn-secundario" onclick={() => (busqueda = '')}>
        Limpiar búsqueda
      </button>
    </div>
  {:else}
    <div class="tabla-contenedor card tabla-cards">
      <table>
        <thead>
          <tr>
            <th>Categoría</th>
            <th>Libros</th>
          </tr>
        </thead>
        <tbody>
          {#each visibles as categoria (categoria.id)}
            <tr>
              <td class="nombre">{categoria.nombre}</td>
              <td class="num" data-label="Libros">
                {#if categoria.libros > 0}
                  {categoria.libros}
                {:else}
                  <span class="sin-dato">Sin libros</span>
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
    max-width: 900px;
    padding-top: 2.5rem;
  }

  .encabezado {
    margin: 1rem 0 1.5rem;
  }

  .encabezado p {
    margin-top: 0.35rem;
  }

  .formulario {
    display: flex;
    flex-wrap: wrap;
    align-items: flex-end;
    gap: 0.9rem;
    padding: 1.25rem;
    margin-bottom: 1.25rem;
  }

  .formulario .campo {
    flex: 1 1 260px;
  }

  .formulario .btn {
    min-height: 44px;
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
  }

  .num {
    font-variant-numeric: tabular-nums;
    font-weight: 600;
    color: var(--texto-suave);
    white-space: nowrap;
  }

  .sin-dato {
    color: var(--texto-tenue);
    font-weight: 400;
  }
</style>
