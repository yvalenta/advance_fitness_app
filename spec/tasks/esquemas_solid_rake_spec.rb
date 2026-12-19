require "rails_helper"
require "rake"

# lib/tasks/esquemas_solid.rake — por qué existe, en su cabecera.
RSpec.describe "esquemas_solid.rake", type: :model do
  before(:all) do
    unless Rake::Task.task_defined?("db:cargar_esquemas_solid")
      Rake::Task.define_task(:load_config)
      load Rails.root.join("lib/tasks/esquemas_solid.rake")
    end
  end

  let(:salida) { StringIO.new }

  # Una configuración llamada "queue" que apunta a la base de test: la forma de
  # producción (varias bases lógicas sobre una física) sin tocar config/database.yml.
  let(:config_queue) do
    ActiveRecord::DatabaseConfigurations::HashConfig.new(
      "test", "queue", ActiveRecord::Base.connection_db_config.configuration_hash
    )
  end

  def con_queue(config)
    original = ActiveRecord::Base.configurations.method(:configs_for)
    allow(ActiveRecord::Base.configurations).to receive(:configs_for) do |**opciones|
      opciones[:name] == "queue" ? config : original.call(**opciones)
    end
  end

  it "en test no hay bases queue/cache/cable: no carga nada" do
    expect(ActiveRecord::Tasks::DatabaseTasks).not_to receive(:load_schema)
    expect(EsquemasSolid.cargar_faltantes(salida: salida)).to eq([])
  end

  it "si falta la tabla centinela, carga db/queue_schema.rb y lo dice" do
    con_queue(config_queue)
    stub_const("EsquemasSolid::CENTINELAS", { "queue" => "tabla_que_no_existe_#{SecureRandom.hex(4)}" })
    expect(ActiveRecord::Tasks::DatabaseTasks).to receive(:load_schema)
      .with(config_queue, :ruby, satisfy { |ruta| ruta.to_s.end_with?("db/queue_schema.rb") })

    expect(EsquemasSolid.cargar_faltantes(salida: salida)).to eq([ "queue" ])
    expect(salida.string).to include("cargado queue_schema.rb")
  end

  it "si la tabla centinela existe, no recrea nada (una base con datos queda intacta)" do
    con_queue(config_queue)
    stub_const("EsquemasSolid::CENTINELAS", { "queue" => "users" })
    expect(ActiveRecord::Tasks::DatabaseTasks).not_to receive(:load_schema)

    expect(EsquemasSolid.cargar_faltantes(salida: salida)).to eq([])
    expect(salida.string).to be_empty
  end

  it "la migración delta de la cola no revienta si todavía no existe solid_queue_jobs" do
    require Rails.root.join("db/queue_migrate/20260923200539_add_batches_to_solid_queue")
    conexion = ActiveRecord::Base.connection
    skip "la base de test ya tiene solid_queue_jobs" if conexion.table_exists?(:solid_queue_jobs)

    expect {
      ActiveRecord::Migration.suppress_messages { AddBatchesToSolidQueue.new.migrate(:up) }
    }.not_to raise_error
    expect(conexion.table_exists?(:solid_queue_batches)).to be(false)
  end
end
