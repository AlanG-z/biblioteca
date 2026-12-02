<script>
  const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

  /**
   * @type {{
   *   inicial?: { nombre?: string, email?: string },
   *   textoBoton?: string,
   *   onGuardar?: (datos: { nombre: string, email: string }) => Promise<void>
   * }}
   */
  let {
    inicial = {},
    textoBoton = 'Guardar cliente',
    onGuardar = async () => {}
  } = $props();

  // el formulario solo toma los valores iniciales una vez, a propósito
  // svelte-ignore state_referenced_locally
  let campos = $state({
    nombre: inicial.nombre ?? '',
    email: inicial.email ?? ''
  });

  /** @type {Record<string, string>} */
  let errores = $state({});
  let enviando = $state(false);

  function validar() {
    /** @type {Record<string, string>} */
    const e = {};

    const nombre = campos.nombre.trim();
    if (nombre.length < 2) e.nombre = 'Ingresá el nombre del cliente (mínimo 2 caracteres)';
    else if (nombre.length > 80) e.nombre = 'El nombre no puede superar los 80 caracteres';

    if (!EMAIL_RE.test(campos.email.trim())) e.email = 'Ingresá un email válido';

    errores = e;
    return Object.keys(e).length === 0;
  }

  /** @param {SubmitEvent} evento */
  async function enviar(evento) {
    evento.preventDefault();
    if (!validar()) return;

    enviando = true;
    try {
      await onGuardar({
        nombre: campos.nombre.trim(),
        email: campos.email.trim()
      });
    } finally {
      enviando = false;
    }
  }
</script>

<form onsubmit={enviar} novalidate>
  <label class="campo">
    Nombre y apellido
    <input
      type="text"
      bind:value={campos.nombre}
      maxlength="80"
      required
      autocomplete="name"
      placeholder="Nombre del cliente"
      aria-invalid={!!errores.nombre}
    />
    {#if errores.nombre}<span class="campo-error">{errores.nombre}</span>{/if}
  </label>

  <label class="campo">
    Email
    <input
      type="email"
      bind:value={campos.email}
      maxlength="254"
      required
      autocomplete="email"
      placeholder="cliente@email.com"
      aria-invalid={!!errores.email}
    />
    {#if errores.email}<span class="campo-error">{errores.email}</span>{/if}
  </label>

  <p class="ayuda">
    La ficha se usa para registrar préstamos a nombre del cliente. No crea una cuenta ni permite
    iniciar sesión.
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

  .campo-error {
    color: var(--color-error-texto);
    font-size: 0.875rem;
    font-weight: 500;
    margin: 0;
  }

  .ayuda {
    margin: 0;
    padding: 0.75rem 0.9rem;
    border: 1px solid var(--borde);
    border-radius: var(--radio-sm);
    background: var(--superficie-2);
    color: var(--texto-suave);
    font-size: 0.875rem;
    line-height: 1.55;
  }
</style>
