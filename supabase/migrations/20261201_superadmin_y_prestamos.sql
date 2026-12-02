-- Sistema interno de biblioteca:
--   * los préstamos los registra un administrador (queda guardado en registrado_por)
--   * sólo admin/superadmin pueden operar el panel
--   * los clientes ya no se registran solos: los crea un administrador
--
-- Migración única e idempotente: se puede pegar completa en el SQL Editor.

-- ============================================================
-- 0. Rol superadmin
-- ============================================================
-- El valor nuevo del enum no se usa como enum en este script (más abajo
-- es_admin() compara rol::text) para que todo corra en una sola transacción.
alter type public.rol_usuario add value if not exists 'superadmin';

-- ============================================================
-- 1. Clientes sin cuenta de Auth
-- ============================================================
-- En el modelo interno los clientes son fichas de la biblioteca, no usuarios
-- que inician sesión. Para poder crearlos desde el panel sin depender de
-- auth.users, perfiles deja de referenciar esa tabla y genera su propio uuid.
do $$
declare
  restriccion record;
begin
  for restriccion in
    select con.conname
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace nsp on nsp.oid = rel.relnamespace
    where nsp.nspname = 'public'
      and rel.relname = 'perfiles'
      and con.contype = 'f'
      and pg_get_constraintdef(con.oid) ilike '%auth.users%'
  loop
    execute format('alter table public.perfiles drop constraint %I', restriccion.conname);
  end loop;
end $$;

alter table public.perfiles
  alter column id set default gen_random_uuid();

-- ============================================================
-- 2. Autor del préstamo
-- ============================================================
alter table public.prestamos
  add column if not exists registrado_por uuid;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'prestamos_registrado_por_fkey'
      and conrelid = 'public.prestamos'::regclass
  ) then
    alter table public.prestamos
      add constraint prestamos_registrado_por_fkey
      foreign key (registrado_por) references public.perfiles(id) on delete set null;
  end if;
end $$;

create index if not exists prestamos_registrado_por_idx
  on public.prestamos (registrado_por);

create index if not exists prestamos_usuario_id_idx
  on public.prestamos (usuario_id);

-- ============================================================
-- 3. Helpers de permisos
-- ============================================================
create or replace function public.es_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.perfiles
    where id = auth.uid()
      -- ::text evita usar el valor nuevo del enum dentro de esta misma transacción
      and rol::text in ('admin', 'superadmin')
  );
$$;

revoke all on function public.es_admin() from public, anon;
grant execute on function public.es_admin() to authenticated;

-- ============================================================
-- 4. Clientes (alta y edición desde el panel)
-- ============================================================
create or replace function public.crear_cliente(
  p_nombre text,
  p_email text
)
returns public.perfiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perfil public.perfiles;
  v_email text;
begin
  if not public.es_admin() then
    raise exception 'No tenés permisos para crear clientes.' using errcode = '42501';
  end if;

  if p_nombre is null or length(trim(p_nombre)) < 2 then
    raise exception 'El nombre del cliente es obligatorio.' using errcode = '22023';
  end if;

  v_email := lower(trim(coalesce(p_email, '')));
  if v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Ingresá un email válido.' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.perfiles where lower(email) = v_email
  ) then
    raise exception 'Ya existe un usuario con ese email.' using errcode = '23505';
  end if;

  insert into public.perfiles (nombre, email, rol, activo)
  values (trim(p_nombre), v_email, 'cliente', true)
  returning * into v_perfil;

  return v_perfil;
end;
$$;

create or replace function public.actualizar_cliente(
  p_id uuid,
  p_nombre text,
  p_email text
)
returns public.perfiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perfil public.perfiles;
  v_email text;
begin
  if not public.es_admin() then
    raise exception 'No tenés permisos para editar clientes.' using errcode = '42501';
  end if;

  select * into v_perfil from public.perfiles where id = p_id;
  if not found then
    raise exception 'El cliente no existe.' using errcode = 'P0002';
  end if;
  if v_perfil.rol <> 'cliente' then
    raise exception 'Sólo se pueden editar fichas de clientes.' using errcode = '22023';
  end if;

  if p_nombre is null or length(trim(p_nombre)) < 2 then
    raise exception 'El nombre del cliente es obligatorio.' using errcode = '22023';
  end if;

  v_email := lower(trim(coalesce(p_email, '')));
  if v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Ingresá un email válido.' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.perfiles
    where lower(email) = v_email and id <> p_id
  ) then
    raise exception 'Ya existe un usuario con ese email.' using errcode = '23505';
  end if;

  update public.perfiles
     set nombre = trim(p_nombre),
         email = v_email
   where id = p_id
   returning * into v_perfil;

  return v_perfil;
end;
$$;

