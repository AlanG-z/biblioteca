-- ============================================================
-- Gestión de administradores (sólo superadmin)
-- ============================================================
-- Permite al superadmin crear, editar y eliminar cuentas de
-- administrador desde el panel. Crear un administrador implica crear
-- su usuario en Supabase Auth (email + contraseña) y su ficha en
-- public.perfiles con rol = 'admin'.
--
-- Migración idempotente: se puede pegar completa en el SQL Editor.
-- Requiere pgcrypto (viene habilitado por defecto en Supabase) para
-- hashear la contraseña con bcrypt, igual que hace Supabase Auth.
--
-- Nota: apunta al esquema actual de Supabase (auth.users / auth.identities).
-- Un superadmin NUNCA puede editar ni eliminar a otro superadmin, y sólo
-- puede administrar perfiles con rol = 'admin'.

create extension if not exists pgcrypto;

-- ============================================================
-- 1. Helper: ¿el usuario autenticado es superadmin?
-- ============================================================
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
-- 2. Crear administrador (Auth + perfil)
-- ============================================================
create or replace function public.crear_admin(
  p_nombre text,
  p_email text,
  p_password text
)
returns public.perfiles
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_id uuid := gen_random_uuid();
  v_perfil public.perfiles;
  v_email text;
begin
  if not public.es_superadmin() then
    raise exception 'Sólo un superadmin puede crear administradores.' using errcode = '42501';
  end if;

  if p_nombre is null or length(trim(p_nombre)) < 2 then
    raise exception 'El nombre del administrador es obligatorio.' using errcode = '22023';
  end if;

  v_email := lower(trim(coalesce(p_email, '')));
  if v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Ingresá un email válido.' using errcode = '22023';
  end if;

  if length(coalesce(p_password, '')) < 6 then
    raise exception 'La contraseña debe tener al menos 6 caracteres.' using errcode = '22023';
  end if;

  if exists (select 1 from public.perfiles where lower(email) = v_email)
     or exists (select 1 from auth.users where lower(email) = v_email) then
    raise exception 'Ya existe un usuario con ese email.' using errcode = '23505';
  end if;

  -- 2.1 Usuario de Supabase Auth
  insert into auth.users (
    instance_id,
    id,
    aud,
    role,
    email,
    encrypted_password,
    email_confirmed_at,
    raw_app_meta_data,
    raw_user_meta_data,
    created_at,
    updated_at,
    confirmation_token,
    recovery_token,
    email_change_token_new,
    email_change
  )
  values (
    '00000000-0000-0000-0000-000000000000',
    v_id,
    'authenticated',
    'authenticated',
    v_email,
    crypt(p_password, gen_salt('bf')),
    now(),
    jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email')),
    jsonb_build_object('nombre', trim(p_nombre)),
    now(),
    now(),
    '',
    '',
    '',
    ''
  );

  -- 2.2 Identidad de email (necesaria para iniciar sesión)
  -- auth.identities.id es uuid en instalaciones viejas y text en las nuevas:
  -- se elige el tipo real de la columna para que la migración corra en ambas.
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'auth'
      and table_name = 'identities'
      and column_name = 'id'
      and data_type = 'uuid'
  ) then
    insert into auth.identities (
      id, user_id, identity_data, provider, provider_id,
      last_sign_in_at, created_at, updated_at
    )
    values (
      v_id,
      v_id,
      jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true),
      'email',
      v_id::text,
      now(),
      now(),
      now()
    );
  else
    insert into auth.identities (
      id, user_id, identity_data, provider, provider_id,
      last_sign_in_at, created_at, updated_at
    )
    values (
      v_id::text,
      v_id,
      jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true),
      'email',
      v_id::text,
      now(),
      now(),
      now()
    );
  end if;

  -- 2.3 Ficha interna con rol admin.
  -- Si un trigger de alta ya creó la ficha, se actualiza en vez de duplicarla.
  insert into public.perfiles (id, nombre, email, rol, activo)
  values (v_id, trim(p_nombre), v_email, 'admin', true)
  on conflict (id) do update
    set nombre = excluded.nombre,
        email = excluded.email,
        rol = excluded.rol,
        activo = true
  returning * into v_perfil;

  return v_perfil;
end;
$$;

