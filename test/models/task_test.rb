require "test_helper"

class TaskTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
  end

  test "overdue, due today and completion toggle" do
    task = @user.tasks.create!(title: "Enviar comparativo", kind: "whatsapp", client: clients(:mariana), due_on: Date.current - 1.day)
    assert task.overdue?
    assert_equal "WhatsApp", task.kind_label
    assert_equal "A fazer", task.status_label
    assert_includes Task.overdue, task

    task.toggle_completion!
    assert task.completed?
    assert task.completed_at
    assert_not task.overdue?

    task.toggle_completion!
    assert task.pending?
    assert_nil task.completed_at

    today = @user.tasks.create!(title: "Hoje", due_on: Date.current, due_time: "23:59")
    assert today.due_today?
    assert_not today.overdue?
    assert_includes Task.due_today, today
  end

  test "a passed due time on the due day makes the task overdue" do
    now = Time.zone.local(2026, 12, 10, 15, 0)
    task = @user.tasks.create!(title: "Ligar", due_on: now.to_date, due_time: "14:00")

    assert task.overdue?(now)
    assert_includes Task.overdue(now), task
    assert_not task.overdue?(now.change(hour: 13))
    assert_not_includes Task.overdue(now.change(hour: 13)), task
  end

  test "times are wall-clock times and all day clears them" do
    task = @user.tasks.create!(title: "Reunião", due_on: Date.new(2026, 12, 10), start_on: Date.new(2026, 12, 10), start_time: "10:00", due_time: "11:30")
    task.reload
    assert_equal "10:00", task.time_label
    assert_equal "10/12 11:30", task.due_label
    assert_not task.all_day?
    assert_equal Time.zone.local(2026, 12, 10, 11, 30), task.due_at

    task.update!(all_day: "1")
    assert_nil task.reload.start_time
    assert_nil task.due_time
    assert task.all_day?
    assert_equal "Dia todo", task.time_label
  end

  test "calendar day is the start day, or the due day without a start" do
    task = @user.tasks.build(title: "Vistoria", due_on: Date.new(2026, 12, 15))
    assert_equal Date.new(2026, 12, 15), task.calendar_on
    task.start_on = Date.new(2026, 12, 11)
    assert_equal Date.new(2026, 12, 11), task.calendar_on
  end

  test "start must not come after the due date" do
    task = @user.tasks.build(title: "X", start_on: Date.current + 2, due_on: Date.current)
    assert_not task.valid?
    assert task.errors.of_kind?(:start_on, :invalid) || task.errors[:start_on].any?
  end

  test "estimate from hours and minutes, with labels" do
    task = @user.tasks.build(title: "X", due_on: Date.current, estimate_hours: "1", estimate_mins: "30")
    assert_equal 90, task.estimate_minutes
    assert_equal "1 h 30", task.estimate_label
    assert_equal [ 1, 30 ], [ task.estimate_hours, task.estimate_mins ]

    task.estimate_minutes = 45
    assert_equal "45 min", task.estimate_label
    task.estimate_minutes = 120
    assert_equal "2 h", task.estimate_label

    task.assign_attributes(estimate_hours: "", estimate_mins: "")
    assert_nil task.estimate_minutes
  end

  test "related picks a client or a deal, and a policy brings its client" do
    task = @user.tasks.build(title: "X", due_on: Date.current, related: "deal:#{deals(:lead_one).id}")
    assert_equal deals(:lead_one), task.deal
    assert_nil task.client_id
    assert_equal "deal:#{deals(:lead_one).id}", task.related
    assert_equal [ [ "Lead", "Juliana Alves · Lead" ] ], task.relation_lines

    task.related = "client:#{clients(:mariana).id}"
    assert_nil task.deal_id
    assert_equal clients(:mariana), task.client

    task.related = ""
    task.policy = policies(:overdue_policy)
    assert task.valid?
    assert_equal clients(:eduardo), task.client
    assert_equal [ "Cliente", "Eduardo Almeida" ], task.relation_lines.first
  end

  test "links must belong to the owner and the policy must match the client" do
    task = @user.tasks.build(title: "X", due_on: Date.current, client: clients(:other_broker_client))
    assert_not task.valid?
    assert task.errors[:client].any?

    task = @user.tasks.build(title: "X", due_on: Date.current, deal: deals(:broker_lead))
    assert_not task.valid?
    assert task.errors[:deal].any?

    task = @user.tasks.build(title: "X", due_on: Date.current, client: clients(:mariana), policy: policies(:overdue_policy))
    assert_not task.valid?
    assert task.errors[:policy].any?

    task = @user.tasks.build(title: "X", due_on: Date.current, deal: deals(:lead_one), policy: policies(:healthy_active))
    assert_not task.valid?
    assert task.errors[:policy].any?

    task = @user.tasks.build(title: "X", due_on: Date.current, client: clients(:mariana), deal: deals(:lead_one))
    assert_not task.valid?
    assert task.errors[:base].any?
  end

  test "reminder time follows the start, and all-day tasks remind at 8h" do
    task = @user.tasks.create!(title: "Reunião", start_on: Date.new(2026, 12, 20), start_time: "10:00",
      due_on: Date.new(2026, 12, 20), due_time: "11:00", reminder_minutes: 30)
    assert_equal Time.zone.local(2026, 12, 20, 9, 30), task.remind_at

    task.update!(reminder_minutes: 1440, all_day: "1")
    assert_equal Time.zone.local(2026, 12, 19, 8, 0), task.remind_at

    task.update!(reminder_minutes: nil)
    assert_nil task.remind_at
  end

  test "completing a repeating task creates the next one, only once" do
    task = @user.tasks.create!(title: "Conferir comissões", due_on: Date.new(2026, 12, 31), start_on: Date.new(2026, 12, 30),
      recurrence: "monthly", client: clients(:mariana), estimate_minutes: 90)

    assert_difference("Task.count", 1) { task.toggle_completion! }
    following = @user.tasks.order(:id).last
    assert_equal [ Date.new(2027, 1, 31), Date.new(2027, 1, 30), "pending", "monthly", 90, clients(:mariana) ],
      [ following.due_on, following.start_on, following.status, following.recurrence, following.estimate_minutes, following.client ]

    task.toggle_completion!
    assert_no_difference("Task.count") { task.toggle_completion! }
  end

  test "deleting a deal keeps its tasks as internal ones; deleting a policy unlinks it" do
    task = tasks(:lead_call)
    deals(:lead_one).destroy!
    assert_nil task.reload.deal_id

    review = tasks(:mariana_review)
    policies(:healthy_active).destroy!
    assert_nil review.reload.policy_id
    assert_equal clients(:mariana), review.client
  end
end
