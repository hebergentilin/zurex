# CRM: configurable funnels (Renovações, Vendas) with colored, ordered stages, and the
# sales-funnel deals. Policies move from the fixed `anniversary_stage` enum to a stage row;
# the five existing renewal stages are created with the same names and order, so every
# policy keeps its column.
class CreateCrmPipelinesStagesAndDeals < ActiveRecord::Migration[8.1]
  # Snapshot of the defaults at the time of this migration (the app's live defaults live in CrmPipeline).
  RENEWAL_STAGES = [
    [ "upcoming", "Próximos Aniversários", "#64748B", "open" ],
    [ "analyzing", "Em Análise", "#6366F1", "open" ],
    [ "contacted", "Contato Feito", "#0EA5E9", "open" ],
    [ "proposal", "Revisão / Proposta", "#F59E0B", "open" ],
    [ "completed", "Concluído", "#10B981", "won" ]
  ].freeze

  SALES_STAGES = [
    [ "Lead", "#64748B", "open" ],
    [ "Qualificação", "#6366F1", "open" ],
    [ "Cotação", "#0EA5E9", "open" ],
    [ "Proposta enviada", "#F59E0B", "open" ],
    [ "Ganho", "#10B981", "won" ],
    [ "Perdido", "#F43F5E", "lost" ]
  ].freeze

  def up
    create_table :crm_pipelines do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :crm_pipelines, :key, unique: true

    create_table :crm_stages do |t|
      t.references :crm_pipeline, null: false, foreign_key: true
      t.string :name, null: false
      t.string :color, null: false, default: "#64748B"
      t.integer :position, null: false, default: 0
      t.string :outcome, null: false, default: "open"
      t.timestamps
    end
    add_index :crm_stages, [ :crm_pipeline_id, :position ]

    create_table :deals do |t|
      t.references :user, null: false, foreign_key: true
      t.references :crm_stage, null: false, foreign_key: true
      t.references :client, null: true, foreign_key: true
      t.string :title, null: false
      t.string :contact_name
      t.string :contact_phone
      t.string :contact_email
      t.string :product_interest
      t.bigint :estimated_premium_cents, null: false, default: 0
      t.date :expected_close_on
      t.datetime :closed_at
      t.text :notes
      t.timestamps
    end
    add_index :deals, [ :user_id, :crm_stage_id ]

    add_reference :policies, :crm_stage, null: true, foreign_key: true

    now = connection.quote(Time.current)
    renewals_id = insert_pipeline("renewals", "Renovações", 1, now)
    sales_id = insert_pipeline("sales", "Vendas", 2, now)

    RENEWAL_STAGES.each_with_index do |(legacy_key, name, color, outcome), index|
      stage_id = insert_stage(renewals_id, name, color, outcome, index + 1, now)
      execute "UPDATE policies SET crm_stage_id = #{stage_id} WHERE anniversary_stage = #{connection.quote(legacy_key)}"
    end
    SALES_STAGES.each_with_index do |(name, color, outcome), index|
      insert_stage(sales_id, name, color, outcome, index + 1, now)
    end

    remove_index :policies, name: "index_policies_on_user_id_and_anniversary_stage"
    remove_column :policies, :anniversary_stage

    # New permissions (crm.manage, deals.manage) for the existing roles.
    Rbac::Synchronizer.call!
  end

  def down
    add_column :policies, :anniversary_stage, :string, null: false, default: "upcoming"
    add_index :policies, [ :user_id, :anniversary_stage ]
    RENEWAL_STAGES.each do |legacy_key, name, *|
      execute <<~SQL
        UPDATE policies SET anniversary_stage = #{connection.quote(legacy_key)}
        FROM crm_stages WHERE crm_stages.id = policies.crm_stage_id AND crm_stages.name = #{connection.quote(name)}
      SQL
    end
    remove_reference :policies, :crm_stage, foreign_key: true
    drop_table :deals
    drop_table :crm_stages
    drop_table :crm_pipelines
  end

  private

  def insert_pipeline(key, name, position, now)
    select_value(<<~SQL)
      INSERT INTO crm_pipelines (key, name, position, created_at, updated_at)
      VALUES (#{connection.quote(key)}, #{connection.quote(name)}, #{position}, #{now}, #{now}) RETURNING id
    SQL
  end

  def insert_stage(pipeline_id, name, color, outcome, position, now)
    select_value(<<~SQL)
      INSERT INTO crm_stages (crm_pipeline_id, name, color, outcome, position, created_at, updated_at)
      VALUES (#{pipeline_id}, #{connection.quote(name)}, #{connection.quote(color)}, #{connection.quote(outcome)}, #{position}, #{now}, #{now}) RETURNING id
    SQL
  end
end