-- ============================================================
-- 3. Editar administrador
-- ============================================================
create or replace function public.actualizar_admin(
  p_id uuid,
  p_nombre text,
  p_email text,
  p_password text default null
)
returns public.perfiles
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_perfil public.perfiles;
  v_email text;
  v_password text := nullif(trim(coalesce(p_password, '')), '');
begin
  if not public.es_superadmin() then
    raise exception 'Sólo un superadmin puede editar administradores.' using errcode = '42501';
  end if;

  select * into v_perfil from public.perfiles where id = p_id;
  if not found then
    raise exception 'El administrador no existe.' using errcode = 'P0002';
  end if;
  if v_perfil.rol <> 'admin' then
    raise exception 'Sólo se pueden editar cuentas de administrador.' using errcode = '22023';
  end if;

  if p_nombre is null or length(trim(p_nombre)) < 2 then
    raise exception 'El nombre del administrador es obligatorio.' using errcode = '22023';
  end if;

  v_email := lower(trim(coalesce(p_email, '')));
  if v_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Ingresá un email válido.' using errcode = '22023';
  end if;

  if v_password is not null and length(v_password) < 6 then
    raise exception 'La contraseña debe tener al menos 6 caracteres.' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.perfiles
    where lower(email) = v_email and id <> p_id
  ) or exists (
    select 1 from auth.users
    where lower(email) = v_email and id <> p_id
  ) then
    raise exception 'Ya existe un usuario con ese email.' using errcode = '23505';
  end if;

  -- 3.1 Actualizar credenciales en Auth
  update auth.users
     set email = v_email,
         email_confirmed_at = now(),
         updated_at = now()
   where id = p_id;

  update auth.identities
     set identity_data = jsonb_build_object(
           'sub', p_id::text,
           'email', v_email,
           'email_verified', true
         ),
         provider_id = p_id::text,
         updated_at = now()
   where user_id = p_id
     and provider = 'email';

  if v_password is not null then
    update auth.users
       set encrypted_password = crypt(v_password, gen_salt('bf')),
           updated_at = now()
     where id = p_id;
  end if;

  -- 3.2 Actualizar la ficha interna
  update public.perfiles
     set nombre = trim(p_nombre),
         email = v_email
   where id = p_id
   returning * into v_perfil;

  return v_perfil;
end;
$$;

-- ============================================================
-- 4. Eliminar administrador
-- ============================================================
create or replace function public.eliminar_admin(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perfil public.perfiles;
begin
  if not public.es_superadmin() then
    raise exception 'Sólo un superadmin puede eliminar administradores.' using errcode = '42501';
  end if;

  select * into v_perfil from public.perfiles where id = p_id;
  if not found then
    raise exception 'El administrador no existe.' using errcode = 'P0002';
  end if;
  if v_perfil.rol <> 'admin' then
    raise exception 'Sólo se pueden eliminar cuentas de administrador.' using errcode = '22023';
  end if;

  -- La ficha primero (los préstamos que registró quedan con registrado_por = null)
  delete from public.perfiles where id = p_id;
  -- Luego el usuario de Auth (borra en cascada sus identidades)
  delete from auth.users where id = p_id;
end;
$$;

-- ============================================================
-- 5. Permisos
-- ============================================================
revoke all on function public.crear_admin(text, text, text) from public, anon;
revoke all on function public.actualizar_admin(uuid, text, text, text) from public, anon;
revoke all on function public.eliminar_admin(uuid) from public, anon;

grant execute on function public.crear_admin(text, text, text) to authenticated;
grant execute on function public.actualizar_admin(uuid, text, text, text) to authenticated;
grant execute on function public.eliminar_admin(uuid) to authenticated;

-- ============================================================
-- 6. Documentación
-- ============================================================
comment on function public.es_superadmin() is
  'true si el usuario autenticado tiene rol superadmin.';

comment on function public.crear_admin(text, text, text) is
  'Crea un administrador (usuario de Auth + perfil con rol admin). Sólo superadmin.';

comment on function public.actualizar_admin(uuid, text, text, text) is
  'Edita nombre, email y (opcionalmente) contraseña de un administrador. Sólo superadmin.';

comment on function public.eliminar_admin(uuid) is
  'Elimina un administrador y su cuenta de Auth. Sólo superadmin. No afecta a superadmins.';
