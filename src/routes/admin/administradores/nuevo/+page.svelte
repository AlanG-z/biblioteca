<script>
  import { crearAdmin } from '#lib/api/perfiles.js';
  import AdminForm from '#lib/components/administradores/AdminForm.svelte';

  /** @type {{ tipo: 'ok' | 'error', texto: string } | null} */
  let mensaje = $state(null);
  let claveForm = $state(0);

  /** @param {{ nombre: string, email: string, password: string }} datos */
  async function guardar(datos) {
    mensaje = null;
    const { perfil, error } = await crearAdmin(datos.nombre, datos.email, datos.password);

    if (error) {
      mensaje = { tipo: 'error', texto: error };
      return;
    }

    mensaje = {
      tipo: 'ok',
      texto: `Se creó la cuenta de administrador de ${perfil?.nombre ?? 'la persona'}. Ya puede ingresar con su email y contraseña.`
    };
    claveForm++;
  }
</script>

<svelte:head>
  <title>Nuevo administrador · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina">
  <a href="/admin/administradores" class="volver">← Volver a administradores</a>

  <div class="cabecera">
    <h1 class="titulo-seccion">Nuevo administrador</h1>
    <p class="subtitulo-seccion">
      Cargá los datos de acceso. La persona podrá ingresar al panel con el email y la contraseña que
      definas.
    </p>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
      {#if mensaje.tipo === 'ok'}
        <a href="/admin/administradores">Ver administradores</a>
      {/if}
    </p>
  {/if}

  <div class="card formulario">
    {#key claveForm}
      <AdminForm textoBoton="Crear administrador" onGuardar={guardar} />
    {/key}
  </div>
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
  }

  .mensaje {
    margin-bottom: 1.25rem;
  }

  .mensaje a {
    margin-left: 0.75rem;
  }

  .formulario {
    padding: 1.75rem;
    box-shadow: var(--sombra);
  }
</style>
