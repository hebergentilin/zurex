# Client follow-ups (client_activities) become the Agenda's tasks: they can also point to a lead
# (a deal) or to nothing (internal tasks), and gain a start, a due time, an estimate, a priority,
# an e-mail reminder and a repeat rule. Existing follow-ups keep their data.
class TurnClientActivitiesIntoTasks < ActiveRecord::Migration[8.1]
  def up
    rename_table :client_activities, :tasks
    change_column_null :tasks, :client_id, true
    add_reference :tasks, :deal, foreign_key: true

    change_table :tasks, bulk: true do |t|
      t.string :priority, null: false, default: "medium"
      t.date :start_on
      t.time :start_time
      t.time :due_time
      t.integer :estimate_minutes
      t.integer :reminder_minutes
      t.datetime :remind_at
      t.datetime :reminded_at
      t.string :recurrence, null: false, default: "none"
    end

    execute "UPDATE tasks SET due_on = (created_at AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')::date WHERE due_on IS NULL"
    change_column_null :tasks, :due_on, false

    add_index :tasks, %i[user_id status due_on]
    add_index :tasks, %i[user_id start_on]
    add_index :tasks, :remind_at, where: "reminded_at IS NULL"
  end

  def down
    execute "DELETE FROM tasks WHERE client_id IS NULL"

    remove_index :tasks, :remind_at
    remove_index :tasks, %i[user_id start_on]
    remove_index :tasks, %i[user_id status due_on]
    change_column_null :tasks, :due_on, true
    execute "UPDATE tasks SET status = 'pending' WHERE status NOT IN ('pending', 'completed')"
    execute "UPDATE tasks SET kind = 'call' WHERE kind NOT IN ('call', 'whatsapp', 'meeting', 'email', 'review', 'post_sale')"

    change_table :tasks, bulk: true do |t|
      t.remove :priority, :start_on, :start_time, :due_time, :estimate_minutes, :reminder_minutes,
        :remind_at, :reminded_at, :recurrence
    end

    remove_reference :tasks, :deal, foreign_key: true
    change_column_null :tasks, :client_id, false
    rename_table :tasks, :client_activities
  end
end
