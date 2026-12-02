<script>
  import { goto } from '$app/navigation';
  import { sesion } from '#lib/stores/sesion.svelte.js';
  import { esRolAdmin } from '#lib/utils/roles.js';

  let { children } = $props();

  $effect(() => {
    if (sesion.cargando) return;
    if (!esRolAdmin(sesion.perfil?.rol)) goto('/login');
  });
</script>

{#if esRolAdmin(sesion.perfil?.rol)}
  {@render children()}
{:else}
  <p class="estado">
    <span class="spinner" aria-hidden="true"></span>
    Verificando permisos...
  </p>
{/if}
