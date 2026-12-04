<script>
  import { onMount } from 'svelte';
  import { page } from '$app/state';
  import { getPerfil } from '#lib/api/perfiles.js';
  import { getPrestamosDeUsuario } from '#lib/api/prestamos.js';
  import { formatearMonto } from '#lib/utils/formato.js';
  import { PRECIO_PRESTAMO } from '#lib/utils/costos.js';
  import PrestamoCard from '#lib/components/prestamos/PrestamoCard.svelte';

  const id = page.params.id ?? '';

  /** @type {import('#lib/api/perfiles.js').Perfil | null} */
  let cliente = $state(/** @type {import('#lib/api/perfiles.js').Perfil | null} */ (null));
  /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
  let prestamos = $state([]);

  let cargando = $state(true);
  let error = $state('');
  let filtro = $state('todos');

  const filtros = [
    { valor: 'todos', etiqueta: 'Todos' },
    { valor: 'activo', etiqueta: 'Activos' },
    { valor: 'atrasado', etiqueta: 'Atrasados' },
    { valor: 'devuelto', etiqueta: 'Devueltos' }
  ];

  let activos = $derived(prestamos.filter((prestamo) => prestamo.fechaReal === null));
  let atrasados = $derived(prestamos.filter((prestamo) => prestamo.estado === 'atrasado'));
  let devueltos = $derived(prestamos.filter((prestamo) => prestamo.fechaReal !== null));

  let porCobrar = $derived(activos.reduce((suma, prestamo) => suma + prestamo.total, 0));
  let cobrado = $derived(devueltos.reduce((suma, prestamo) => suma + prestamo.total, 0));

  let favoritos = $derived.by(() => {
    /** @type {Map<number, { id: number, titulo: string, autor: string, categoria: string | null, total: number }>} */
    const librosMap = new Map();
    /** @type {Map<string, number>} */
    const categoriasMap = new Map();

    for (const prestamo of prestamos) {
      const libro = prestamo.libro;

      if (libro) {
        const acumulado = librosMap.get(libro.id);
        if (acumulado) {
          acumulado.total += 1;
        } else {
          librosMap.set(libro.id, {
            id: libro.id,
            titulo: libro.titulo,
            autor: libro.autor,
            categoria: libro.categoria,
            total: 1
          });
        }
      }

      const categoria = libro?.categoria ?? 'Sin categoría';
      categoriasMap.set(categoria, (categoriasMap.get(categoria) ?? 0) + 1);
    }

    const libro =
      [...librosMap.values()].sort(
        (a, b) => b.total - a.total || a.titulo.localeCompare(b.titulo)
      )[0] ?? null;

    const categoria =
      [...categoriasMap.entries()]
        .map(([nombre, total]) => ({ nombre, total }))
        .sort((a, b) => b.total - a.total || a.nombre.localeCompare(b.nombre))[0] ?? null;

    return { libro, categoria };
  });

  let visibles = $derived(
    filtro === 'todos' ? prestamos : prestamos.filter((prestamo) => prestamo.estado === filtro)
  );

  onMount(async () => {
    try {
      const [perfil, lista] = await Promise.all([getPerfil(id), getPrestamosDeUsuario(id)]);

      if (!perfil) {
        error = 'No encontramos ese cliente.';
        return;
      }
      if (perfil.rol !== 'cliente') {
        error = 'Ese perfil no es una ficha de cliente.';
        return;
      }

      cliente = perfil;
      prestamos = lista;
    } catch (e) {
      error = 'No se pudo cargar el cliente. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  });
</script>

<svelte:head>
  <title>{cliente?.nombre ?? 'Cliente'} · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina contenedor">
  <a href="/admin/clientes" class="volver">← Volver a los clientes</a>

  {#if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando cliente...</p>
  {:else if error}
    <p class="estado error" role="alert">{error}</p>
  {:else if cliente}
    <div class="encabezado">
      <div class="identidad">
        <span class="avatar" aria-hidden="true">{cliente.nombre.charAt(0).toUpperCase()}</span>
        <div>
          <h1 class="titulo-seccion">{cliente.nombre}</h1>
          <p class="subtitulo-seccion">{cliente.email ?? 'Sin email registrado'}</p>
        </div>
      </div>

      <div class="acciones-cabecera">
        <a class="btn btn-secundario" href={`/admin/clientes/${cliente.id}/editar`}>
          Editar ficha
        </a>
        <a class="btn btn-primario" href={`/admin/prestamos/nuevo?cliente=${cliente.id}`}>
          + Registrar préstamo
        </a>
      </div>
    </div>

    <div class="kpis">
      <div class="card kpi exito">
        <span class="kpi-valor">{activos.length}</span>
        <span class="kpi-etiqueta">Préstamos activos</span>
      </div>
      <div class="card kpi error">
        <span class="kpi-valor">{atrasados.length}</span>
        <span class="kpi-etiqueta">Atrasados</span>
      </div>
      <div class="card kpi neutro">
        <span class="kpi-valor">{devueltos.length}</span>
        <span class="kpi-etiqueta">Devueltos</span>
      </div>
      <div class="card kpi advertencia">
        <span class="kpi-valor">{formatearMonto(porCobrar)}</span>
        <span class="kpi-etiqueta">Por cobrar</span>
      </div>
      <div class="card kpi">
        <span class="kpi-valor">{formatearMonto(cobrado)}</span>
        <span class="kpi-etiqueta">Total devuelto</span>
      </div>
    </div>

    {#if prestamos.length > 0}
      <div class="favoritos">
        <article class="card favorito">
          <span class="favorito-icono" aria-hidden="true">📚</span>
          <div class="favorito-cuerpo">
            <span class="favorito-etiqueta">Libro más pedido</span>
            <strong class="favorito-titulo">{favoritos.libro?.titulo ?? '—'}</strong>
            <span class="favorito-detalle">
              {favoritos.libro?.autor ?? ''}
              {#if favoritos.libro?.categoria}· {favoritos.libro.categoria}{/if}
            </span>
          </div>
          <span class="favorito-valor">
            {favoritos.libro?.total ?? 0}
            <small>{favoritos.libro?.total === 1 ? 'vez' : 'veces'}</small>
          </span>
        </article>

        <article class="card favorito">
          <span class="favorito-icono" aria-hidden="true">🏷️</span>
          <div class="favorito-cuerpo">
            <span class="favorito-etiqueta">Categoría más pedida</span>
            <strong class="favorito-titulo">{favoritos.categoria?.nombre ?? '—'}</strong>
            <span class="favorito-detalle">La que más pidió este cliente</span>
          </div>
          <span class="favorito-valor">
            {favoritos.categoria?.total ?? 0}
            <small>{favoritos.categoria?.total === 1 ? 'préstamo' : 'préstamos'}</small>
          </span>
        </article>
      </div>
    {/if}

    {#if atrasados.length > 0}
      <p class="mensaje error" role="alert">
        {cliente.nombre} tiene {atrasados.length}
        {atrasados.length === 1 ? 'préstamo atrasado' : 'préstamos atrasados'}. El interés se
        acumula por cada día de atraso.
      </p>
    {/if}

    <div class="tabs" role="tablist" aria-label="Filtrar préstamos del cliente">
      {#each filtros as f (f.valor)}
        <button
          type="button"
          role="tab"
          aria-selected={filtro === f.valor}
          class:activa={filtro === f.valor}
          onclick={() => (filtro = f.valor)}
        >
          {f.etiqueta}
        </button>
      {/each}
    </div>

    {#if prestamos.length === 0}
      <div class="estado-vacio">
        <span class="vacio-icono" aria-hidden="true">📖</span>
        <p>{cliente.nombre} todavía no tiene préstamos registrados.</p>
        <a class="btn btn-acento" href={`/admin/prestamos/nuevo?cliente=${cliente.id}`}>
          Registrar el primero
        </a>
      </div>
    {:else if visibles.length === 0}
      <div class="estado-vacio">
        <span class="vacio-icono" aria-hidden="true">🗂️</span>
        <p>No hay préstamos en esta categoría.</p>
      </div>
    {:else}
      <div class="lista">
        {#each visibles as prestamo (prestamo.id)}
          <PrestamoCard {prestamo} vista="admin"/>
        {/each}
      </div>
    {/if}

    <p class="nota">
      Cada préstamo cuesta {formatearMonto(PRECIO_PRESTAMO)} y el interés por atraso se calcula por
      día. Para editar un préstamo o registrar una devolución, usá el listado de préstamos.
      <a href="/admin/prestamos">Ir a préstamos →</a>
    </p>
  {/if}
</section>

<style>
  .pagina {
    max-width: 920px;
    padding-top: 2.5rem;
  }

  .encabezado {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 1rem;
    margin: 1rem 0 1.5rem;
  }

  .identidad {
    display: flex;
    align-items: center;
    gap: 0.9rem;
  }

  .avatar {
    display: grid;
    place-items: center;
    flex: none;
    width: 3rem;
    height: 3rem;
    border-radius: 50%;
    background: var(--color-primario);
    color: #fff;
    font-size: 1.25rem;
    font-weight: 700;
  }

  .identidad p {
    margin-top: 0.2rem;
  }

  .acciones-cabecera {
    display: flex;
    flex-wrap: wrap;
    gap: 0.5rem;
  }

  .kpis {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 0.75rem;
    margin-bottom: 1.25rem;
  }

  @media (min-width: 760px) {
    .kpis {
      grid-template-columns: repeat(5, minmax(0, 1fr));
    }
  }

  .kpi {
    display: flex;
    flex-direction: column;
    gap: 0.15rem;
    padding: 0.9rem 1rem;
    border-left: 4px solid var(--borde-fuerte);
  }

  .kpi.exito {
    border-left-color: var(--color-exito);
  }

  .kpi.error {
    border-left-color: var(--color-error);
  }

  .kpi.neutro {
    border-left-color: var(--color-primario);
  }

  .kpi.advertencia {
    border-left-color: var(--color-advertencia);
  }

  .kpi-valor {
    font-family: var(--fuente-titulos);
    font-size: 1.45rem;
    font-weight: 700;
    line-height: 1.1;
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }

  .kpi-etiqueta {
    font-size: 0.75rem;
    font-weight: 600;
    letter-spacing: 0.05em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .favoritos {
    display: grid;
    gap: 0.75rem;
    margin-bottom: 1.25rem;
  }

  @media (min-width: 720px) {
    .favoritos {
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
  }

  .favorito {
    display: flex;
    align-items: center;
    gap: 0.85rem;
    padding: 0.9rem 1rem;
  }

  .favorito-icono {
    flex: none;
    font-size: 1.5rem;
    line-height: 1;
  }

  .favorito-cuerpo {
    display: flex;
    flex: 1;
    flex-direction: column;
    gap: 0.1rem;
    min-width: 0;
  }

  .favorito-etiqueta {
    font-size: 0.7rem;
    font-weight: 700;
    letter-spacing: 0.05em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .favorito-titulo {
    overflow: hidden;
    font-family: var(--fuente-titulos);
    font-size: 1.05rem;
    color: var(--color-titulos);
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .favorito-detalle {
    overflow: hidden;
    font-size: 0.8rem;
    color: var(--texto-suave);
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .favorito-valor {
    flex: none;
    font-family: var(--fuente-titulos);
    font-size: 1.4rem;
    font-weight: 700;
    line-height: 1.05;
    color: var(--color-primario-texto);
    font-variant-numeric: tabular-nums;
    text-align: right;
  }

  .favorito-valor small {
    display: block;
    font-family: var(--fuente);
    font-size: 0.62rem;
    font-weight: 600;
    letter-spacing: 0.04em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .tabs {
    display: flex;
    flex-wrap: wrap;
    gap: 0.4rem;
    margin-bottom: 1.25rem;
    padding: 0.3rem;
    width: fit-content;
    background: var(--superficie-2);
    border: 1px solid var(--borde);
    border-radius: var(--radio-pill);
  }

  .tabs button {
    min-height: 36px;
    padding: 0.4rem 1rem;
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

  .lista {
    display: flex;
    flex-direction: column;
    gap: 1rem;
  }

  .mensaje {
    margin-bottom: 1.25rem;
    font-weight: 600;
  }

  .nota {
    margin-top: 2rem;
    padding: 0.85rem 1rem;
    border-radius: var(--radio);
    background: var(--superficie-2);
    font-size: 0.875rem;
    color: var(--texto-suave);
  }

  .nota a {
    font-weight: 600;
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
