<script>
  import { hoyISO, sumarDias } from '#lib/utils/fechas.js';
  import { PRECIO_PRESTAMO, INTERES_POR_DIA } from '#lib/utils/costos.js';
  import { formatearMonto } from '#lib/utils/formato.js';

  /**
   * @type {{
   *   inicial?: { usuarioId?: string, libroId?: number, fechaPrestamo?: string, fechaPrevista?: string },
   *   clientes?: any[],
   *   libros?: any[],
   *   libroActualId?: number | null,
   *   textoBoton?: string,
   *   onGuardar?: (datos: { usuarioId: string, libroId: number, fechaPrestamo: string, fechaPrevista: string }) => Promise<void>
   * }}
   */
  let {
    inicial = {},
    clientes = [],
    libros = [],
    libroActualId = null, // al editar, permite conservar el libro aunque el stock esté en 0
    textoBoton = 'Registrar préstamo',
    onGuardar = async () => {}
  } = $props();

  const hoy = hoyISO();

  // el formulario solo toma los valores iniciales una vez, a propósito
  // svelte-ignore state_referenced_locally
  let campos = $state({
    usuarioId: inicial.usuarioId ?? '',
    libroId: inicial.libroId ?? '',
    fechaPrestamo: inicial.fechaPrestamo ?? hoy,
    fechaPrevista: inicial.fechaPrevista ?? sumarDias(hoy, 7)
  });

  /** @type {Record<string, string>} */
  let errores = $state({});
  let enviando = $state(false);

  function validar() {
    /** @type {Record<string, string>} */
    const e = {};

    if (!campos.usuarioId) e.usuarioId = 'Elegí el cliente que recibe el préstamo';
    if (!campos.libroId) e.libroId = 'Elegí el libro';

    const libro = libros.find((l) => l.id === Number(campos.libroId));
    if (libro && libro.id !== libroActualId && libro.ejemplares <= 0) {
      e.libroId = 'Ese libro no tiene ejemplares disponibles';
    }

    if (!campos.fechaPrestamo) {
      e.fechaPrestamo = 'Ingresá la fecha del préstamo';
    }
    if (!campos.fechaPrevista) {
      e.fechaPrevista = 'Ingresá la fecha prevista de devolución';
    } else if (campos.fechaPrestamo && campos.fechaPrevista < campos.fechaPrestamo) {
      e.fechaPrevista = 'La devolución no puede ser anterior al préstamo';
    }

    errores = e;
    return Object.keys(e).length === 0;
  }

  /** Si cambia la fecha del préstamo, mantenemos una semana de plazo. */
  function ajustarPrevista() {
    if (!campos.fechaPrestamo) return;
    if (!campos.fechaPrevista || campos.fechaPrevista < campos.fechaPrestamo) {
      campos.fechaPrevista = sumarDias(campos.fechaPrestamo, 7);
    }
  }

  /** @param {SubmitEvent} evento */
  async function enviar(evento) {
    evento.preventDefault();
    if (!validar()) return;

    enviando = true;
    try {
      await onGuardar({
        usuarioId: campos.usuarioId,
        libroId: Number(campos.libroId),
        fechaPrestamo: campos.fechaPrestamo,
        fechaPrevista: campos.fechaPrevista
      });
    } finally {
      enviando = false;
    }
  }
</script>

<form onsubmit={enviar} novalidate>
  <label class="campo">
    Cliente
    <select bind:value={campos.usuarioId} aria-invalid={!!errores.usuarioId}>
      <option value="">Elegí un cliente...</option>
      {#each clientes as cliente (cliente.id)}
        <option value={cliente.id}>
          {cliente.nombre}{cliente.email ? ` · ${cliente.email}` : ''}
        </option>
      {/each}
    </select>
    {#if errores.usuarioId}<span class="campo-error">{errores.usuarioId}</span>{/if}
  </label>

  <label class="campo">
    Libro
    <select bind:value={campos.libroId} aria-invalid={!!errores.libroId}>
      <option value="">Elegí un libro...</option>
      {#each libros as libro (libro.id)}
        <option
          value={libro.id}
          disabled={libro.ejemplares <= 0 && libro.id !== libroActualId}
        >
          {libro.titulo} — {libro.autor} ({libro.ejemplares} disp.)
        </option>
      {/each}
    </select>
    {#if errores.libroId}<span class="campo-error">{errores.libroId}</span>{/if}
  </label>

  <div class="fila">
    <label class="campo">
      Fecha del préstamo
      <input
        type="date"
        bind:value={campos.fechaPrestamo}
        onchange={ajustarPrevista}
        aria-invalid={!!errores.fechaPrestamo}
      />
      {#if errores.fechaPrestamo}<span class="campo-error">{errores.fechaPrestamo}</span>{/if}
    </label>

    <label class="campo">
      Devolución prevista
      <input
        type="date"
        bind:value={campos.fechaPrevista}
        min={campos.fechaPrestamo}
        aria-invalid={!!errores.fechaPrevista}
      />
      {#if errores.fechaPrevista}<span class="campo-error">{errores.fechaPrevista}</span>{/if}
    </label>
  </div>

  <p class="costos">
    <span>Precio del préstamo: <strong>{formatearMonto(PRECIO_PRESTAMO)}</strong></span>
    <span>
      Interés por atraso: <strong>{formatearMonto(INTERES_POR_DIA)}</strong> por día
    </span>
  </p>

  <button class="btn btn-primario btn-block" type="submit" disabled={enviando}>
    {#if enviando}<span class="spinner" aria-hidden="true"></span>{/if}
    {enviando ? 'Guardando...' : textoBoton}
  </button>
</form>

<style>
  form {
    display: flex;
    flex-direction: column;
    gap: 1.1rem;
  }

  .campo {
    font-size: 0.875rem;
  }

  .fila {
    display: grid;
    gap: 1rem;
  }

  @media (min-width: 600px) {
    .fila {
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
  }

  .campo-error {
    color: var(--color-error-texto);
    font-size: 0.875rem;
    font-weight: 500;
    margin: 0;
  }

  .costos {
    display: flex;
    flex-wrap: wrap;
    gap: 0.35rem 1.25rem;
    margin: 0;
    padding: 0.75rem 0.9rem;
    border: 1px solid var(--borde);
    border-radius: var(--radio-sm);
    background: var(--superficie-2);
    font-size: 0.875rem;
    color: var(--texto-suave);
  }

  .costos strong {
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
  }
</style>
