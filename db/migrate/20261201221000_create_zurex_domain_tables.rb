class CreateZurexDomainTables < ActiveRecord::Migration[8.1]
  def change
    create_table :clients do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :document_number
      t.date :birth_date
      t.string :phone
      t.string :email
      t.bigint :annual_income_cents, null: false, default: 0
      t.text :notes

      t.timestamps
    end
    add_index :clients, [ :user_id, :name ]
    add_index :clients, [ :user_id, :birth_date ]

    create_table :policies do |t|
      t.references :user, null: false, foreign_key: true
      t.references :client, null: false, foreign_key: true
      t.string :policy_number
      t.string :insurer, null: false
      t.string :product_name, null: false
      t.string :status, null: false, default: "active"
      t.date :proposal_submitted_at
      t.date :effective_from
      t.date :effective_until
      t.bigint :coverage_amount_cents, null: false, default: 0
      t.bigint :installment_amount_cents, null: false, default: 0
      t.string :payment_frequency, null: false, default: "monthly"
      t.boolean :is_renewal, null: false, default: false
      t.decimal :commission_rate_override, precision: 5, scale: 2
      t.integer :health_score, null: false, default: 100

      t.timestamps
    end
    add_index :policies, [ :user_id, :status ]
    add_index :policies, [ :user_id, :insurer ]
    add_index :policies, [ :user_id, :effective_until ]

    create_table :beneficiaries do |t|
      t.references :policy, null: false, foreign_key: true
      t.string :name, null: false
      t.string :relationship, null: false, default: "Cônjuge"
      t.decimal :percentage, precision: 5, scale: 2, null: false

      t.timestamps
    end

    create_table :coverages do |t|
      t.references :policy, null: false, foreign_key: true
      t.string :name, null: false
      t.bigint :insured_amount_cents, null: false, default: 0
      t.string :notes

      t.timestamps
    end

    create_table :installments do |t|
      t.references :policy, null: false, foreign_key: true
      t.integer :number, null: false
      t.date :due_date, null: false
      t.bigint :amount_cents, null: false, default: 0
      t.string :status, null: false, default: "pending"
      t.date :paid_on

      t.timestamps
    end
    add_index :installments, [ :policy_id, :number ], unique: true
    add_index :installments, [ :policy_id, :due_date ]
    add_index :installments, [ :status, :due_date ]

    create_table :policy_notes do |t|
      t.references :policy, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :kind, null: false, default: "manual"
      t.text :body, null: false

      t.timestamps
    end
    add_index :policy_notes, [ :policy_id, :created_at ]
  end
end
