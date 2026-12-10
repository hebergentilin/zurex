# Google Calendar import: one connection per user (OAuth tokens, encrypted) and the events read from
# the user's main calendar, shown read-only in the Agenda.
class CreateGoogleCalendarConnectionsAndEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :google_calendar_connections do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :google_email
      t.text :access_token
      t.text :refresh_token, null: false
      t.datetime :access_token_expires_at
      t.string :calendar_id, null: false, default: "primary"
      t.datetime :last_synced_at
      t.string :last_error
      t.boolean :needs_reconnect, null: false, default: false
      t.timestamps
    end

    create_table :calendar_events do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :google_calendar_connection, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :google_event_id, null: false
      t.string :title, null: false
      t.string :location
      t.date :start_on, null: false
      t.date :end_on, null: false
      t.datetime :starts_at
      t.datetime :ends_at
      t.boolean :all_day, null: false, default: false
      t.string :html_link
      t.timestamps
    end
    add_index :calendar_events, %i[google_calendar_connection_id google_event_id], unique: true, name: "index_calendar_events_on_connection_and_google_id"
    add_index :calendar_events, %i[user_id start_on]
  end
end
