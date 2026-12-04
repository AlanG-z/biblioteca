<script>
  import EstadoBadge from './EstadoBadge.svelte';
  import { formatearFecha, formatearMonto } from '#lib/utils/formato.js';
  import { INTERES_POR_DIA } from '#lib/utils/costos.js';

  /** @type {{ prestamo: import('#lib/api/prestamos.js').Prestamo, vista?: 'cliente' | 'admin' }} */
  let { prestamo, vista = 'cliente' } = $props();

  let detalle = $derived.by(() => {
    if (prestamo.estado === 'devuelto') {
      const base = `Devuelto el ${formatearFecha(prestamo.fechaReal)}`;
      return prestamo.diasAtraso > 0
        ? `${base} con ${prestamo.diasAtraso} ${prestamo.diasAtraso === 1 ? 'día' : 'días'} de atraso.`
        : `${base}.`;
    }
    if (prestamo.estado === 'atrasado') {
      const dias = prestamo.diasAtraso;
      return `${dias} ${dias === 1 ? 'día' : 'días'} de atraso. El interés se suma por cada día.`;
    }
    if (prestamo.diasRestantes === 0) return 'Vence hoy';
    if (prestamo.diasRestantes === 1) return 'Vence mañana';
    return `${vista === 'admin' ? 'Le quedan' : 'Te quedan'} ${prestamo.diasRestantes} días`;
  });

  // próximo a vencer: advertencia amarilla/naranja (guía §2)
  let porVencer = $derived(
    prestamo.estado === 'activo' && prestamo.diasRestantes > 0 && prestamo.diasRestantes <= 3
  );
</script>

<article
  class="card prestamo"
  class:atrasado={prestamo.estado === 'atrasado'}
  class:por-vencer={porVencer}
>
  <div class="portada">
    {#if prestamo.libro.portada}
      <img src={prestamo.libro.portada} alt="" loading="lazy" />
    {:else}
      <span>📚</span>
    {/if}
  </div>

  <div class="cuerpo"  >
    <div class="cabecera" >
      <h3><a href={`/catalogo/${prestamo.libro.id}`}>{prestamo.libro.titulo}</a></h3>
      <EstadoBadge estado={prestamo.estado} {porVencer} />
    </div>

    <p class="autor">{prestamo.libro.autor}</p>

    <dl>
      <dt>Prestado</dt>
      <dd>{formatearFecha(prestamo.fechaPrestamo)}</dd>
      <dt>Devolver antes del</dt>
      <dd>{formatearFecha(prestamo.fechaPrevista)}</dd>
    </dl>

    <p
      class="detalle"
      class:alerta={prestamo.estado === 'atrasado'}
      class:aviso={porVencer}
    >
      {#if porVencer}<span aria-hidden="true">⏳</span> {/if}{detalle}
    </p>

    <div class="costos" class:con-interes={prestamo.interes > 0}>
      <div class="costo-linea">
        <span>Precio del préstamo</span>
        <strong>{formatearMonto(prestamo.precioBase)}</strong>
      </div>

      {#if prestamo.interes > 0}
        <div class="costo-linea interes">
          <span>
            Interés por atraso
            <small>
              ({prestamo.diasAtraso} {prestamo.diasAtraso === 1 ? 'día' : 'días'} ×
              {formatearMonto(INTERES_POR_DIA)})
            </small>
          </span>
          <strong>{formatearMonto(prestamo.interes)}</strong>
        </div>
      {/if}

      <div class="costo-linea total">
        <span>{prestamo.estado === 'devuelto' ? 'Total abonado' : 'Total a pagar'}</span>
        <strong>{formatearMonto(prestamo.total)}</strong>
      </div>
    </div>
  </div>

</article>

<style>
  .prestamo {
    display: flex;
    gap: 1rem;
    padding: 1rem 1.1rem;
    border-left: 4px solid transparent;
    transition: box-shadow var(--transicion), transform var(--transicion);
  }

  .prestamo:hover {
    box-shadow: var(--sombra);
    transform: translateY(-2px);
  }

  .prestamo.atrasado {
    border-left-color: var(--color-error); /* retraso: rojo alerta */
  }

  .prestamo.por-vencer {
    border-left-color: var(--color-advertencia); /* próximo a vencer: advertencia */
  }

  .portada {
    flex: none;
    width: 64px;
    height: 96px;
    display: grid;
    place-items: center;
    background: var(--superficie-2);
    border-radius: var(--radio-sm);
    overflow: hidden;
    font-size: 1.8rem;
  }

  .portada img {
    width: 100%;
    height: 100%;
    object-fit: cover;
  }

  .cuerpo {
    flex: 1;
    min-width: 0;
  }

  .cabecera {
    display: flex;
    flex-wrap: wrap;
    align-items: flex-start;
    justify-content: space-between;
    gap: 0.5rem;
  }

  h3 {
    margin: 0;
    font-family: var(--fuente); /* títulos de tarjeta en sans */
    font-size: 1rem;
    font-weight: 700;
    line-height: 1.3;
  }

  h3 a {
    color: var(--color-titulos); /* título del libro: azul institucional */
    text-decoration: none;
  }

  h3 a:hover {
    color: var(--color-enlace);
    text-decoration: none;
  }

  .autor {
    margin: 0.2rem 0 0.6rem;
    color: var(--texto-suave);
    font-size: 0.875rem;
    font-style: italic;
  }

  dl {
    display: grid;
    grid-template-columns: auto 1fr;
    gap: 0.2rem 0.8rem;
    margin: 0 0 0.6rem;
    font-size: 0.875rem;
  }

  dt {
    color: var(--texto-tenue);
  }

  dd {
    margin: 0;
  }

  .detalle {
    margin: 0;
    font-size: 0.875rem;
    color: var(--texto-suave);
  }

  .detalle.alerta {
    color: var(--color-error-texto);
    font-weight: 600;
  }

  .detalle.aviso {
    color: var(--color-advertencia-texto);
    font-weight: 600;
  }

  .costos {
    display: flex;
    flex-direction: column;
    gap: 0.15rem;
    margin-top: 0.7rem;
    padding: 0.55rem 0.75rem;
    border: 1px solid var(--borde);
    border-radius: var(--radio-sm);
    background: var(--superficie-2);
    font-size: 0.875rem;
  }

  .costos.con-interes {
    border-color: var(--color-error-borde);
    background: var(--color-error-suave);
  }

  .costo-linea {
    display: flex;
    align-items: baseline;
    justify-content: space-between;
    gap: 0.75rem;
    color: var(--texto-suave);
  }

  .costo-linea strong {
    color: var(--color-titulos);
    font-variant-numeric: tabular-nums;
    white-space: nowrap;
  }

  .costo-linea small {
    font-size: 0.75rem;
    color: var(--texto-tenue);
  }

  .costo-linea.interes {
    color: var(--color-error-texto);
  }

  .costo-linea.interes strong {
    color: var(--color-error-texto);
  }

  .costo-linea.interes small {
    color: inherit;
    opacity: 0.85;
  }

  .costo-linea.total {
    margin-top: 0.15rem;
    padding-top: 0.3rem;
    border-top: 1px solid var(--borde);
    font-weight: 700;
    color: var(--texto);
  }

  .costo-linea.total strong {
    font-size: 1rem;
  }
</style>
