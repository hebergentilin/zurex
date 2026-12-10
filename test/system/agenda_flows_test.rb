require "application_system_test_case"

class AgendaFlowsTest < ApplicationSystemTestCase
  include GoogleCalendarTestHelper

  SCREENSHOT_DIR = Rails.root.join("tmp/walkthrough_shots")

  test "imported Google events show read-only in the Agenda and can be hidden; the profile shows the connection" do
    with_google_configured do
      connection = connect_google!(users(:one), last_synced_at: 3.minutes.ago)
      today = Date.current
      connection.events.create!(user: users(:one), google_event_id: "a", title: "Almoço com a seguradora", start_on: today, end_on: today,
        starts_at: today.in_time_zone.change(hour: 12, min: 30), ends_at: today.in_time_zone.change(hour: 14), location: "Centro",
        html_link: "https://www.google.com/calendar/event?eid=a")
      connection.events.create!(user: users(:one), google_event_id: "b", title: "Férias da equipe", start_on: today + 1, end_on: today + 3, all_day: true)

      visit new_session_path
      fill_in "E-mail", with: users(:one).email_address
      fill_in "Senha", with: "password"
      click_button "Entrar na Carteira"
      assert_text "CAPITAL SOB PROTEÇÃO"
      visit tasks_path(view: "calendar", google: "1")
      assert_selector "h1", text: "Agenda"

      within("#agenda_day_panel") do
        assert_text "Almoço com a seguradora"
        assert_text "12:30–14:00 · Google Agenda, só leitura"
      end
      assert_selector "#agenda_day_#{(today + 2).iso8601} span", text: "Férias da equipe"
      save_shot("20_agenda_google_events.png")

      click_link "Eventos do Google Agenda"
      assert_selector "a[role=switch][aria-checked=false]"
      within("#agenda_day_panel") { assert_no_text "Almoço com a seguradora" }

      visit profile_path
      within("#google_calendar") do
        assert_text "corretor@gmail.com"
        assert_text "2 eventos"
      end
      scroll_to find("#google_calendar")
      save_shot("21_profile_google_calendar.png")
    end
  end

  test "broker plans a task linked to a lead, then a client and policy, completes it and manages the list" do
    visit new_session_path
    fill_in "E-mail", with: users(:one).email_address
    fill_in "Senha", with: "password"
    click_button "Entrar na Carteira"
    assert_text "CAPITAL SOB PROTEÇÃO"

    within("#app_sidebar") { click_link "Agenda" }
    assert_selector "h1", text: "Agenda"
    within("#agenda_day_panel") { assert_text "Revisão da carteira da Mariana" }
    within("#agenda_overdue") { assert_text "Ligar para a Juliana" }
    save_shot("17_agenda_calendar.png")

    # New task: a lead hides the policy; a client shows only their policies.
    click_link "+ Nova tarefa"
    within("[role=dialog]") do
      fill_in "Título *", with: "Vistoria do imóvel"
      select "Visita", from: "Tipo"
      choose "Alta"
      select "Juliana Alves — Vida para o casal (Lead)", from: "Cliente ou lead do CRM"
      assert_no_field "Apólice"
      assert_text "Leads ainda não têm apólice"

      select "Mariana Costa", from: "Cliente ou lead do CRM"
      assert_field "Apólice"
      assert_no_text "Leads ainda não têm apólice"
      policy_options = find_field("Apólice").all("option", visible: :all).reject(&:disabled?).map(&:text)
      assert_equal [ "Nenhuma apólice específica", "Vida Inteira nº ZRX-1001 — Mariana Costa" ], policy_options
      select "Vida Inteira nº ZRX-1001 — Mariana Costa", from: "Apólice"

      assert_no_field "task_due_time"
      uncheck "Dia inteiro"
      fill_in "task_due_time", with: "16:00"
      fill_in "task_estimate_hours", with: "2"
      select "1 h antes", from: "Lembrete por e-mail"
      save_shot("18_agenda_task_modal.png")
      click_button "Criar tarefa"
    end
    assert_no_selector "[role=dialog]"
    assert_text "Tarefa \"Vistoria do imóvel\" criada"

    task = Task.find_by!(title: "Vistoria do imóvel")
    assert_equal [ clients(:mariana), policies(:healthy_active), "visit", "high", 120, "16:00", 60 ],
      [ task.client, task.policy, task.kind, task.priority, task.estimate_minutes, task.due_time.strftime("%H:%M"), task.reminder_minutes ]

    within("#agenda_day_panel") do
      assert_text "Vistoria do imóvel"
      assert_text "Estimativa 2 h"
      find("button[aria-label='Concluir Vistoria do imóvel']").click
    end
    within("#agenda_day_panel") { assert_selector "button[aria-label='Reabrir Vistoria do imóvel']" }
    assert task.reload.completed?

    # List: filter, edit in the modal, delete.
    click_link "Lista"
    assert_selector "table#tasks_table"
    click_link "Concluídas · 2"
    within("#tasks_table") { assert_text "Vistoria do imóvel" }
    click_link "Todas · 4"
    within("#row_task_#{tasks(:lead_call).id}") { find("a[aria-label='Editar Ligar para a Juliana']").click }
    within("[role=dialog]") do
      assert_selector "#task_related option[selected]", text: /Juliana Alves/, visible: :all
      fill_in "Título *", with: "Ligar para a Juliana Alves"
      select "Em andamento", from: "Situação"
      click_button "Salvar tarefa"
    end
    assert_text "Tarefa \"Ligar para a Juliana Alves\" atualizada."
    assert tasks(:lead_call).reload.in_progress?
    within("#row_task_#{tasks(:lead_call).id}") { assert_text "Atrasada" } # still late: overdue wins over the situation
    save_shot("19_agenda_list.png")

    accept_confirm { within("#row_task_#{tasks(:internal_done).id}") { find("button[aria-label='Excluir Conferir comissões']").click } }
    assert_text "Tarefa \"Conferir comissões\" excluída."
    assert_no_selector "#row_task_#{tasks(:internal_done).id}"
  end

  private

  def save_shot(name)
    FileUtils.mkdir_p(SCREENSHOT_DIR)
    page.save_screenshot(SCREENSHOT_DIR.join(name).to_s)
  end
end
