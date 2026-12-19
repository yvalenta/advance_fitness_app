# Advance Fitness App — Reglas del repositorio

## Contexto del repositorio
- **Repositorio nuevo: se construye de cero.** No hay código heredado; todo nace de este repo y de su SDD.
- Remoto: `git@github.com:yvalenta/advance_fitness_app.git` (origin, rama principal `main`).
- **Documento rector:** `advance-fitness-sdd.md` (v2.0 — Rails). Toda decisión de alcance, entidades, seguridad o flujos se valida contra el SDD; si algo cambia, primero se actualiza el SDD.
- Proyectos de referencia (solo lectura, para adaptar funcionalidades, nunca copiar): landing en `/Users/yonatan/Developer/advance_fitness` y Resplandor POS en `/Users/yonatan/Developer/resplandor`.

## Stack (decisión cerrada — SDD §12)
- **Rails 8.1.4 · Ruby 4.0.10 · PostgreSQL 17** (monolito server-rendered).
- Frontend: Hotwire (Turbo + Stimulus) + importmap — **sin Node, sin package.json**. Estilos: `tailwindcss-rails` v4, tokens en `@theme` (`app/assets/tailwind/application.css`).
- Auth nativa de Rails 8 (`has_secure_password` + sesiones); Google OAuth como segundo método. Autorización: **Pundit** (una policy por modelo, `verify_authorized`).
- Background/cache/cable: **Solid Queue · Solid Cache · Solid Cable** sobre Postgres — **sin Redis**.
- IA: capa multi-proveedor propia (`GeneradorPlanIa` + adaptadores en `app/services/ia/` — Gemini activo, Claude disponible, `ENV["IA_PROVEEDOR"]`) solo desde `GenerarPlanJob` (server-side). **Sin LangChain.**
- Deploy: Kamal 2 + Thruster (`Dockerfile` de producción).

## Entorno local — dip, siempre
Todo comando corre en Docker vía dip; no se ejecuta `rails`/`bundle` en el host:
- Setup desde cero: `dip provision`
- Servidor: `dip rails s` → http://localhost:3000
- Consola / migraciones / generadores: `dip rails c` · `dip rails db:migrate` · `dip rails g …`
- Tests: `dip test` (RSpec; base de test propia en el contenedor `db`)
- Lint y seguridad: `dip rubocop` · `dip brakeman`
- Postgres: `dip psql` · Shell: `dip bash`
- `Dockerfile.dev` + `docker-compose.yml` (web + db postgres:17-alpine) son el entorno dev; el `Dockerfile` raíz es solo producción.
- **Dev opcional contra Supabase (Fase 5.12):** si `.env` define `DEV_DATABASE_URL` (pooler de Supabase), `dip rails s`/`c` apuntan allá — útil para probar con datos reales. **Los tests SIEMPRE van a la base local** (`TEST_DATABASE_URL`, fija en `docker-compose.yml`, nunca Supabase). ⚠️ Con `DEV_DATABASE_URL` activo **nunca** correr `db:drop`/`db:reset`/`dip provision` (apuntarían a producción); para regenerar `schema.rb` limpio usa `dip compose run --rm -e RAILS_ENV=test web bin/rails db:migrate` (fuerza el entorno test → base local). Comenta la línea en `.env` para volver al Postgres local.
- `lib/tasks/demo.rake` (`dip rails demo:sembrar`): siembra objetivos, mediciones (peso) y check-ins **idempotentes** para los usuarios reales existentes (excluye `rol: entrenador/admin` y emails `@example.com`); no pisa datos ya cargados.

## Convenciones de código
- Modelos y tablas de dominio en **español** (plurales en `config/initializers/inflections.rb`); `users`/`sessions` del generador de auth quedan en inglés.
- `app/services`: POROs puros (IMC, TDEE, somatotipo) — sin acceso a base ni a sesión. `app/policies`: Pundit. Controllers delgados.
- Seguridad: strong params siempre; `users.rol` jamás asignable por mass-assignment; historial de pagos **auditable**: se corrige o se anula dejando rastro (`anulado_en`/`anulado_por`), jamás se borra físico.
- UI y datos en español; moneda COP sin decimales; fechas formato `es-CO`.
- Tests RSpec en cada fase (`spec/models`, `spec/policies`, `spec/controllers` como request specs, `spec/services`, `spec/jobs`, `spec/helpers`); fixtures YAML en `test/fixtures/` (no se duplican en `spec/fixtures`). Una fase se cierra con `dip test`, `dip rubocop` y `dip brakeman` en verde.
- Commits por fase de avance del proyecto (Fase 1: base + auth, Fase 2: membresías…, según SDD §11).
- **Integración a `main`: rebase + fast-forward, sin merge commits** (decisión de Yonatan, 2026-09-23). El ruleset de `main` exige historia lineal; los viejos commits `merge:` de dos padres pasaban solo por el bypass de su cuenta. Flujo: `git fetch origin` → `git rebase origin/main` → suite en verde → `git push origin HEAD:main` (si lo rechaza por non-fast-forward, rebase de nuevo; jamás `--force` sobre `main`). Leer la salida **completa** del push: cualquier «Bypassed rule violations» se reporta, no se filtra.
