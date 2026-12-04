<script>
  import { onMount } from 'svelte';
  import { page } from '$app/state';
  import { getPerfil, actualizarAdmin } from '#lib/api/perfiles.js';
  import AdminForm from '#lib/components/administradores/AdminForm.svelte';

  const id = page.params.id ?? '';

  /** @type {import('#lib/api/perfiles.js').Perfil | null} */
  let admin = $state(/** @type {import('#lib/api/perfiles.js').Perfil | null} */ (null));
  let cargando = $state(true);
  let errorCarga = $state('');
  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  let claveForm = $state(0);

  let inicial = $derived(admin ? { nombre: admin.nombre, email: admin.email ?? '' } : {});

  onMount(async () => {
    try {
      const perfil = await getPerfil(id);
      if (!perfil) {
        errorCarga = 'No encontramos ese administrador.';
        return;
      }
      if (perfil.rol !== 'admin') {
        errorCarga = 'Ese perfil no es una cuenta de administrador editable.';
        return;
      }
      admin = perfil;
    } catch (e) {
      errorCarga =
        'No se pudo cargar el administrador. ' + (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  });

  /** @param {{ nombre: string, email: string, password: string }} datos */
  async function guardar(datos) {
    mensaje = null;
    const { perfil, error } = await actualizarAdmin(
      id,
      datos.nombre,
      datos.email,
      datos.password
    );

    if (error) {
      mensaje = { tipo: 'error', texto: error };
      return;
    }

    if (perfil) admin = perfil;
    mensaje = {
      tipo: 'ok',
      texto: datos.password
        ? 'Cambios guardados, incluida la nueva contraseña.'
        : 'Cambios guardados.'
    };
    claveForm++;
  }
</script>

<svelte:head>
  <title>Editar administrador · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina">
  <a href="/admin/administradores" class="volver">← Volver a administradores</a>

  <div class="cabecera">
    <h1 class="titulo-seccion">Editar administrador</h1>
    <p class="subtitulo-seccion">
      {admin ? admin.nombre : 'Modificá los datos de acceso del administrador.'}
    </p>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
    </p>
  {/if}

  {#if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando administrador...</p>
  {:else if errorCarga}
    <p class="estado error" role="alert">{errorCarga}</p>
  {:else if admin}
    <div class="card formulario">
      {#key claveForm}
        <AdminForm {inicial} esEdicion textoBoton="Guardar cambios" onGuardar={guardar} />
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
