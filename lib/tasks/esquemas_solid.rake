# Base nueva: carga los esquemas de Solid Queue/Cache/Cable que db:prepare no carga.
#
# En producción las cuatro bases lógicas (primary/queue/cache/cable) viven en UNA
# base física y comparten schema_migrations (config/database.yml). Sobre una base
# vacía, db:prepare carga db/schema.rb para la primaria y después da las otras tres
# por creadas: corre sus migrations_paths en vez de cargar su *_schema.rb.
# Medido el 2026-12-18 en el ensayo de salir de Lightsail, contra una base nueva:
# ninguna tabla solid_queue_*, solid_cache_* ni solid_cable_*, y la migración delta
# de la cola reventaba el arranque. En Supabase nunca se vio porque las tablas ya
# existían; restaurar sobre una base nueva habría caído igual.
#
# Esta tarea corre al final de db:prepare y, para cada base cuya tabla centinela NO
# existe, carga su esquema. Si la tabla existe no hace nada: nunca recrea tablas con
# datos. En development y test no hay bases queue/cache/cable y tampoco hace nada.
#
# Usa ActiveRecord::Tasks::DatabaseTasks.with_temporary_connection y load_schema,
# que son internas (:nodoc:) pero son lo mismo que usan db:schema:load:queue y
# compañía, sin su chequeo de entorno protegido (acá solo se carga lo que falta).
# spec/tasks/esquemas_solid_rake_spec.rb se rompe si cambian.
module EsquemasSolid
  CENTINELAS = {
    "queue" => "solid_queue_jobs",
    "cache" => "solid_cache_entries",
    "cable" => "solid_cable_messages"
  }.freeze

  module_function

  # Devuelve los nombres de las bases cuyo esquema cargó.
  def cargar_faltantes(entorno: Rails.env, salida: $stdout)
    tareas = ActiveRecord::Tasks::DatabaseTasks

    CENTINELAS.filter_map do |nombre, tabla|
      db_config = ActiveRecord::Base.configurations.configs_for(env_name: entorno, name: nombre)
      next unless db_config

      tareas.with_temporary_connection(db_config) do |conexion|
        next if conexion.table_exists?(tabla)

        archivo = tareas.schema_dump_path(db_config, :ruby)
        tareas.load_schema(db_config, :ruby, archivo)
        salida.puts "db:cargar_esquemas_solid: #{nombre} sin #{tabla}, cargado #{File.basename(archivo)}"
        nombre
      end
    end
  end
end

namespace :db do
  desc "Carga queue/cache/cable_schema.rb donde falta su tabla (base nueva, una sola base física)"
  task cargar_esquemas_solid: :load_config do
    EsquemasSolid.cargar_faltantes
  end
end

if Rake::Task.task_defined?("db:prepare")
  Rake::Task["db:prepare"].enhance { Rake::Task["db:cargar_esquemas_solid"].invoke }
end
