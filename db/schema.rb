# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_01_221000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "beneficiaries", force: :cascade do |t|
    t.bigint "policy_id", null: false
    t.string "name", null: false
    t.string "relationship", default: "Cônjuge", null: false
    t.decimal "percentage", precision: 5, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["policy_id"], name: "index_beneficiaries_on_policy_id"
  end

  create_table "clients", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.string "document_number"
    t.date "birth_date"
    t.string "phone"
    t.string "email"
    t.bigint "annual_income_cents", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "birth_date"], name: "index_clients_on_user_id_and_birth_date"
    t.index ["user_id", "name"], name: "index_clients_on_user_id_and_name"
    t.index ["user_id"], name: "index_clients_on_user_id"
  end

  create_table "coverages", force: :cascade do |t|
    t.bigint "policy_id", null: false
    t.string "name", null: false
    t.bigint "insured_amount_cents", default: 0, null: false
    t.string "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["policy_id"], name: "index_coverages_on_policy_id"
  end

  create_table "installments", force: :cascade do |t|
    t.bigint "policy_id", null: false
    t.integer "number", null: false
    t.date "due_date", null: false
    t.bigint "amount_cents", default: 0, null: false
    t.string "status", default: "pending", null: false
    t.date "paid_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["policy_id", "due_date"], name: "index_installments_on_policy_id_and_due_date"
    t.index ["policy_id", "number"], name: "index_installments_on_policy_id_and_number", unique: true
    t.index ["policy_id"], name: "index_installments_on_policy_id"
    t.index ["status", "due_date"], name: "index_installments_on_status_and_due_date"
  end

  create_table "policies", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "client_id", null: false
    t.string "policy_number"
    t.string "insurer", null: false
    t.string "product_name", null: false
    t.string "status", default: "active", null: false
    t.date "proposal_submitted_at"
    t.date "effective_from"
    t.date "effective_until"
    t.bigint "coverage_amount_cents", default: 0, null: false
    t.bigint "installment_amount_cents", default: 0, null: false
    t.string "payment_frequency", default: "monthly", null: false
    t.boolean "is_renewal", default: false, null: false
    t.decimal "commission_rate_override", precision: 5, scale: 2
    t.integer "health_score", default: 100, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_policies_on_client_id"
    t.index ["user_id", "effective_until"], name: "index_policies_on_user_id_and_effective_until"
    t.index ["user_id", "insurer"], name: "index_policies_on_user_id_and_insurer"
    t.index ["user_id", "status"], name: "index_policies_on_user_id_and_status"
    t.index ["user_id"], name: "index_policies_on_user_id"
  end

  create_table "policy_notes", force: :cascade do |t|
    t.bigint "policy_id", null: false
    t.bigint "user_id", null: false
    t.string "kind", default: "manual", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["policy_id", "created_at"], name: "index_policy_notes_on_policy_id_and_created_at"
    t.index ["policy_id"], name: "index_policy_notes_on_policy_id"
    t.index ["user_id"], name: "index_policy_notes_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", default: "Corretor Zurex", null: false
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.string "phone"
    t.decimal "first_year_commission_rate", precision: 5, scale: 2, default: "50.0", null: false
    t.decimal "renewal_commission_rate", precision: 5, scale: 2, default: "5.0", null: false
    t.decimal "protection_gap_multiple", precision: 5, scale: 2, default: "10.0", null: false
    t.string "theme_preference", default: "system", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "beneficiaries", "policies"
  add_foreign_key "clients", "users"
  add_foreign_key "coverages", "policies"
  add_foreign_key "installments", "policies"
  add_foreign_key "policies", "clients"
  add_foreign_key "policies", "users"
  add_foreign_key "policy_notes", "policies"
  add_foreign_key "policy_notes", "users"
  add_foreign_key "sessions", "users"
end
