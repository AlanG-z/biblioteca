<script>
  const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

  /**
   * @type {{
   *   inicial?: { nombre?: string, email?: string },
   *   esEdicion?: boolean,
   *   textoBoton?: string,
   *   onGuardar?: (datos: { nombre: string, email: string, password: string }) => Promise<void>
   * }}
   */
  let {
    inicial = {},
    esEdicion = false,
    textoBoton = 'Guardar administrador',
    onGuardar = async () => {}
  } = $props();

  // el formulario solo toma los valores iniciales una vez, a propósito
  // svelte-ignore state_referenced_locally
  let campos = $state({
    nombre: inicial.nombre ?? '',
    email: inicial.email ?? '',
    password: ''
  });

  /** @type {Record<string, string>} */
  let errores = $state({});
  let enviando = $state(false);

  function validar() {
    /** @type {Record<string, string>} */
    const e = {};

    const nombre = campos.nombre.trim();
    if (nombre.length < 2) e.nombre = 'Ingresá el nombre (mínimo 2 caracteres)';
    else if (nombre.length > 80) e.nombre = 'El nombre no puede superar los 80 caracteres';

    if (!EMAIL_RE.test(campos.email.trim())) e.email = 'Ingresá un email válido';

    const password = campos.password;
    if (!esEdicion) {
      if (password.length < 6) e.password = 'La contraseña debe tener al menos 6 caracteres';
    } else if (password.length > 0 && password.length < 6) {
      e.password = 'La contraseña debe tener al menos 6 caracteres';
    }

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
        email: campos.email.trim(),
        password: campos.password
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
      placeholder="Nombre del administrador"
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
      placeholder="admin@biblioteca.com"
      aria-invalid={!!errores.email}
    />
    {#if errores.email}<span class="campo-error">{errores.email}</span>{/if}
  </label>

  <label class="campo">
    Contraseña
    <input
      type="password"
      bind:value={campos.password}
      minlength="6"
      maxlength="72"
      required={!esEdicion}
      autocomplete="new-password"
      placeholder={esEdicion ? 'Dejá en blanco para no cambiarla' : 'Mínimo 6 caracteres'}
      aria-invalid={!!errores.password}
    />
    {#if errores.password}<span class="campo-error">{errores.password}</span>{/if}
  </label>

  <p class="ayuda">
    {#if esEdicion}
      La cuenta se usa para iniciar sesión en el panel. Si no cambiás la contraseña, la actual sigue
      funcionando.
    {:else}
      Al crear el administrador se genera una cuenta de acceso (email y contraseña) con la que podrá
      ingresar al panel.
    {/if}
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
