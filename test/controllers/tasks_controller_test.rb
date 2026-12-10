require "test_helper"

class TasksControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:one)
  end

  test "calendar shows the month grid, today's tasks in the day panel and the overdue block" do
    get tasks_path(view: "calendar")
    assert_response :success

    today = Date.current
    assert_select "h1", "Agenda"
    assert_select "turbo-frame#agenda" do
      assert_select "a[id^=agenda_day_]", minimum: 28
      assert_select "a#agenda_day_#{today.iso8601}[aria-current=date]"
      assert_select "a#agenda_day_#{today.iso8601} span", text: /Revisão da carteira da Mariana/
      assert_select "#agenda_day_panel" do
        assert_select "a[href^=?][data-turbo-frame=modal_frame]", edit_task_path(tasks(:mariana_review)), text: "Revisão da carteira da Mariana"
        assert_select "p", text: /Cliente\s+Mariana/
        assert_select "p", text: /Apólice\s+Vida Inteira nº ZRX-1001/
        assert_select "p", text: /Estimativa 1 h/
      end
      assert_select "#agenda_overdue", text: /Ligar para a Juliana/
    end
    assert_select "body", text: /Tarefa do outro corretor/, count: 0
  end

  test "picking a day and another month" do
    day = Date.current.next_month.beginning_of_month + 4
    get tasks_path(view: "calendar", month: day.strftime("%Y-%m"), day: day.iso8601)
    assert_response :success
    assert_select "a#agenda_day_#{day.iso8601}[aria-current=date]"
    assert_select "#agenda_day_panel", text: /Nada marcado para este dia/

    get tasks_path(view: "calendar", month: "lixo", day: "2026-99-99")
    assert_response :success
  end

  test "list filters by situation, type and search, and the view choice is remembered" do
    get tasks_path(view: "list")
    assert_response :success
    assert_select "table#tasks_table tbody tr", 2 # open ones: review and the lead call
    assert_select "nav a[aria-current=page]", text: "Abertas · 2"
    assert_select "nav a", text: "Atrasadas · 1"
    assert_select "nav a", text: "Concluídas · 1"
    assert_select "tr#row_task_#{tasks(:lead_call).id}" do
      assert_select "td", text: /Lead\s+Juliana Alves · Lead/
      assert_select "span", text: "Atrasada"
      assert_select "form[action^=?] button[aria-label=?]", task_path(tasks(:lead_call)), "Excluir Ligar para a Juliana"
    end

    get tasks_path(filter: "completed")
    assert_select "table#tasks_table tbody tr", 1
    assert_select "tbody", text: /Conferir comissões/
    assert_select "tbody", text: /Tarefa interna/

    get tasks_path(filter: "all", q: "mariana")
    assert_select "table#tasks_table tbody tr", 1

    get tasks_path(filter: "all", kind: "call")
    assert_select "table#tasks_table tbody tr", 1
    assert_select "tbody", text: /Ligar para a Juliana/
  end

  test "new opens in the modal, prefilled from a client, a deal or a policy" do
    get new_task_path(client_id: clients(:mariana).id, return_to: client_path(clients(:mariana))), headers: { "Turbo-Frame" => "modal_frame" }
    assert_response :success
    assert_select "turbo-frame#modal_frame [role=dialog]" do
      assert_select "h2", "Nova tarefa"
      assert_select "select#task_related option[selected][value=?]", "client:#{clients(:mariana).id}"
      assert_select "select#task_related optgroup[label=?] option", "Leads e oportunidades do Funil de Vendas", 2
      assert_select "select#task_policy_id option[data-client-id=?]", clients(:mariana).id.to_s
      assert_select "input[name=return_to][value=?]", client_path(clients(:mariana))
      assert_select "input#task_all_day[checked]"
      assert_select "form[data-turbo-frame=_top][data-controller=task-form]"
    end

    get new_task_path(deal_id: deals(:lead_one).id)
    assert_select "select#task_related option[selected][value=?]", "deal:#{deals(:lead_one).id}"

    get new_task_path(policy_id: policies(:overdue_policy).id)
    assert_select "select#task_related option[selected][value=?]", "client:#{clients(:eduardo).id}"
    assert_select "select#task_policy_id option[selected][value=?]", policies(:overdue_policy).id.to_s

    # Someone else's client is ignored.
    get new_task_path(client_id: clients(:other_broker_client).id)
    assert_select "select#task_related option[selected]", count: 0
  end

  test "creating a task goes back to where it was opened; errors come back in the modal" do
    assert_no_difference("Task.count") do
      post tasks_path, params: { task: { title: "", due_on: "" }, return_to: tasks_path }, as: :turbo_stream
    end
    assert_response :unprocessable_entity
    assert_match '<turbo-stream action="replace" target="modal_frame">', response.body
    assert_match "Título não pode ficar em branco", response.body

    assert_difference("Task.count", 1) do
      post tasks_path, params: {
        return_to: client_path(clients(:mariana)),
        task: {
          title: "Vistoria do imóvel", kind: "visit", status: "pending", priority: "high",
          related: "client:#{clients(:mariana).id}", policy_id: policies(:healthy_active).id,
          all_day: "0", start_on: "2026-12-11", start_time: "14:00", due_on: "2026-12-11", due_time: "16:00",
          estimate_hours: "2", estimate_mins: "0", reminder_minutes: "60", recurrence: "none", notes: "Levar o checklist"
        }
      }
    end
    assert_redirected_to client_path(clients(:mariana))
    task = Task.order(:id).last
    assert_equal [ users(:one), clients(:mariana), policies(:healthy_active), 120, "14:00", "16:00", Time.zone.local(2026, 12, 11, 13, 0) ],
      [ task.user, task.client, task.policy, task.estimate_minutes, task.start_time.strftime("%H:%M"), task.due_time.strftime("%H:%M"), task.remind_at ]
    assert_equal "Tarefa \"Vistoria do imóvel\" criada para 11/12.", flash[:notice]

    # A return_to outside the app falls back to the Agenda.
    post tasks_path, params: { return_to: "https://evil.example/x", task: { title: "Interna", due_on: Date.current.iso8601 } }
    assert_redirected_to tasks_path
    assert_nil Task.order(:id).last.client_id
  end

  test "someone else's records cannot be linked" do
    assert_no_difference("Task.count") do
      post tasks_path, params: { task: { title: "X", due_on: Date.current.iso8601, related: "client:#{clients(:other_broker_client).id}" } }, as: :turbo_stream
    end
    assert_response :unprocessable_entity
  end

  test "editing, toggling and deleting" do
    task = tasks(:lead_call)

    get edit_task_path(task, return_to: deals_path), headers: { "Turbo-Frame" => "modal_frame" }
    assert_select "turbo-frame#modal_frame" do
      assert_select "h2", "Editar tarefa"
      assert_select "input#task_title[value=?]", "Ligar para a Juliana"
      assert_select "a[data-turbo-method=delete][href^=?]", task_path(task), text: "Excluir tarefa"
    end

    patch task_path(task), params: { return_to: deals_path, task: { title: "Ligar para a Juliana Alves", status: "in_progress", all_day: "0", due_time: "09:30" } }
    assert_redirected_to deals_path
    assert_equal [ "Ligar para a Juliana Alves", "in_progress", "09:30" ], [ task.reload.title, task.status, task.due_time.strftime("%H:%M") ]

    patch task_path(task), params: { task: { start_on: (task.due_on + 3).iso8601 } }, as: :turbo_stream
    assert_response :unprocessable_entity

    patch toggle_task_path(task, return_to: tasks_path(view: "list"))
    assert_redirected_to tasks_path(view: "list")
    assert task.reload.completed?

    assert_difference("Task.count", -1) do
      delete task_path(task, return_to: tasks_path)
    end
    assert_redirected_to tasks_path
  end

  test "tasks of other users are not reachable" do
    get edit_task_path(tasks(:other_broker_task))
    assert_response :not_found
    patch toggle_task_path(tasks(:other_broker_task))
    assert_response :not_found
    assert tasks(:other_broker_task).reload.pending?
  end

  test "sidebar shows the Agenda with today's and late tasks counted" do
    get tasks_path
    assert_select "#app_sidebar a[title=Agenda][aria-current=page]", text: /2/
  end

  test "client page lists the client's tasks with a shortcut to a new one" do
    get client_path(clients(:mariana))
    assert_select "#client_tasks" do
      assert_select "a[href^=?][data-turbo-frame=modal_frame]", new_task_path(client_id: clients(:mariana).id), text: "+ Nova tarefa"
      assert_select "a", text: "Revisão da carteira da Mariana"
    end
  end

  test "reminders go out once by e-mail" do
    task = tasks(:mariana_review)
    task.update!(reminder_minutes: 15)

    assert_enqueued_emails 1 do
      Tasks::SendRemindersJob.perform_now(task.remind_at + 1.minute)
    end
    assert task.reload.reminded_at
    assert_no_enqueued_emails { Tasks::SendRemindersJob.perform_now(task.remind_at + 2.minutes) }

    mail = TaskMailer.reminder(task)
    assert_equal [ users(:one).email_address ], mail.to
    assert_match "Revisão da carteira da Mariana", mail.subject
    assert_match "Apólice: Vida Inteira nº ZRX-1001", mail.text_part.body.to_s
  end
end
