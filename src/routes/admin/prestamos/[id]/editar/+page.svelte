<script>
  import { onMount } from 'svelte';
  import { page } from '$app/state';
  import { getPrestamo, editarPrestamo } from '#lib/api/prestamos.js';
  import { getClientes } from '#lib/api/perfiles.js';
  import { getLibros } from '#lib/api/libros.js';
  import { formatearFecha } from '#lib/utils/formato.js';
  import PrestamoForm from '#lib/components/prestamos/PrestamoForm.svelte';

  const id = Number(page.params.id);

  /** @type {import('#lib/api/prestamos.js').Prestamo | null} */
  let prestamo = $state(/** @type {import('#lib/api/prestamos.js').Prestamo | null} */ (null));
  /** @type {import('#lib/api/perfiles.js').Perfil[]} */
  let clientes = $state([]);
  /** @type {any[]} */
  let libros = $state([]);

  let cargando = $state(true);
  let errorCarga = $state('');
  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  let claveForm = $state(0);

  let inicial = $derived(
    prestamo
      ? {
          usuarioId: prestamo.usuarioId,
          libroId: prestamo.libro?.id,
          fechaPrestamo: prestamo.fechaPrestamo,
          fechaPrevista: prestamo.fechaPrevista
        }
      : {}
  );

  onMount(async () => {
    if (!Number.isInteger(id)) {
      errorCarga = 'Préstamo no encontrado.';
      cargando = false;
      return;
    }

    try {
      const [datos, fichas, catalogo] = await Promise.all([
        getPrestamo(id),
        getClientes(),
        getLibros()
      ]);

      if (!datos) {
        errorCarga = 'Préstamo no encontrado.';
        return;
      }

      prestamo = datos;
      clientes = fichas;
      libros = catalogo;
    } catch (e) {
      errorCarga =
        'No se pudo cargar el préstamo. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  });

  /** @param {{ usuarioId: string, libroId: number, fechaPrestamo: string, fechaPrevista: string }} datos */
  async function guardar(datos) {
    mensaje = null;
    const { error } = await editarPrestamo({ id, ...datos });

    if (error) {
      mensaje = { tipo: 'error', texto: error };
      return;
    }

    mensaje = { tipo: 'ok', texto: 'Cambios guardados.' };

    try {
      const [actualizado, catalogo] = await Promise.all([getPrestamo(id), getLibros()]);
      prestamo = actualizado;
      libros = catalogo;
      claveForm++;
    } catch {
      // si falla la recarga, los cambios igual se guardaron
    }
  }
</script>

<svelte:head>
  <title>Editar préstamo · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina">
  <a href="/admin/prestamos" class="volver">← Volver a los préstamos</a>

  <div class="cabecera">
    <h1 class="titulo-seccion">Editar préstamo</h1>
    <p class="subtitulo-seccion">
      {prestamo
        ? `Préstamo #${prestamo.id} · ${prestamo.usuarioNombre}`
        : 'Modificá el cliente, el libro o las fechas.'}
    </p>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
    </p>
  {/if}

  {#if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando préstamo...</p>
  {:else if errorCarga}
    <p class="estado error" role="alert">{errorCarga}</p>
  {:else if prestamo && prestamo.fechaReal}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">✅</span>
      <p>
        Este préstamo ya fue devuelto el {formatearFecha(prestamo.fechaReal)} y no se puede editar.
      </p>
      <a class="btn btn-secundario" href="/admin/prestamos">Volver a los préstamos</a>
    </div>
  {:else if prestamo}
    <div class="card formulario">
      {#key claveForm}
        <PrestamoForm
          {inicial}
          {clientes}
          {libros}
          libroActualId={prestamo.libro?.id ?? null}
          textoBoton="Guardar cambios"
          onGuardar={guardar}
        />
      {/key}
    </div>
  {/if}
</section>

<style>
  .pagina {
    max-width: 680px;
    margin: 0 auto;
    padding-top: 2rem;
  }

  .volver {
    display: inline-block;
    margin-bottom: 1rem;
  }

  .cabecera {
    margin-bottom: 1.25rem;
  }

  .cabecera p {
    margin-top: 0.35rem;
    color: var(--texto-suave);
  }

  .mensaje {
    margin-bottom: 1.25rem;
  }

  .formulario {
    padding: 1.75rem;
    box-shadow: var(--sombra);
  }

  .estado .spinner {
    margin-right: 0.4rem;
    vertical-align: -0.15em;
  }
</style>
