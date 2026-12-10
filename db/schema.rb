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

ActiveRecord::Schema[8.1].define(version: 2026_12_11_120000) do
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

  create_table "calendar_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "google_calendar_connection_id", null: false
    t.string "google_event_id", null: false
    t.string "title", null: false
    t.string "location"
    t.date "start_on", null: false
    t.date "end_on", null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.boolean "all_day", default: false, null: false
    t.string "html_link"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["google_calendar_connection_id", "google_event_id"], name: "index_calendar_events_on_connection_and_google_id", unique: true
    t.index ["user_id", "start_on"], name: "index_calendar_events_on_user_id_and_start_on"
  end

  create_table "client_registration_links", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "client_id"
    t.string "token", null: false
    t.string "kind", default: "self_signup", null: false
    t.string "label"
    t.boolean "active", default: true, null: false
    t.datetime "expires_at", null: false
    t.date "portal_access_deactivates_on"
    t.integer "max_uses"
    t.integer "uses_count", default: 0, null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_client_registration_links_on_client_id"
    t.index ["token"], name: "index_client_registration_links_on_token", unique: true
    t.index ["user_id"], name: "index_client_registration_links_on_user_id"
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

  create_table "crm_pipelines", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_crm_pipelines_on_key", unique: true
  end

  create_table "crm_stages", force: :cascade do |t|
    t.bigint "crm_pipeline_id", null: false
    t.string "name", null: false
    t.string "color", default: "#64748B", null: false
    t.integer "position", default: 0, null: false
    t.string "outcome", default: "open", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["crm_pipeline_id", "position"], name: "index_crm_stages_on_crm_pipeline_id_and_position"
    t.index ["crm_pipeline_id"], name: "index_crm_stages_on_crm_pipeline_id"
  end

  create_table "deals", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "crm_stage_id", null: false
    t.bigint "client_id"
    t.string "title", null: false
    t.string "contact_name"
    t.string "contact_phone"
    t.string "contact_email"
    t.string "product_interest"
    t.bigint "estimated_premium_cents", default: 0, null: false
    t.date "expected_close_on"
    t.datetime "closed_at"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_deals_on_client_id"
    t.index ["crm_stage_id"], name: "index_deals_on_crm_stage_id"
    t.index ["user_id", "crm_stage_id"], name: "index_deals_on_user_id_and_crm_stage_id"
    t.index ["user_id"], name: "index_deals_on_user_id"
  end

  create_table "google_calendar_connections", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "google_email"
    t.text "access_token"
    t.text "refresh_token", null: false
    t.datetime "access_token_expires_at"
    t.string "calendar_id", default: "primary", null: false
    t.datetime "last_synced_at"
    t.string "last_error"
    t.boolean "needs_reconnect", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_google_calendar_connections_on_user_id", unique: true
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

  create_table "permissions", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.string "category", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_permissions_on_key", unique: true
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
    t.boolean "shared_with_client", default: false, null: false
    t.integer "anniversary_target_year"
    t.datetime "anniversary_stage_updated_at"
    t.bigint "crm_stage_id"
    t.index ["client_id", "shared_with_client"], name: "index_policies_on_client_id_and_shared_with_client"
    t.index ["client_id"], name: "index_policies_on_client_id"
    t.index ["crm_stage_id"], name: "index_policies_on_crm_stage_id"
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

  create_table "role_permissions", force: :cascade do |t|
    t.bigint "role_id", null: false
    t.bigint "permission_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["permission_id"], name: "index_role_permissions_on_permission_id"
    t.index ["role_id", "permission_id"], name: "index_role_permissions_on_role_id_and_permission_id", unique: true
    t.index ["role_id"], name: "index_role_permissions_on_role_id"
  end

  create_table "roles", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.string "description"
    t.boolean "system_role", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_roles_on_key", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "tasks", force: :cascade do |t|
    t.bigint "client_id"
    t.bigint "user_id", null: false
    t.bigint "policy_id"
    t.string "title", null: false
    t.string "kind", default: "call", null: false
    t.date "due_on", null: false
    t.string "status", default: "pending", null: false
    t.datetime "completed_at"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "deal_id"
    t.string "priority", default: "medium", null: false
    t.date "start_on"
    t.time "start_time"
    t.time "due_time"
    t.integer "estimate_minutes"
    t.integer "reminder_minutes"
    t.datetime "remind_at"
    t.datetime "reminded_at"
    t.string "recurrence", default: "none", null: false
    t.index ["client_id", "status", "due_on"], name: "index_tasks_on_client_id_and_status_and_due_on"
    t.index ["client_id"], name: "index_tasks_on_client_id"
    t.index ["deal_id"], name: "index_tasks_on_deal_id"
    t.index ["policy_id"], name: "index_tasks_on_policy_id"
    t.index ["remind_at"], name: "index_tasks_on_remind_at", where: "(reminded_at IS NULL)"
    t.index ["user_id", "start_on"], name: "index_tasks_on_user_id_and_start_on"
    t.index ["user_id", "status", "due_on"], name: "index_tasks_on_user_id_and_status_and_due_on"
    t.index ["user_id"], name: "index_tasks_on_user_id"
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
    t.bigint "role_id", null: false
    t.bigint "client_id"
    t.boolean "active", default: true, null: false
    t.date "deactivates_on"
    t.index ["active", "deactivates_on"], name: "index_users_on_active_and_deactivates_on"
    t.index ["client_id"], name: "index_users_on_unique_client_id", unique: true, where: "(client_id IS NOT NULL)"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
    t.index ["role_id"], name: "index_users_on_role_id"
  end

  add_foreign_key "beneficiaries", "policies"
  add_foreign_key "calendar_events", "google_calendar_connections", on_delete: :cascade
  add_foreign_key "calendar_events", "users"
  add_foreign_key "client_registration_links", "clients"
  add_foreign_key "client_registration_links", "users"
  add_foreign_key "clients", "users"
  add_foreign_key "coverages", "policies"
  add_foreign_key "crm_stages", "crm_pipelines"
  add_foreign_key "deals", "clients"
  add_foreign_key "deals", "crm_stages"
  add_foreign_key "deals", "users"
  add_foreign_key "google_calendar_connections", "users"
  add_foreign_key "installments", "policies"
  add_foreign_key "policies", "clients"
  add_foreign_key "policies", "crm_stages"
  add_foreign_key "policies", "users"
  add_foreign_key "policy_notes", "policies"
  add_foreign_key "policy_notes", "users"
  add_foreign_key "role_permissions", "permissions"
  add_foreign_key "role_permissions", "roles"
  add_foreign_key "sessions", "users"
  add_foreign_key "tasks", "clients"
  add_foreign_key "tasks", "deals"
  add_foreign_key "tasks", "policies"
  add_foreign_key "tasks", "users"
  add_foreign_key "users", "clients"
  add_foreign_key "users", "roles"
end
