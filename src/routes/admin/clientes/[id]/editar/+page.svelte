<script>
  import { onMount } from 'svelte';
  import { page } from '$app/state';
  import { getPerfil, actualizarCliente } from '#lib/api/perfiles.js';
  import ClienteForm from '#lib/components/clientes/ClienteForm.svelte';

  const id = page.params.id ?? '';

  /** @type {import('#lib/api/perfiles.js').Perfil | null} */
  let cliente = $state(/** @type {import('#lib/api/perfiles.js').Perfil | null} */ (null));
  let cargando = $state(true);
  let errorCarga = $state('');
  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  let claveForm = $state(0);

  let inicial = $derived(
    cliente ? { nombre: cliente.nombre, email: cliente.email ?? '' } : {}
  );

  onMount(async () => {
    try {
      const perfil = await getPerfil(id);
      if (!perfil) {
        errorCarga = 'No encontramos ese cliente.';
        return;
      }
      if (perfil.rol !== 'cliente') {
        errorCarga = 'Ese perfil no es una ficha de cliente.';
        return;
      }
      cliente = perfil;
    } catch (e) {
      errorCarga =
        'No se pudo cargar el cliente. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  });

  /** @param {{ nombre: string, email: string }} datos */
  async function guardar(datos) {
    mensaje = null;
    const { perfil, error } = await actualizarCliente(id, datos.nombre, datos.email);

    if (error) {
      mensaje = { tipo: 'error', texto: error };
      return;
    }

    if (perfil) cliente = perfil;
    mensaje = { tipo: 'ok', texto: 'Cambios guardados.' };
    claveForm++;
  }
</script>

<svelte:head>
  <title>Editar cliente · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina">
  <a href={cliente ? `/admin/clientes/${cliente.id}` : '/admin/clientes'} class="volver">
    ← Volver al cliente
  </a>

  <div class="cabecera">
    <h1 class="titulo-seccion">Editar cliente</h1>
    <p class="subtitulo-seccion">
      {cliente ? cliente.nombre : 'Modificá los datos de la ficha.'}
    </p>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
    </p>
  {/if}

  {#if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando cliente...</p>
  {:else if errorCarga}
    <p class="estado error" role="alert">{errorCarga}</p>
  {:else if cliente}
    <div class="card formulario">
      {#key claveForm}
        <ClienteForm {inicial} textoBoton="Guardar cambios" onGuardar={guardar} />
      {/key}
    </div>
  {/if}
</section>

<style>
  .pagina {
    max-width: 620px;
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
