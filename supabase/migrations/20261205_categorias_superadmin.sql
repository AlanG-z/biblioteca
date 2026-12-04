-- ============================================================
-- Categorías: alta exclusiva del superadmin
-- ============================================================
-- Hasta ahora la política "categorias_admin_todos" (for all, es_admin())
-- dejaba que cualquier admin creara, editara o borrara categorías.
-- A partir de acá sólo el superadmin puede escribir en la tabla; la
-- lectura sigue siendo pública para el catálogo.
--
-- Migración idempotente: se puede pegar completa en el SQL Editor.

-- Helper (idéntico al de 20261204_gestion_admins.sql) para que esta
-- migración funcione sola aunque se ejecute en otro orden.
create or replace function public.es_superadmin()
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
      and rol::text = 'superadmin'
  );
$$;

revoke all on function public.es_superadmin() from public, anon;
grant execute on function public.es_superadmin() to authenticated;

-- ============================================================
-- 1. Políticas: escritura sólo superadmin
-- ============================================================
drop policy if exists "categorias_admin_todos" on public.categorias;
drop policy if exists "categorias_superadmin_todos" on public.categorias;

create policy "categorias_superadmin_todos"
  on public.categorias
  for all
  to authenticated
  using (public.es_superadmin())
  with check (public.es_superadmin());

-- ============================================================
-- 2. Alta de categorías
-- ============================================================
create or replace function public.crear_categoria(p_nombre text)
returns public.categorias
language plpgsql
security definer
set search_path = public
as $$
declare
  v_nombre text := trim(coalesce(p_nombre, ''));
  v_categoria public.categorias;
begin
  if not public.es_superadmin() then
    raise exception 'Sólo un superadmin puede crear categorías.' using errcode = '42501';
  end if;

  if length(v_nombre) < 2 then
    raise exception 'El nombre de la categoría es obligatorio (mínimo 2 caracteres).' using errcode = '22023';
  end if;

  if length(v_nombre) > 60 then
    raise exception 'El nombre no puede superar los 60 caracteres.' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.categorias where lower(nombre) = lower(v_nombre)
  ) then
    raise exception 'Ya existe una categoría con ese nombre.' using errcode = '23505';
  end if;

  insert into public.categorias (nombre)
  values (v_nombre)
  returning * into v_categoria;

  return v_categoria;
end;
$$;

revoke all on function public.crear_categoria(text) from public, anon;
grant execute on function public.crear_categoria(text) to authenticated;

comment on function public.crear_categoria(text) is
  'Crea una categoría del catálogo. Sólo superadmin.';
