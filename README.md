# 📚 Biblioteca · Frontend

Sistema interno de gestión de una biblioteca: catálogo público de consulta, préstamos registrados por el personal y panel de administración con auditoría.

Desarrollada con **SvelteKit 5** (runes) y **Supabase** (autenticación, base de datos y funciones RPC), con **CSS moderno propio**: design system global con variables, estilos *serif* tipo libro e interfaz responsive.

---

## ✨ Características

### Visitantes
- **Inicio** con hero e ilustración, estadísticas, libros destacados y CTA.
- **Catálogo** con búsqueda por título o autor (con *debounce*), filtro por categoría y filtro de sólo disponibles.
- **Detalle del libro** con ISBN y stock disponible. El préstamo se pide en el mostrador: lo registra el personal.

### Personal (`/admin`)
- **Ingreso restringido** a roles `admin` y `superadmin` (Supabase Auth). Los clientes son fichas internas, no cuentas.
- **Dashboard** con indicadores de títulos, stock, préstamos activos/atrasados e interés acumulado.
- **ABM de libros**: alta con vista previa de portada, edición con validación (título, autor, ISBN de 10/13 dígitos, URL de portada, ejemplares ≥ prestados) y baja con confirmación.
- Tabla con búsqueda, filtros, stock disponible/total y estados de carga.
- **Clientes**: fichas de los lectores con sus préstamos activos, atrasos e interés pendiente. Cada cliente tiene su dashboard en `/admin/clientes/[id]`, con su libro más pedido y su categoría más pedida.
- **Préstamos (CRUD)**: alta eligiendo cliente y libro (plazo por defecto de 7 días), edición de fechas/cliente/libro y devolución. No se eliminan préstamos. Queda registrado qué admin cargó cada uno (`registrado_por`).
- **Intereses**: reporte de los préstamos con atraso, el interés acumulado y el total de cada préstamo.
- **Reportes** (sólo `superadmin`): actividad por administrador (préstamos, activos, atrasos, montos), libro y categoría más pedidos con su top 5, últimos movimientos y exportación a CSV.

### Transversal
- Navbar *sticky* clara con logo, menú móvil, desplegable de **Administración** (Libros, Préstamos y Clientes; más Categorías, Administradores y Reportes para `superadmin`) y píldora verde en la sección activa.
- Menú de usuario con el nombre y el **modo claro/oscuro** 🌙/☀️ (suelto en la navbar cuando no hay sesión): se aplica antes del primer pintado (sin flash), respeta la preferencia del sistema (`prefers-color-scheme`) y queda guardado en `localStorage`.
- Títulos *serif* (`Source Serif 4`) sobre fondo crema e interfaz en **Inter**.
- Footer oscuro de 3 columnas con enlaces según el rol.
- Accesibilidad: `aria-label`, `role`, `aria-invalid`, foco visible y `prefers-reduced-motion`.
- UI corregida para desplazarse sin JS: `ssr = false` (SPA client-side).

---

## 🛠️ Stack técnico

