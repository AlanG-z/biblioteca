-- Reemplazo del modelo de multas por el de interés por atraso.
-- El préstamo cuesta $2000 y, desde que pasa la fecha prevista, se suman
-- $100 por día. El interés se calcula en el frontend (src/lib/utils/costos.js),
-- así que la base ya no necesita generar ni almacenar multas.

-- 1. Quitar el trigger y la función que generaban multas al devolver
drop trigger if exists generar_multa_al_devolver on public.prestamos;
drop function if exists public.generar_multa_al_devolver();

-- 2. Quitar las políticas de administrador sobre multas
drop policy if exists "admins_ven_multas" on public.multas;
drop policy if exists "admins_insertan_multas" on public.multas;
drop policy if exists "admins_actualizan_multas" on public.multas;

-- 3. Dar por pagadas las multas viejas para que pedir_prestamo() no bloquee
--    a usuarios por deudas del modelo anterior.
update public.multas
set pagada = true,
    fecha_pago = coalesce(fecha_pago, current_date)
where pagada = false;

comment on table public.multas is
  'Tabla obsoleta: el sistema usa interés por atraso calculado en el frontend.';
