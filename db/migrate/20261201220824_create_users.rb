class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, null: false, default: "Corretor Zurex"
      t.string :email_address, null: false
      t.string :password_digest, null: false
      t.string :phone
      t.decimal :first_year_commission_rate, precision: 5, scale: 2, null: false, default: 50.0
      t.decimal :renewal_commission_rate, precision: 5, scale: 2, null: false, default: 5.0
      t.decimal :protection_gap_multiple, precision: 5, scale: 2, null: false, default: 10.0
      t.string :theme_preference, null: false, default: "system"

      t.timestamps
    end
    add_index :users, :email_address, unique: true
  end
end
