require "test_helper"

class MessagingAndPortabilityTest < ActiveSupport::TestCase
  test "whatsapp template renderer interpolates all 4 message types and builds wa.me link" do
    user = users(:one)
    client = clients(:eduardo)
    policy = policies(:overdue_policy)
    inst = installments(:overdue_unpaid_1)

    %w[friendly_billing renewal birthday coverage_review].each do |tpl|
      res = Messaging::WhatsappTemplateRenderer.call(
        template_key: tpl,
        client: client,
        user: user,
        policy: policy,
        installment: inst
      )
      assert_includes res.message, "Eduardo"
      assert res.whatsapp_url.start_with?("https://wa.me/5517992223344?text=")
    end
  end

  test "csv exporter generates UTF-8 BOM and semicolon columns for Excel" do
    csv_data = Portability::CsvExporter.call(users(:one))
    assert csv_data.start_with?("\xEF\xBB\xBFSegurado;CPF;")
    assert_includes csv_data, "Mariana Costa"
    assert_includes csv_data, "Prudential"
  end

  test "backup exporter and importer round-trip full portfolio into a clean account" do
    json_backup = Portability::BackupExporter.call(users(:one))

    target_user = User.create!(
      name: "Novo Corretor",
      email_address: "novo@zurex.com.br",
      password: "password",
      password_confirmation: "password"
    )

    result = Portability::BackupImporter.call(target_user, json_backup, replace_existing: true)
    assert_equal users(:one).clients.count, result.clients_count
    assert_equal users(:one).policies.count, result.policies_count
    assert_equal 50.0, target_user.reload.first_year_commission_rate.to_f
    assert target_user.policies.joins(:beneficiaries).exists?
    assert target_user.policies.joins(:coverages).exists?
  end

  test "backup importer raises InvalidBackupError on malformed JSON" do
    assert_raises(Portability::BackupImporter::InvalidBackupError) do
      Portability::BackupImporter.call(users(:one), "{not-json")
    end

    assert_raises(Portability::BackupImporter::InvalidBackupError) do
      Portability::BackupImporter.call(users(:one), '{"hello":"world"}')
    end
  end

  test "sync statuses job updates overdue policies automatically when time advances" do
    policy = policies(:healthy_active)
    assert policy.active?

    # healthy_upcoming_2 is due in 4 days; travel 10 days ahead
    travel 10.days do
      Policies::SyncStatusesJob.perform_now(Date.current)
      assert policy.reload.overdue?
    end
  end
end