-- ============================================================
-- 5. CRUD de préstamos (siempre a nombre de un cliente)
-- ============================================================
create or replace function public.crear_prestamo(
  p_usuario_id uuid,
  p_libro_id bigint,
  p_fecha_prestamo date default current_date,
  p_fecha_devolucion_prevista date default null
)
returns public.prestamos
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perfil public.perfiles;
  v_libro public.libros;
  v_prestamo public.prestamos;
begin
  if not public.es_admin() then
    raise exception 'Sólo un administrador puede registrar préstamos.' using errcode = '42501';
  end if;

  select * into v_perfil from public.perfiles where id = p_usuario_id;
  if not found then
    raise exception 'El cliente no existe.' using errcode = 'P0002';
  end if;
  if v_perfil.rol <> 'cliente' then
    raise exception 'Los préstamos sólo se registran a nombre de un cliente.' using errcode = '22023';
  end if;

  if p_fecha_prestamo is null then
    p_fecha_prestamo := current_date;
  end if;
  if p_fecha_devolucion_prevista is null then
    p_fecha_devolucion_prevista := p_fecha_prestamo + 7;
  end if;
  if p_fecha_devolucion_prevista < p_fecha_prestamo then
    raise exception 'La fecha de devolución no puede ser anterior a la fecha del préstamo.' using errcode = '22023';
  end if;

  select * into v_libro from public.libros where id = p_libro_id for update;
  if not found then
    raise exception 'El libro no existe.' using errcode = 'P0002';
  end if;
  if v_libro.ejemplares_disponibles <= 0 then
    raise exception 'No hay ejemplares disponibles de este libro.' using errcode = '22023';
  end if;

  update public.libros
     set ejemplares_disponibles = ejemplares_disponibles - 1
   where id = p_libro_id;

  insert into public.prestamos (
    usuario_id,
    libro_id,
    fecha_prestamo,
    fecha_devolucion_prevista,
    estado,
    registrado_por
  )
  values (
    p_usuario_id,
    p_libro_id,
    p_fecha_prestamo,
    p_fecha_devolucion_prevista,
    'activo',
    auth.uid()
  )
  returning * into v_prestamo;

  return v_prestamo;
end;
$$;

create or replace function public.editar_prestamo(
  p_id bigint,
  p_usuario_id uuid,
  p_libro_id bigint,
  p_fecha_prestamo date,
  p_fecha_devolucion_prevista date
)
returns public.prestamos
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perfil public.perfiles;
  v_libro public.libros;
  v_prestamo public.prestamos;
begin
  if not public.es_admin() then
    raise exception 'Sólo un administrador puede editar préstamos.' using errcode = '42501';
  end if;

  select * into v_prestamo from public.prestamos where id = p_id for update;
  if not found then
    raise exception 'El préstamo no existe.' using errcode = 'P0002';
  end if;
  if v_prestamo.fecha_devolucion_real is not null then
    raise exception 'No se puede editar un préstamo que ya fue devuelto.' using errcode = '22023';
  end if;

  select * into v_perfil from public.perfiles where id = p_usuario_id;
  if not found then
    raise exception 'El cliente no existe.' using errcode = 'P0002';
  end if;
  if v_perfil.rol <> 'cliente' then
    raise exception 'Los préstamos sólo se registran a nombre de un cliente.' using errcode = '22023';
  end if;

  if p_fecha_prestamo is null then
    raise exception 'La fecha del préstamo es obligatoria.' using errcode = '22023';
  end if;
  if p_fecha_devolucion_prevista is null then
    p_fecha_devolucion_prevista := p_fecha_prestamo + 7;
  end if;
  if p_fecha_devolucion_prevista < p_fecha_prestamo then
    raise exception 'La fecha de devolución no puede ser anterior a la fecha del préstamo.' using errcode = '22023';
  end if;

  -- Si cambia el libro se devuelve el ejemplar anterior y se descuenta el nuevo.
  if p_libro_id <> v_prestamo.libro_id then
    update public.libros
       set ejemplares_disponibles = least(ejemplares_disponibles + 1, ejemplares_total)
     where id = v_prestamo.libro_id;

    select * into v_libro from public.libros where id = p_libro_id for update;
    if not found then
      raise exception 'El libro no existe.' using errcode = 'P0002';
    end if;
    if v_libro.ejemplares_disponibles <= 0 then
      raise exception 'No hay ejemplares disponibles del libro elegido.' using errcode = '22023';
    end if;

    update public.libros
       set ejemplares_disponibles = ejemplares_disponibles - 1
     where id = p_libro_id;
  end if;

  update public.prestamos
     set usuario_id = p_usuario_id,
         libro_id = p_libro_id,
         fecha_prestamo = p_fecha_prestamo,
         fecha_devolucion_prevista = p_fecha_devolucion_prevista
   where id = p_id
   returning * into v_prestamo;

  return v_prestamo;
end;
$$;

