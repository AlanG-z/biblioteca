<script>
  import { onMount } from 'svelte';
  import { goto } from '$app/navigation';
  import { sesion } from '#lib/stores/sesion.svelte.js';
  import { getPrestamos } from '#lib/api/prestamos.js';
  import { getPerfiles } from '#lib/api/perfiles.js';
  import { formatearFecha, formatearMonto } from '#lib/utils/formato.js';
  import { esSuperadmin } from '#lib/utils/roles.js';

  /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
  let prestamos = $state([]);
  /** @type {import('#lib/api/perfiles.js').Perfil[]} */
  let perfiles = $state([]);

  let cargando = $state(true);
  let error = $state('');
  let filtroAdmin = $state('todos');
  let filtroMes = $state('');

  let admins = $derived(
    perfiles.filter((perfil) => perfil.rol === 'admin' || perfil.rol === 'superadmin')
  );

  let filtrados = $derived(
    prestamos.filter((prestamo) => {
      if (filtroAdmin !== 'todos' && prestamo.registradoPorId !== filtroAdmin) return false;
      if (filtroMes && prestamo.fechaPrestamo.slice(0, 7) !== filtroMes) return false;
      return true;
    })
  );

  const NOMBRES_MES = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre'
  ];

  let mesesDisponibles = $derived.by(() => {
    /** @type {Set<string>} */
    const claves = new Set();
    for (const prestamo of prestamos) claves.add(prestamo.fechaPrestamo.slice(0, 7));

    return [...claves]
      .sort((a, b) => b.localeCompare(a))
      .map((clave) => {
        const [anio, mes] = clave.split('-');
        const nombre = NOMBRES_MES[Number(mes) - 1];
        return {
          valor: clave,
          etiqueta: nombre ? `${nombre} ${anio}` : clave
        };
      });
  });

  let activos = $derived(filtrados.filter((prestamo) => prestamo.fechaReal === null));
  let atrasados = $derived(filtrados.filter((prestamo) => prestamo.estado === 'atrasado'));
  let devueltos = $derived(filtrados.filter((prestamo) => prestamo.fechaReal !== null));

  let pendiente = $derived(activos.reduce((suma, prestamo) => suma + prestamo.total, 0));
  let cobrado = $derived(devueltos.reduce((suma, prestamo) => suma + prestamo.total, 0));
  let interes = $derived(activos.reduce((suma, prestamo) => suma + prestamo.interes, 0));

  let porAdmin = $derived.by(() => {
    /** @type {any[]} */
    const filas = admins.map((admin) => {
      const suyos = filtrados.filter((prestamo) => prestamo.registradoPorId === admin.id);
      const activosAdmin = suyos.filter((prestamo) => prestamo.fechaReal === null);
      const devueltosAdmin = suyos.filter((prestamo) => prestamo.fechaReal !== null);

      return {
        id: admin.id,
        nombre: admin.nombre,
        rol: admin.rol,
        total: suyos.length,
        activos: activosAdmin.length,
        atrasados: activosAdmin.filter((prestamo) => prestamo.estado === 'atrasado').length,
        devueltos: devueltosAdmin.length,
        pendiente: activosAdmin.reduce((suma, prestamo) => suma + prestamo.total, 0),
        cobrado: devueltosAdmin.reduce((suma, prestamo) => suma + prestamo.total, 0)
      };
    });

    const historicos = filtrados.filter((prestamo) => !prestamo.registradoPorId);
    if (historicos.length > 0) {
      const activosHistoricos = historicos.filter((prestamo) => prestamo.fechaReal === null);
      const devueltosHistoricos = historicos.filter((prestamo) => prestamo.fechaReal !== null);
      filas.push({
        id: 'sin-registrar',
        nombre: 'Sin registrar (histórico)',
        rol: '—',
        total: historicos.length,
        activos: activosHistoricos.length,
        atrasados: activosHistoricos.filter((prestamo) => prestamo.estado === 'atrasado').length,
        devueltos: devueltosHistoricos.length,
        pendiente: activosHistoricos.reduce((suma, prestamo) => suma + prestamo.total, 0),
        cobrado: devueltosHistoricos.reduce((suma, prestamo) => suma + prestamo.total, 0)
      });
    }

    return filas.sort((a, b) => b.total - a.total);
  });

  let maxTotal = $derived(Math.max(1, ...porAdmin.map((fila) => fila.total)));

  let recientes = $derived(filtrados.slice(0, 8));
  let devolucionesRecientes = $derived(
    [...devueltos]
      .sort((a, b) => (b.fechaReal ?? '').localeCompare(a.fechaReal ?? ''))
      .slice(0, 8)
  );

  let tendencias = $derived.by(() => {
    /** @type {Map<number, { id: number, titulo: string, autor: string, categoria: string | null, total: number }>} */
    const librosMap = new Map();
    /** @type {Map<string, number>} */
    const categoriasMap = new Map();

    for (const prestamo of filtrados) {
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

    const topLibros = [...librosMap.values()]
      .sort((a, b) => b.total - a.total || a.titulo.localeCompare(b.titulo))
      .slice(0, 5);

    const topCategorias = [...categoriasMap.entries()]
      .map(([nombre, total]) => ({ nombre, total }))
      .sort((a, b) => b.total - a.total || a.nombre.localeCompare(b.nombre))
      .slice(0, 5);

    return {
      libro: topLibros[0] ?? null,
      categoria: topCategorias[0] ?? null,
      topLibros,
      topCategorias
    };
  });

  /** @param {number} total */
  function ancho(total) {
    return `${Math.max(4, Math.round((total / maxTotal) * 100))}%`;
  }

  async function cargar() {
    cargando = true;
    error = '';
    try {
      const [lista, fichas] = await Promise.all([getPrestamos(), getPerfiles()]);
      prestamos = lista;
      perfiles = fichas;
    } catch (e) {
      error = 'No se pudieron cargar los reportes. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  }

  onMount(cargar);

  $effect(() => {
    if (sesion.cargando) return;
    if (sesion.perfil && !esSuperadmin(sesion.perfil.rol)) goto('/admin');
  });

  function limpiarFiltros() {
    filtroAdmin = 'todos';
    filtroMes = '';
  }

  function exportar() {
    const encabezado = [
      'Préstamo',
      'Cliente',
      'Email',
      'Libro',
      'Fecha préstamo',
      'Vence',
      'Devuelto',
      'Estado',
      'Registrado por',
      'Precio base',
      'Interés',
      'Total'
    ];

    const filas = filtrados.map((prestamo) => [
      prestamo.id,
      prestamo.usuarioNombre,
      prestamo.usuarioEmail ?? '',
      prestamo.libro?.titulo ?? '',
      prestamo.fechaPrestamo,
      prestamo.fechaPrevista,
      prestamo.fechaReal ?? '',
      prestamo.estado,
      prestamo.registradoPorNombre ?? 'Sin registrar',
      prestamo.precioBase,
      prestamo.interes,
      prestamo.total
    ]);

    const csv = [encabezado, ...filas]
      .map((fila) => fila.map((valor) => `"${String(valor).replaceAll('"', '""')}"`).join(';'))
      .join('\n');

    // BOM para que Excel respete los acentos
    const blob = new Blob([`\uFEFF${csv}`], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const enlace = document.createElement('a');
    enlace.href = url;
    enlace.download = `prestamos-${new Date().toISOString().slice(0, 10)}.csv`;
    enlace.click();
    URL.revokeObjectURL(url);
  }
</script>

<svelte:head>
  <title>Reportes · Superadmin · Biblioteca</title>
</svelte:head>

{#if esSuperadmin(sesion.perfil?.rol)}
  <section class="pagina contenedor">
    <a href="/admin" class="volver">← Volver a la administración</a>

    <div class="encabezado">
      <div>
        <h1 class="titulo-seccion">Reportes y actividad</h1>
        <p class="subtitulo-seccion">
          Préstamos registrados por cada administrador, montos y reporte exportable.
        </p>
      </div>

      <!--
      <button type="button" class="btn btn-primario" onclick={exportar} disabled={cargando}>
        Descargar CSV
      </button>-->
    </div>

    {#if error}
      <p class="estado error" role="alert">{error}</p>
    {:else if cargando}
      <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando reportes...</p>
    {:else}
      <div class="filtros card">
        <label class="campo">
          Administrador
          <select bind:value={filtroAdmin}>
            <option value="todos">Todos</option>
            {#each admins as admin (admin.id)}
              <option value={admin.id}>{admin.nombre} ({admin.rol})</option>
            {/each}
          </select>
        </label>

        <label class="campo">
          Mes de préstamo
          <select bind:value={filtroMes}>
            <option value="">Todos los meses</option>
            {#each mesesDisponibles as mes (mes.valor)}
              <option value={mes.valor}>{mes.etiqueta}</option>
            {/each}
          </select>
        </label>

        <button type="button" class="btn btn-secundario" onclick={limpiarFiltros}>
          Limpiar filtros
        </button>
      </div>

      <div class="kpis">
        <div class="card kpi">
          <span class="kpi-icono" aria-hidden="true">📋</span>
          <span class="kpi-valor">{filtrados.length}</span>
          <span class="kpi-etiqueta">Préstamos</span>
        </div>
        <div class="card kpi exito">
          <span class="kpi-icono" aria-hidden="true">📖</span>
          <span class="kpi-valor">{activos.length}</span>
          <span class="kpi-etiqueta">Activos</span>
        </div>
        <div class="card kpi error">
          <span class="kpi-icono" aria-hidden="true">⏰</span>
          <span class="kpi-valor">{atrasados.length}</span>
          <span class="kpi-etiqueta">Atrasados</span>
        </div>
        <div class="card kpi advertencia">
          <span class="kpi-icono" aria-hidden="true">💵</span>
          <span class="kpi-valor">{formatearMonto(pendiente)}</span>
          <span class="kpi-etiqueta">Por cobrar</span>
        </div>
        <div class="card kpi neutro">
          <span class="kpi-icono" aria-hidden="true">✅</span>
          <span class="kpi-valor">{formatearMonto(cobrado)}</span>
          <span class="kpi-etiqueta">Total devuelto</span>
        </div>
        <div class="card kpi advertencia">
          <span class="kpi-icono" aria-hidden="true">🧾</span>
          <span class="kpi-valor">{formatearMonto(interes)}</span>
          <span class="kpi-etiqueta">Interés acumulado</span>
        </div>
      </div>

      <section class="card seccion">
        <div class="seccion-cabecera">
          <h2>Libros y categorías más pedidos</h2>
          <span class="seccion-meta">{filtrados.length} préstamos en el período</span>
        </div>

        {#if filtrados.length === 0}
          <p class="vacio-mini">No hay préstamos en el período.</p>
        {:else}
          <div class="destacados">
            <article class="destacado">
              <span class="destacado-icono" aria-hidden="true">📚</span>
              <div class="destacado-cuerpo">
                <span class="destacado-etiqueta">Libro más pedido</span>
                <strong class="destacado-titulo">{tendencias.libro?.titulo ?? '—'}</strong>
                <span class="destacado-detalle">
                  {tendencias.libro?.autor ?? ''}
                  {#if tendencias.libro?.categoria}· {tendencias.libro.categoria}{/if}
                </span>
              </div>
              <span class="destacado-valor">
                {tendencias.libro?.total ?? 0}
                <small>{tendencias.libro?.total === 1 ? 'préstamo' : 'préstamos'}</small>
              </span>
            </article>

            <article class="destacado">
              <span class="destacado-icono" aria-hidden="true">🏷️</span>
              <div class="destacado-cuerpo">
                <span class="destacado-etiqueta">Categoría más pedida</span>
                <strong class="destacado-titulo">{tendencias.categoria?.nombre ?? '—'}</strong>
                <span class="destacado-detalle">La que más préstamos acumuló en el período</span>
              </div>
              <span class="destacado-valor">
                {tendencias.categoria?.total ?? 0}
                <small>{tendencias.categoria?.total === 1 ? 'préstamo' : 'préstamos'}</small>
              </span>
            </article>
          </div>

          <div class="grid-doble rankings">
            <div class="ranking">
              <h3>Top libros</h3>
              <ol class="lista-ranking">
                {#each tendencias.topLibros as libro, indice (libro.id)}
                  <li>
                    <span class="ranking-puesto">{indice + 1}</span>
                    <span class="ranking-nombre" title={libro.titulo}>{libro.titulo}</span>
                    <span class="ranking-valor">{libro.total}</span>
                  </li>
                {/each}
              </ol>
            </div>

            <div class="ranking">
              <h3>Top categorías</h3>
              <ol class="lista-ranking">
                {#each tendencias.topCategorias as categoria, indice (categoria.nombre)}
                  <li>
                    <span class="ranking-puesto">{indice + 1}</span>
                    <span class="ranking-nombre" title={categoria.nombre}>{categoria.nombre}</span>
                    <span class="ranking-valor">{categoria.total}</span>
                  </li>
                {/each}
              </ol>
            </div>
          </div>
        {/if}
      </section>

      <section class="card seccion">
        <div class="seccion-cabecera">
          <h2>Actividad por administrador</h2>
          <span class="seccion-meta">{filtrados.length} préstamos en el período</span>
        </div>

        {#if porAdmin.length === 0}
          <p class="vacio-mini">No hay administradores ni préstamos para mostrar.</p>
        {:else}
          <div class="tabla-contenedor tabla-cards">
            <table>
              <thead>
                <tr>
                  <th>Administrador</th>
                  <th>Rol</th>
                  <th>Préstamos</th>
                  <th>Activos</th>
                  <th>Atrasados</th>
                  <th>Devueltos</th>
                  <th>Por cobrar</th>
                  <th>Total devuelto</th>
                </tr>
              </thead>
              <tbody>
                {#each porAdmin as fila (fila.id)}
                  <tr>
                    <td class="nombre">{fila.nombre}</td>
                    <td data-label="Rol"><span class="rol">{fila.rol}</span></td>
                    <td class="num" data-label="Préstamos">{fila.total}</td>
                    <td class="num" data-label="Activos">{fila.activos}</td>
                    <td class="num" data-label="Atrasados">
                      {#if fila.atrasados > 0}
                        <span class="badge error">{fila.atrasados}</span>
                      {:else}
                        <span class="sin-dato">—</span>
                      {/if}
                    </td>
                    <td class="num" data-label="Devueltos">{fila.devueltos}</td>
                    <td class="monto" data-label="Por cobrar">{formatearMonto(fila.pendiente)}</td>
                    <td class="monto" data-label="Total devuelto">{formatearMonto(fila.cobrado)}</td>
                  </tr>
                {/each}
              </tbody>
            </table>
          </div>

          <div class="barras">
            {#each porAdmin as fila (fila.id)}
              <div class="fila-barra">
                <span class="barra-nombre">{fila.nombre}</span>
                <div class="barra-pista">
                  <span style={`width: ${ancho(fila.total)}`}></span>
                </div>
                <span class="barra-valor">{fila.total}</span>
              </div>
            {/each}
          </div>
        {/if}
      </section>

      <div class="grid-doble">
        <section class="card seccion">
          <div class="seccion-cabecera">
            <h2>Últimos préstamos registrados</h2>
          </div>

          {#if recientes.length === 0}
            <p class="vacio-mini">No hay préstamos en el período.</p>
          {:else}
            <ul class="lista-mini">
              {#each recientes as prestamo (prestamo.id)}
                <li>
                  <div class="item-info">
                    <span class="item-titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                    <span class="item-meta">
                      {prestamo.usuarioNombre} · {formatearFecha(prestamo.fechaPrestamo)} · por
                      {prestamo.registradoPorNombre ?? 'Sin registrar'}
                    </span>
                  </div>
                  <span class="monto">{formatearMonto(prestamo.total)}</span>
                </li>
              {/each}
            </ul>
          {/if}
        </section>

        <section class="card seccion">
          <div class="seccion-cabecera">
            <h2>Devoluciones recientes</h2>
          </div>

          {#if devolucionesRecientes.length === 0}
            <p class="vacio-mini">No hay devoluciones en el período.</p>
          {:else}
            <ul class="lista-mini">
              {#each devolucionesRecientes as prestamo (prestamo.id)}
                <li>
                  <div class="item-info">
                    <span class="item-titulo">{prestamo.libro?.titulo ?? 'Libro eliminado'}</span>
                    <span class="item-meta">
                      {prestamo.usuarioNombre} · devuelto el {formatearFecha(prestamo.fechaReal)}
                    </span>
                  </div>
                  <span class="monto" class:interes={prestamo.interes > 0}>
                    {formatearMonto(prestamo.total)}
                  </span>
                </li>
              {/each}
            </ul>
          {/if}
        </section>
      </div>
    {/if}
  </section>
{:else}
  <p class="estado">
    <span class="spinner" aria-hidden="true"></span>
    Verificando permisos...
  </p>
{/if}

<style>
  .pagina {
    max-width: 1150px;
    padding-top: 2.5rem;
  }

  .encabezado {
    display: flex;
    flex-wrap: wrap;
    align-items: flex-start;
    justify-content: space-between;
    gap: 1rem;
    margin: 1rem 0 1.5rem;
  }

  .encabezado p {
    margin-top: 0.35rem;
  }

  .filtros {
    display: flex;
    flex-wrap: wrap;
    align-items: flex-end;
    gap: 1rem;
    padding: 1rem;
    margin-bottom: 1.25rem;
  }

  .filtros .campo {
    flex: 1 1 200px;
    font-size: 0.875rem;
  }

  .kpis {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 0.75rem;
    margin-bottom: 1.25rem;
  }

  @media (min-width: 900px) {
    .kpis {
      grid-template-columns: repeat(6, minmax(0, 1fr));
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

  .kpi-icono {
    font-size: 1rem;
    line-height: 1;
  }

  .kpi-valor {
    font-family: var(--fuente-titulos);
    font-size: 1.3rem;
    font-weight: 700;
    line-height: 1.1;
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }

  .kpi-etiqueta {
    font-size: 0.7rem;
    font-weight: 600;
    letter-spacing: 0.05em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .seccion {
    padding: 1.15rem 1.25rem;
    margin-bottom: 1.25rem;
  }

  .seccion-cabecera {
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    justify-content: space-between;
    gap: 0.75rem;
    margin-bottom: 0.75rem;
  }

  .seccion-cabecera h2 {
    font-family: var(--fuente);
    font-size: 1rem;
    font-weight: 700;
    color: var(--color-titulos);
  }

  .seccion-meta {
    font-size: 0.8rem;
    color: var(--texto-tenue);
  }

  .destacados {
    display: grid;
    gap: 0.75rem;
    margin-bottom: 0.25rem;
  }

  @media (min-width: 720px) {
    .destacados {
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
  }

  .destacado {
    display: flex;
    align-items: center;
    gap: 0.85rem;
    padding: 0.9rem 1rem;
    border: 1px solid var(--borde);
    border-radius: var(--radio);
    background: var(--superficie-2);
  }

  .destacado-icono {
    flex: none;
    font-size: 1.5rem;
    line-height: 1;
  }

  .destacado-cuerpo {
    display: flex;
    flex: 1;
    flex-direction: column;
    gap: 0.1rem;
    min-width: 0;
  }

  .destacado-etiqueta {
    font-size: 0.7rem;
    font-weight: 700;
    letter-spacing: 0.05em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .destacado-titulo {
    overflow: hidden;
    font-family: var(--fuente-titulos);
    font-size: 1.05rem;
    color: var(--color-titulos);
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .destacado-detalle {
    overflow: hidden;
    font-size: 0.8rem;
    color: var(--texto-suave);
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .destacado-valor {
    flex: none;
    font-family: var(--fuente-titulos);
    font-size: 1.4rem;
    font-weight: 700;
    line-height: 1.05;
    color: var(--color-primario-texto);
    font-variant-numeric: tabular-nums;
    text-align: right;
  }

  .destacado-valor small {
    display: block;
    font-family: var(--fuente);
    font-size: 0.62rem;
    font-weight: 600;
    letter-spacing: 0.04em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .rankings {
    margin-top: 1rem;
    gap: 1.25rem;
  }

  .ranking h3 {
    margin-bottom: 0.4rem;
    font-family: var(--fuente);
    font-size: 0.75rem;
    font-weight: 700;
    letter-spacing: 0.05em;
    text-transform: uppercase;
    color: var(--texto-tenue);
  }

  .lista-ranking {
    display: flex;
    flex-direction: column;
    margin: 0;
    padding: 0;
    list-style: none;
  }

  .lista-ranking li {
    display: flex;
    align-items: center;
    gap: 0.55rem;
    padding: 0.4rem 0;
    border-bottom: 1px solid var(--borde);
    font-size: 0.875rem;
  }

  .lista-ranking li:last-child {
    border-bottom: none;
  }

  .ranking-puesto {
    display: grid;
    place-items: center;
    flex: none;
    width: 1.35rem;
    height: 1.35rem;
    border-radius: 50%;
    background: var(--color-primario-suave);
    color: var(--color-primario-texto);
    font-size: 0.72rem;
    font-weight: 700;
  }

  .ranking-nombre {
    flex: 1;
    min-width: 0;
    overflow: hidden;
    color: var(--texto-cuerpo);
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .ranking-valor {
    flex: none;
    font-weight: 700;
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }

  .tabla-contenedor {
    overflow-x: auto;
  }

  table {
    width: 100%;
    border-collapse: collapse;
    font-size: 0.9rem;
  }

  th,
  td {
    padding: 0.65rem 0.75rem;
    text-align: left;
    border-bottom: 1px solid var(--borde);
    vertical-align: middle;
  }

  thead th {
    background: var(--superficie-2);
    color: var(--texto-tenue);
    font-size: 0.72rem;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.05em;
    white-space: nowrap;
  }

  tbody tr:last-child td {
    border-bottom: none;
  }

  .nombre {
    font-weight: 600;
    color: var(--color-titulos);
    white-space: nowrap;
  }

  .rol {
    display: inline-block;
    padding: 1px 0.5rem;
    border-radius: var(--radio-pill);
    background: var(--color-primario-suave);
    color: var(--color-primario-texto);
    font-size: 0.72rem;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 0.04em;
  }

  .num {
    font-variant-numeric: tabular-nums;
    font-weight: 600;
    color: var(--texto-suave);
    white-space: nowrap;
  }

  .monto {
    font-variant-numeric: tabular-nums;
    color: var(--texto-suave);
    white-space: nowrap;
  }

  .monto.interes {
    color: var(--color-error-texto);
    font-weight: 600;
  }

  .badge.error {
    display: inline-block;
    min-width: 1.5rem;
    padding: 1px 0.4rem;
    border: 1px solid var(--color-error-borde);
    border-radius: var(--radio-pill);
    background: var(--color-error-suave);
    color: var(--color-error-texto);
    font-size: 0.78rem;
    font-weight: 700;
    text-align: center;
  }

  .sin-dato {
    color: var(--texto-tenue);
  }

  .barras {
    display: flex;
    flex-direction: column;
    gap: 0.5rem;
    margin-top: 1.25rem;
    padding-top: 1rem;
    border-top: 1px solid var(--borde);
  }

  .fila-barra {
    display: grid;
    grid-template-columns: minmax(120px, 220px) 1fr auto;
    align-items: center;
    gap: 0.75rem;
  }

  .barra-nombre {
    font-size: 0.82rem;
    color: var(--texto-suave);
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .barra-pista {
    height: 10px;
    border-radius: var(--radio-pill);
    background: var(--superficie-2);
    overflow: hidden;
  }

  .barra-pista span {
    display: block;
    height: 100%;
    border-radius: var(--radio-pill);
    background: linear-gradient(90deg, var(--color-primario), var(--color-exito));
  }

  .barra-valor {
    font-size: 0.82rem;
    font-weight: 700;
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }

  .grid-doble {
    display: grid;
    gap: 1rem;
  }

  @media (min-width: 880px) {
    .grid-doble {
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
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

  .vacio-mini {
    margin: 0;
    padding: 0.35rem 0;
    font-size: 0.875rem;
    color: var(--texto-suave);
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