| Capa | Tecnología |
|------|------------|
| Framework | [SvelteKit 3](https://svelte.dev/docs/kit) + [Svelte 5](https://svelte.dev/docs/svelte/overview) (runes: `$state`, `$derived`, `$effect`, `$props`) |
| Lenguaje | JavaScript con JSDoc y type-checking estricto (`svelte-check`) |
| Backend | [Supabase](https://supabase.com): Auth, Postgres con RLS y funciones RPC |
| Estilos | CSS puro con design system global (`src/app.css`) |
| Bundler | Vite 8 |

---

## 🚀 Puesta en marcha

**Requisitos:** Node.js 18+ y un proyecto Supabase configurado.

### 1. Instalar dependencias

```sh
npm install
```

### 2. Configurar variables de entorno

Creá un archivo `.env` en la raíz:

```env
PUBLIC_SUPABASE_URL=https://tu-proyecto.supabase.co
PUBLIC_SUPABASE_ANON_KEY=tu-clave-anon
```

> Ambas claves son **públicas** (van prefijadas con `PUBLIC_` porque se usan en el navegador). La seguridad la aportan las políticas **RLS** configuradas en Supabase.

### 3. Levantar el servidor de desarrollo

```sh
npm run dev
# o para abrir el navegador automáticamente
npm run dev -- --open
```

La app queda en `http://localhost:5173`.

### 4. Build de producción

```sh
npm run build
npm run preview
```

> `@sveltejs/adapter-auto` detecta el entorno de despliegue (Vercel, Netlify, Cloudflare…). Para otro destino, instalá el adapter correspondiente.

### 5. Migraciones y primer administrador

Aplicá la migración en el **SQL Editor** de Supabase:

```text
supabase/migrations/20261201_superadmin_y_prestamos.sql
supabase/migrations/20261204_gestion_admins.sql
supabase/migrations/20261205_categorias_superadmin.sql
```

Pegá cada archivo completo y ejecutalo una vez. Son idempotentes: se pueden volver a ejecutar sin problema.

Después:

1. Creá el usuario en **Authentication → Users** (email + contraseña).
2. Promové su perfil a `superadmin`:

```sql
update public.perfiles set rol = 'superadmin' where id = '<uuid-del-usuario>';
```

A partir de ahí el superadmin puede crear fichas de clientes, registrar préstamos, **gestionar administradores** (crear, editar y eliminar) desde `/admin/administradores` y **crear categorías** desde `/admin/categorias`. Los clientes **no** tienen cuenta: son filas de `perfiles` con rol `cliente`.

---

## 📜 Scripts disponibles

| Comando | Descripción |
|---------|-------------|
| `npm run dev` | Servidor de desarrollo con HMR |
| `npm run build` | Build de producción |
| `npm run preview` | Previsualiza el build |
| `npm run check` | Type-check con `svelte-check` |
| `npm run check:watch` | `check` en modo *watch* |

---

## 📁 Estructura del proyecto

```
src/
├── app.css                  # Design system global (tokens, botones, formularios, tipografía)
├── app.html                 # HTML base: fuentes, meta, theme-color
├── env.js                   # Definición de variables de entorno
├── lib/
│   ├── supabase.js          # Cliente de Supabase
│   ├── api/
│   │   ├── auth.js          # ingresar / salir (sólo admin y superadmin; errores traducidos)
│   │   ├── libros.js        # CRUD de libros y categorías (RPC actualizar_libro)
│   │   ├── perfiles.js      # fichas de clientes (crear_cliente / actualizar_cliente)
│   │   └── prestamos.js     # CRUD de préstamos (RPC crear/editar/devolver) y consultas
│   ├── stores/
│   │   └── sesion.svelte.js # Estado global de sesión (usuario, perfil, cargando)
│   ├── utils/
│   │   ├── fechas.js        # fechas ISO, diferencia en días y suma de días
│   │   ├── costos.js        # precio del préstamo e interés por atraso
│   │   ├── roles.js         # helpers de rol (admin / superadmin)
│   │   └── formato.js       # formato de fechas y montos
│   └── components/
│       ├── layout/Navbar.svelte
│       ├── libros/          # Buscador, Filtros, LibroCard, LibroGrilla, LibroForm
│       ├── clientes/        # ClienteForm
│       └── prestamos/       # PrestamoCard, PrestamoForm, EstadoBadge
└── routes/
    ├── +layout.svelte       # Navbar + main + footer
    ├── +page.svelte         # Inicio (hero, cómo funciona, destacados, CTA)
    ├── login/               # Ingreso del personal
    ├── catalogo/  [id]/     # Catálogo y detalle del libro (sólo consulta)
    └── admin/
        ├── +layout.svelte   # Guardia de rol administrador
        ├── +page.svelte     # Panel de administración
        ├── prestamos/       # Listado, nuevo/ y [id]/editar/
        ├── clientes/        # Listado, nuevo/, [id]/ (dashboard) y [id]/editar/
        ├── intereses/       # Interés acumulado por atraso
        ├── reportes/        # Actividad por admin y CSV (superadmin)
        ├── categorias/      # Alta de categorías (superadmin)
        └── libros/          # Listado (ABM), nuevo/, [id]/editar/
```

---

## 🗄️ Modelo de datos esperado (Supabase)

**Tablas**

| Tabla | Columnas relevantes |
|-------|---------------------|
| `perfiles` | `id` (uuid, sin FK a `auth.users`: clientes sin cuenta), `nombre`, `email`, `rol` (enum `rol_usuario`: `admin` / `superadmin` / `cliente`), `activo`, `created_at` — los admins se crean en Supabase Auth; los clientes se crean desde el panel |
| `categorias` | `id`, `nombre` |
| `libros` | `id`, `titulo`, `autor`, `isbn` (único), `portada`, `categoria_id`, `ejemplares_total`, `ejemplares_disponibles`, `created_at` |
| `prestamos` | `id`, `usuario_id`, `libro_id`, `registrado_por` (uuid del admin), `fecha_prestamo`, `fecha_devolucion_prevista`, `fecha_devolucion_real`, `estado` (enum `estado_prestamo`) |

> Tipos: ids `int8`, `usuario_id` `uuid`, fechas `date`.

**Costos del préstamo**

Cada préstamo cuesta **$2.000**, que se abonan al devolver el libro dentro del plazo acordado. Si el libro no se devuelve en fecha, se acumula un **interés de $100 por día** desde la fecha prevista. El interés y el total se calculan en el cliente (`src/lib/utils/costos.js`) a partir de las fechas del préstamo: no se guardan en la base ni existe una tabla de pagos.

La tabla `multas` del modelo anterior quedó obsoleta. La migración `supabase/migrations/20261129_quitar_multas.sql` elimina el trigger y las políticas asociadas y marca las multas viejas como pagadas.

**Funciones RPC**

- `crear_cliente(nombre, email)` — crea una ficha en `perfiles` con rol `cliente` (sin cuenta de Auth).
- `actualizar_cliente(id, nombre, email)` — edita una ficha de cliente.
- `crear_admin(nombre, email, password)` — crea un administrador: usuario de Auth + identidad + perfil con rol `admin` (sólo superadmin).
- `actualizar_admin(id, nombre, email, password)` — edita nombre, email y (opcionalmente) contraseña de un `admin` (sólo superadmin).
- `eliminar_admin(id)` — elimina un `admin` y su cuenta de Auth (sólo superadmin; nunca toca a otros superadmins).
- `crear_categoria(nombre)` — crea una categoría del catálogo (sólo superadmin).
- `crear_prestamo(p_usuario_id, p_libro_id, p_fecha_prestamo, p_fecha_devolucion_prevista)` — valida rol, stock y fechas, descuenta stock, guarda `registrado_por` y crea el préstamo.
- `editar_prestamo(...)` — ajusta cliente, libro y fechas de un préstamo sin devolver, recalculando el stock.
- `devolver_prestamo(p_id)` — marca `fecha_devolucion_real`/`estado = 'devuelto'` y repone el stock.
- `actualizar_libro(...)` — edita el libro recalculando el stock.
- `pedir_prestamo(...)` — **revocada**: el préstamo ya no lo pide el lector.
- `marcar_atrasados()` — job batch heredado; el frontend deriva el atraso con `fechas.js`.

Todas las RPC de escritura son `security definer` y validan `public.es_admin()`; las de gestión de administradores y categorías validan además `public.es_superadmin()`. La **RLS** limita libros y devoluciones a los administradores, deja la escritura de categorías sólo al superadmin, permite a cualquier usuario ver sus propios préstamos y mantiene el catálogo en lectura pública. Las migraciones `20261201_superadmin_y_prestamos.sql`, `20261204_gestion_admins.sql` y `20261205_categorias_superadmin.sql` aplican estos cambios.

---

## 🎨 Diseño

Identidad visual tipo **biblioteca digital**: verde bosque + naranja, títulos *serif* tipo libro
y fondo crema, inspirada en la maqueta de referencia del proyecto.

### Paleta

| Uso | Color |
|-----|-------|
| Verde bosque — botones, logo, enlaces, cabeceras de tabla | `#1B4332` |
| Verde sección — fondos alternativos y footer de marca | `#1B5E37` |
| Verde suave — píldoras de navegación activa, chips, checkmarks | `#DCFCE7` / `#A7F3D0` |
| Naranja — eyebrows (`CATÁLOGO`) y categorías | `#C2410C` |
| Fondo crema con degradado verde superior | `#FAFAF7` → `#F0FDF4` |
| Verde éxito — disponible / préstamo activo | `#15803D` |
| Ámbar advertencia — próximo a vencer / badge del hero | `#F59E0B` |
| Rojo alerta — prestado / atrasado / interés | `#DC2626` |
| Footer oscuro | `#1E293B` |

### Tipografía

- **Títulos**: `Source Serif 4` (serif, respaldo Georgia) — hero, secciones, footer y logo.
- **Interfaz y cuerpo**: `Inter`.
- Escala: `H1 2rem/700`, `H2 1.5rem/700`, base `1rem`, metadatos `0.875rem`;
  el hero usa `clamp(2.4rem, 5.5vw, 3.6rem)`.

### Componentes

- **Navbar clara**: caja verde con la "B", dos líneas de marca (*Biblioteca* /
  PRÉSTAMO DE LIBROS), píldora verde suave en la sección activa y acceso al panel o al ingreso.
- **Hero**: badge ámbar, título serif a dos líneas, doble CTA y **ilustración de tarjetas
  apiladas** (naranja / azul / verde) construida en CSS.
- **Stats**: tarjetas blancas con número *serif* verde y etiqueta gris.
- **Tarjetas de libro**: fondo blanco, borde claro, radio `8px`, badge *Disponible* /
  *Prestado*, categoría en naranja, título en negrita y botón *Ver detalle*.
- **Sección de roles**: fondo verde a todo el ancho con dos tarjetas translúcidas,
  checklist con ✓ y enlace final en verde claro.
- **CTA final**: tarjeta crema/amarilla con título serif y botón verde.
- **Footer**: fondo pizarra oscuro en 3 columnas (marca, Explorar, Administración) con
  línea de copyright.

### Patrones de interacción

- Búsqueda en tiempo real con *debounce* e indicador de carga ("Actualizando resultados…").
- **Estados vacíos** con ilustración, texto descriptivo y acción sugerida.
- Tablas con cabecera verde, filas cebra y acciones con icono + tooltip.
- Formularios con inputs de `44px`, radio `6px`, foco verde y errores en rojo bajo el campo.

Todos los valores viven como tokens en `src/app.css` (`:root`): cambiar un color allí
actualiza toda la app.
