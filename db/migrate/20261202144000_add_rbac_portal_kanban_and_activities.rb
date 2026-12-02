class AddRbacPortalKanbanAndActivities < ActiveRecord::Migration[8.1]
  def change
    create_table :roles do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.string :description
      t.boolean :system_role, null: false, default: true

      t.timestamps
    end
    add_index :roles, :key, unique: true

    create_table :permissions do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.string :category, null: false

      t.timestamps
    end
    add_index :permissions, :key, unique: true

    create_table :role_permissions do |t|
      t.references :role, null: false, foreign_key: true
      t.references :permission, null: false, foreign_key: true

      t.timestamps
    end
    add_index :role_permissions, [ :role_id, :permission_id ], unique: true

    add_reference :users, :role, null: true, foreign_key: true
    add_reference :users, :client, null: true, foreign_key: true, index: false
    add_index :users, :client_id, unique: true, where: "client_id IS NOT NULL", name: "index_users_on_unique_client_id"
    add_column :users, :active, :boolean, null: false, default: true
    add_column :users, :deactivates_on, :date
    add_index :users, [ :active, :deactivates_on ]

    reversible do |dir|
      dir.up do
        Rbac::Synchronizer.call!
        admin_role = Role.find_by!(key: "admin")
        broker_role = Role.find_by!(key: "broker")
        first_user = User.order(:id).first
        first_user&.update_column(:role_id, admin_role.id)
        User.where(role_id: nil).update_all(role_id: broker_role.id)
      end
    end

    change_column_null :users, :role_id, false

    add_column :policies, :shared_with_client, :boolean, null: false, default: false
    add_column :policies, :anniversary_stage, :string, null: false, default: "upcoming"
    add_column :policies, :anniversary_target_year, :integer
    add_column :policies, :anniversary_stage_updated_at, :datetime
    add_index :policies, [ :client_id, :shared_with_client ]
    add_index :policies, [ :user_id, :anniversary_stage ]

    create_table :client_registration_links do |t|
      t.references :user, null: false, foreign_key: true
      t.references :client, null: true, foreign_key: true
      t.string :token, null: false
      t.string :kind, null: false, default: "self_signup"
      t.string :label
      t.boolean :active, null: false, default: true
      t.datetime :expires_at, null: false
      t.date :portal_access_deactivates_on
      t.integer :max_uses
      t.integer :uses_count, null: false, default: 0
      t.datetime :last_used_at

      t.timestamps
    end
    add_index :client_registration_links, :token, unique: true

    create_table :client_activities do |t|
      t.references :client, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.references :policy, null: true, foreign_key: true
      t.string :title, null: false
      t.string :kind, null: false, default: "call"
      t.date :due_on
      t.string :status, null: false, default: "pending"
      t.datetime :completed_at
      t.text :notes

      t.timestamps
    end
    add_index :client_activities, [ :client_id, :status, :due_on ]
  end
end