create or replace function public.devolver_prestamo(
  p_id bigint,
  p_fecha_devolucion date default current_date
)
returns public.prestamos
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prestamo public.prestamos;
begin
  if not public.es_admin() then
    raise exception 'Sólo un administrador puede registrar devoluciones.' using errcode = '42501';
  end if;

  select * into v_prestamo from public.prestamos where id = p_id for update;
  if not found then
    raise exception 'El préstamo no existe.' using errcode = 'P0002';
  end if;
  if v_prestamo.fecha_devolucion_real is not null then
    raise exception 'El préstamo ya fue devuelto.' using errcode = '22023';
  end if;

  if p_fecha_devolucion is null then
    p_fecha_devolucion := current_date;
  end if;
  if p_fecha_devolucion < v_prestamo.fecha_prestamo then
    raise exception 'La fecha de devolución no puede ser anterior a la fecha del préstamo.' using errcode = '22023';
  end if;

  update public.prestamos
     set fecha_devolucion_real = p_fecha_devolucion,
         estado = 'devuelto'
   where id = p_id
   returning * into v_prestamo;

  update public.libros
     set ejemplares_disponibles = least(ejemplares_disponibles + 1, ejemplares_total)
   where id = v_prestamo.libro_id;

  return v_prestamo;
end;
$$;

revoke all on function public.crear_cliente(text, text) from public, anon;
revoke all on function public.actualizar_cliente(uuid, text, text) from public, anon;
revoke all on function public.crear_prestamo(uuid, bigint, date, date) from public, anon;
revoke all on function public.editar_prestamo(bigint, uuid, bigint, date, date) from public, anon;
revoke all on function public.devolver_prestamo(bigint, date) from public, anon;

grant execute on function public.crear_cliente(text, text) to authenticated;
grant execute on function public.actualizar_cliente(uuid, text, text) to authenticated;
grant execute on function public.crear_prestamo(uuid, bigint, date, date) to authenticated;
grant execute on function public.editar_prestamo(bigint, uuid, bigint, date, date) to authenticated;
grant execute on function public.devolver_prestamo(bigint, date) to authenticated;

-- El autopedido de préstamos queda deshabilitado: ahora lo registra el personal.
do $$
declare
  firma text;
begin
  for firma in
    select p.oid::regprocedure::text
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'pedir_prestamo'
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', firma);
  end loop;
end $$;

-- ============================================================
-- 6. RLS
-- ============================================================
alter table public.perfiles enable row level security;
alter table public.prestamos enable row level security;

-- Perfiles: el admin/superadmin ve todos (para elegir clientes y auditar)
-- y cada usuario autenticado sigue viendo su propio perfil.
drop policy if exists "perfiles_lectura_admin" on public.perfiles;
create policy "perfiles_lectura_admin"
  on public.perfiles
  for select
  to authenticated
  using (public.es_admin() or id = auth.uid());

drop policy if exists "perfiles_alta_admin" on public.perfiles;
create policy "perfiles_alta_admin"
  on public.perfiles
  for insert
  to authenticated
  with check (public.es_admin());

drop policy if exists "perfiles_edicion_admin" on public.perfiles;
create policy "perfiles_edicion_admin"
  on public.perfiles
  for update
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- Préstamos: los administradores ven y gestionan todos. Se mantiene la
-- lectura del propio préstamo para no romper datos históricos.
drop policy if exists "prestamos_lectura_admin" on public.prestamos;
create policy "prestamos_lectura_admin"
  on public.prestamos
  for select
  to authenticated
  using (public.es_admin() or usuario_id = auth.uid());

drop policy if exists "prestamos_alta_admin" on public.prestamos;
create policy "prestamos_alta_admin"
  on public.prestamos
  for insert
  to authenticated
  with check (public.es_admin());

drop policy if exists "prestamos_edicion_admin" on public.prestamos;
create policy "prestamos_edicion_admin"
  on public.prestamos
  for update
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- Libros y categorías: el superadmin también puede administrarlos. Al ser
-- políticas permisivas, se suman a las que ya existan para "admin".
drop policy if exists "libros_admin_todos" on public.libros;
create policy "libros_admin_todos"
  on public.libros
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

drop policy if exists "categorias_admin_todos" on public.categorias;
create policy "categorias_admin_todos"
  on public.categorias
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- ============================================================
-- 7. Documentación del cambio
-- ============================================================
comment on column public.prestamos.registrado_por is
  'Administrador o superadmin que registró el préstamo.';

comment on function public.crear_prestamo(uuid, bigint, date, date) is
  'Registra un préstamo a nombre de un cliente y descuenta stock. Sólo admin/superadmin.';

comment on function public.editar_prestamo(bigint, uuid, bigint, date, date) is
  'Edita un préstamo no devuelto, reajustando el stock si cambia el libro.';

comment on function public.devolver_prestamo(bigint, date) is
  'Registra la devolución, marca el préstamo como devuelto y repone stock.';
