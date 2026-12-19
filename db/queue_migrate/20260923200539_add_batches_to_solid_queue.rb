class AddBatchesToSolidQueue < ActiveRecord::Migration[7.1]
  def change
    # Base nueva: en producción las cuatro bases lógicas comparten UNA física y
    # su schema_migrations, así que db:prepare da la base "queue" por creada y
    # corre esto ANTES de cargar el esquema base — no hay solid_queue_jobs que
    # alterar y el arranque reventaba (medido el 2026-12-18 en el ensayo del
    # homelab). No se hace nada: db:cargar_esquemas_solid (lib/tasks/
    # esquemas_solid.rake) carga después db/queue_schema.rb, que ya trae todo
    # lo de abajo. En una base existente la tabla está y esto sigue igual.
    return unless table_exists?(:solid_queue_jobs)

    # Fresh installs create all of this with the base schema, so skip
    # anything that already exists
    add_column :solid_queue_jobs, :batch_id, :bigint, if_not_exists: true
    add_index :solid_queue_jobs, :batch_id, if_not_exists: true

    create_table :solid_queue_batches, if_not_exists: true do |t|
      t.string :active_job_batch_id
      t.string :description
      t.text :on_finish
      t.text :on_success
      t.text :on_failure
      t.text :metadata
      t.integer :total_jobs, default: 0, null: false
      t.integer :completed_jobs, default: 0, null: false
      t.integer :failed_jobs, default: 0, null: false
      t.datetime :enqueued_at
      t.datetime :finished_at
      t.datetime :failed_at
      t.datetime :created_at, null: false
      t.datetime :updated_at, null: false

      t.index :active_job_batch_id, unique: true
      t.index :finished_at
    end

    create_table :solid_queue_batch_executions, if_not_exists: true do |t|
      t.bigint :job_id, null: false
      t.bigint :batch_id, null: false
      t.datetime :created_at, null: false

      t.index :job_id, unique: true
      t.index :batch_id
      t.foreign_key :solid_queue_batches, column: :batch_id, on_delete: :cascade
      t.foreign_key :solid_queue_jobs, column: :job_id, on_delete: :cascade
    end
  end
end
