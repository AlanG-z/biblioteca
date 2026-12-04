<script>
  import { onMount } from 'svelte';
  import { page } from '$app/state';
  import { getClientes } from '#lib/api/perfiles.js';
  import { getLibros } from '#lib/api/libros.js';
  import { getPrestamosDeUsuario, crearPrestamo } from '#lib/api/prestamos.js';
  import { confirmar } from '#lib/stores/confirmacion.svelte.js';
  import PrestamoForm from '#lib/components/prestamos/PrestamoForm.svelte';

  /** @type {import('#lib/api/perfiles.js').Perfil[]} */
  let clientes = $state([]);
  /** @type {any[]} */
  let libros = $state([]);

  let cargando = $state(true);
  let errorCarga = $state('');
  /** @type {{ tipo: 'ok' | 'aviso' | 'error', texto: string, enlaces?: { href: string, texto: string }[] } | null} */
  let mensaje = $state(null);

  let claveForm = $state(0);
  let clientePrevio = $state('');

  onMount(async () => {
    try {
      const [fichas, catalogo] = await Promise.all([getClientes(), getLibros()]);
      clientes = fichas;
      libros = catalogo;

      const solicitado = page.url.searchParams.get('cliente');
      if (solicitado && clientes.some((cliente) => cliente.id === solicitado)) {
        clientePrevio = solicitado;
      }
    } catch (e) {
      errorCarga =
        'No se pudieron cargar los clientes o los libros. ' +
        (e instanceof Error ? e.message : String(e));
    } finally {
      cargando = false;
    }
  });

  /** @param {{ usuarioId: string, libroId: number, fechaPrestamo: string, fechaPrevista: string }} datos */
  async function guardar(datos) {
    mensaje = null;

    // Verificar si el cliente ya tiene algún préstamo sin devolver.
    /** @type {import('#lib/api/prestamos.js').Prestamo[]} */
    let sinDevolver = [];

    try {
      const prestamosUsuario = await getPrestamosDeUsuario(datos.usuarioId);
      sinDevolver = prestamosUsuario.filter((p) => p.fechaReal === null);
    } catch (e) {
      mensaje = {
        tipo: 'error',
        texto:
          'No se pudo verificar si el cliente tiene préstamos pendientes. ' +
          (e instanceof Error ? e.message : String(e))
      };
      return;
    }

    if (sinDevolver.length > 0) {
      const nombre = clientes.find((c) => c.id === datos.usuarioId)?.nombre ?? 'este cliente';

      const continuar = await confirmar({
        titulo: 'El cliente tiene préstamos pendientes',
        mensaje:
          `${nombre} tiene ` +
          (sinDevolver.length === 1
            ? 'un préstamo sin devolver'
            : `${sinDevolver.length} préstamos sin devolver`) +
          '. Podés registrar el nuevo préstamo igual, o esperar a que devuelva antes de prestarle otro ejemplar.',
        textoOk: 'Modificar fecha y prestar',
        textoCancelar: 'No prestar hasta devolver',
        peligro: true,
        icono: '⚠'
      });

      if (!continuar) {
        mensaje = {
          tipo: 'aviso',
          texto: `No se registró el préstamo. ${nombre} tiene que devolver ${
            sinDevolver.length === 1 ? 'el préstamo pendiente' : 'los préstamos pendientes'
          } antes de llevarse otro ejemplar.`,
          enlaces: [{ href: '/admin/prestamos', texto: 'Ver préstamos' }]
        };
        return;
      }
    }

    const { error } = await crearPrestamo(datos);

    if (error) {
      mensaje = { tipo: 'error', texto: error };
      return;
    }

    const cliente = clientes.find((c) => c.id === datos.usuarioId);
    const libro = libros.find((l) => l.id === datos.libroId);

    mensaje = {
      tipo: 'ok',
      texto: `Se registró el préstamo de "${libro?.titulo ?? 'el libro'}" a ${
        cliente?.nombre ?? 'el cliente'
      }.`,
      enlaces: [
        { href: '/admin/prestamos', texto: 'Ver préstamos' },
        ...(cliente ? [{ href: `/admin/clientes/${cliente.id}`, texto: 'Ver ficha del cliente' }] : [])
      ]
    };

    // dejamos elegido al mismo cliente para cargar varios préstamos seguidos
    clientePrevio = datos.usuarioId;
    claveForm++;

    try {
      libros = await getLibros(); // stock actualizado
    } catch {
      // si falla, el formulario igual quedó limpio
    }
  }
</script>

<svelte:head>
  <title>Nuevo préstamo · Admin · Biblioteca</title>
</svelte:head>

<section class="pagina">
  <a href="/admin/prestamos" class="volver">← Volver a los préstamos</a>

  <div class="cabecera">
    <h1 class="titulo-seccion">Registrar préstamo</h1>
    <p class="subtitulo-seccion">
      Elegí el cliente y el libro. El plazo por defecto es de 7 días.
    </p>
  </div>

  {#if mensaje}
    <p class="mensaje {mensaje.tipo}" role={mensaje.tipo === 'error' ? 'alert' : 'status'}>
      {mensaje.texto}
      {#if mensaje.enlaces}
        {#each mensaje.enlaces as enlace (enlace.href)}
          <a href={enlace.href}>{enlace.texto}</a>
        {/each}
      {/if}
    </p>
  {/if}

  {#if cargando}
    <p class="estado"><span class="spinner" aria-hidden="true"></span> Cargando datos...</p>
  {:else if errorCarga}
    <p class="estado error" role="alert">{errorCarga}</p>
  {:else if clientes.length === 0}
    <div class="estado-vacio">
      <span class="vacio-icono" aria-hidden="true">👤</span>
      <p>Primero cargá una ficha de cliente para poder registrarle un préstamo.</p>
      <a class="btn btn-acento" href="/admin/clientes/nuevo">Crear cliente</a>
    </div>
  {:else}
    {#if libros.length === 0}
      <p class="mensaje aviso" role="alert">
        No hay libros cargados en el catálogo.
        <a href="/admin/libros/nuevo">Agregá un libro</a> para poder prestarlo.
      </p>
    {/if}

    <div class="card formulario">
      {#key claveForm}
        <PrestamoForm
          inicial={{ usuarioId: clientePrevio }}
          {clientes}
          {libros}
          textoBoton="Registrar préstamo"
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

  .estado .spinner {
    margin-right: 0.4rem;
    vertical-align: -0.15em;
  }
</style>
