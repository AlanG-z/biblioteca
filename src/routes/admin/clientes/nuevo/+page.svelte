<script>
  import { crearCliente } from '#lib/api/perfiles.js';
  import ClienteForm from '#lib/components/clientes/ClienteForm.svelte';

  /** @type {{ tipo: 'ok' | 'error', texto: string, id?: string } | null} */
  let mensaje = $state(null);
  let claveForm = $state(0);

  /** @param {{ nombre: string, email: string }} datos */
  async function guardar(datos) {
    mensaje = null;
    const { perfil, error } = await crearCliente(datos.nombre, datos.email);

    if (error) {
      mensaje = { tipo: 'error', texto: error };
      return;
    }

    mensaje = {
      tipo: 'ok',
      texto: `Se creó la ficha de ${perfil?.nombre ?? 'el cliente'}.`,
      id: perfil?.id
    };
    claveForm++;
  }
</script>

<svelte:head>
  <title>Nuevo cliente · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina">
  <a href="/admin/clientes" class="volver">← Volver a los clientes</a>

  <div class="cabecera">
    <h1 class="titulo-seccion">Nuevo cliente</h1>
    <p class="subtitulo-seccion">
      Cargá la ficha del lector. Después vas a poder registrarle préstamos.
    </p>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
      {#if mensaje.id}
        <a href={`/admin/clientes/${mensaje.id}`}>Ver dashboard</a>
        <a href="/admin/prestamos/nuevo">Registrar préstamo</a>
      {/if}
    </p>
  {/if}

  <div class="card formulario">
    {#key claveForm}
      <ClienteForm textoBoton="Crear cliente" onGuardar={guardar} />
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
