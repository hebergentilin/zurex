puts "Sincronizando RBAC Zurex Vida..."

Rbac::Synchronizer.call!
CrmPipeline.ensure_defaults!
admin_role = Role.find_by!(key: "admin")
client_role = Role.find_by!(key: "client")

# Usuário master (admin) — roda em todos os ambientes, inclusive produção.
# A senha vem das credenciais criptografadas (master_user.password), nunca do código. Ela só é aplicada
# quando o usuário é criado: rodar o seed de novo não desfaz uma troca de senha feita pelo próprio usuário.
MASTER_EMAIL = "gilbert@zurex.com.br"
master = User.find_or_initialize_by(email_address: MASTER_EMAIL)
if master.new_record?
  master_password = Rails.application.credentials.dig(:master_user, :password).presence
  master_password ||= "zurex123" unless Rails.env.production?
  raise "Defina master_user.password em bin/rails credentials:edit para criar #{MASTER_EMAIL}" if master_password.blank?

  master.assign_attributes(name: "Gilbert Souza", role: admin_role, active: true,
    password: master_password, password_confirmation: master_password)
  master.save!
  puts "  Usuário master criado: #{MASTER_EMAIL}"
end

# Carteira demonstrativa: só fora de produção (usuários com senhas conhecidas e dados fictícios).
if Rails.env.production?
  puts "Seeds concluídos (produção: sem dados demonstrativos)."
  return
end

puts "Carregando carteira demonstrativa..."

broker = User.find_or_initialize_by(email_address: "corretor@zurex.com.br")
broker.assign_attributes(
  name: "Gilbert Souza",
  phone: "(17) 99715-4189",
  role: admin_role,
  active: true,
  first_year_commission_rate: 50.0,
  renewal_commission_rate: 5.0,
  protection_gap_multiple: 10.0,
  theme_preference: "system"
)
broker.password = "zurex123"
broker.password_confirmation = "zurex123"
broker.save!

today = Date.current

unless broker.policies.exists?
  c1 = broker.clients.create!(
    name: "Mariana Costa Ferreira",
    document_number: "312.456.789-10",
    birth_date: Date.new(1986, (today + 3.days).month, (today + 3.days).day),
    phone: "(11) 99123-4567",
    email: "mariana.ferreira@exemplo.com",
    annual_income_cents: 24_000_000
  )
  p1 = broker.policies.create!(
    client: c1,
    policy_number: "ZRX-2026-1001",
    insurer: "Prudential",
    product_name: "Vida Inteira Resgatável",
    status: "active",
    effective_from: today - 11.months,
    effective_until: today + 1.month,
    coverage_amount_cents: 150_000_000,
    installment_amount_cents: 68_000,
    payment_frequency: "monthly",
    shared_with_client: true,
    crm_stage: CrmPipeline.renewals.stages.find_by(name: "Em Análise")
  )
  p1.beneficiaries.create!([
    { name: "Rafael Ferreira", relationship: "Cônjuge", percentage: 60 },
    { name: "Clara Costa Ferreira", relationship: "Filho(a)", percentage: 40 }
  ])
  p1.coverages.create!([
    { name: "Morte Qualquer Causa", insured_amount_cents: 150_000_000 },
    { name: "Doenças Graves", insured_amount_cents: 40_000_000, notes: "20 patologias graves" },
    { name: "IPA - Invalidez Permanente por Acidente", insured_amount_cents: 150_000_000 }
  ])
  Policies::InstallmentGenerator.call(p1)
  p1.installments.where("due_date <= ?", today).find_each { |inst| inst.update!(status: "paid", paid_on: inst.due_date) }
  Policies::StatusSynchronizer.call(p1, actor: broker)

  c2 = broker.clients.create!(
    name: "Eduardo Henrique Almeida",
    document_number: "198.765.432-00",
    birth_date: Date.new(1979, 5, 14),
    phone: "(17) 99811-2233",
    email: "eduardo.almeida@exemplo.com",
    annual_income_cents: 36_000_000
  )
  p2 = broker.policies.create!(
    client: c2,
    policy_number: "ZRX-2026-1042",
    insurer: "Icatu",
    product_name: "Horizonte Proteção Familiar",
    status: "active",
    effective_from: today - 1.month - 12.days,
    effective_until: today + 10.months + 18.days,
    coverage_amount_cents: 100_000_000,
    installment_amount_cents: 52_000,
    payment_frequency: "monthly",
    shared_with_client: true
  )
  p2.beneficiaries.create!(name: "Patrícia Almeida", relationship: "Cônjuge", percentage: 80)
  p2.coverages.create!(name: "Morte Qualquer Causa", insured_amount_cents: 100_000_000)
  Policies::InstallmentGenerator.call(p2)
  p2.installments.find_by(number: 1)&.update!(status: "paid", paid_on: p2.effective_from)
  Policies::StatusSynchronizer.call(p2, actor: broker)

  c3 = broker.clients.create!(
    name: "Fernanda Ribeiro Gomes",
    document_number: "412.888.111-99",
    birth_date: Date.new(1990, 9, 20),
    phone: "(11) 98765-1020",
    annual_income_cents: 15_000_000
  )
  p3 = broker.policies.create!(
    client: c3,
    policy_number: "ZRX-2025-0815",
    insurer: "Porto Seguro",
    product_name: "Vida Mais Mulher",
    status: "active",
    effective_from: today - 1.year + 14.days,
    effective_until: today + 14.days,
    coverage_amount_cents: 150_000_000,
    installment_amount_cents: 145_000,
    payment_frequency: "quarterly",
    is_renewal: true,
    shared_with_client: true,
    crm_stage: CrmPipeline.renewals.stages.find_by(name: "Contato Feito")
  )
  p3.beneficiaries.create!(name: "Helena Ribeiro Gomes", relationship: "Pai/Mãe", percentage: 100)
  p3.coverages.create!([
    { name: "Morte Qualquer Causa", insured_amount_cents: 150_000_000 },
    { name: "Assistência Funeral Familiar", insured_amount_cents: 1_500_000 }
  ])
  Policies::InstallmentGenerator.call(p3)
  p3.installments.where("due_date <= ?", today).update_all(status: "paid", paid_on: today - 30.days)
  Policies::StatusSynchronizer.call(p3, actor: broker)

  c4 = broker.clients.create!(
    name: "Roberto Tavares Neto",
    document_number: "225.334.998-44",
    birth_date: Date.new(1983, 2, 11),
    phone: "(19) 99234-5566",
    annual_income_cents: 30_000_000
  )
  p4 = broker.policies.create!(
    client: c4,
    policy_number: "PROP-9981",
    insurer: "MAG Seguros",
    product_name: "Vida Temporário 20 Anos",
    status: "proposal",
    proposal_submitted_at: today - 19.days,
    coverage_amount_cents: 200_000_000,
    installment_amount_cents: 39_000,
    payment_frequency: "monthly"
  )
  p4.beneficiaries.create!(name: "Camila Tavares", relationship: "Cônjuge", percentage: 100)
  p4.coverages.create!(name: "Morte Qualquer Causa", insured_amount_cents: 200_000_000)
  p4.recalculate_health_score!
end

# Garante dados demonstrativos da Fase 2 mesmo em banco já populado
first_client = broker.clients.order(:id).first
if first_client
  first_client.policies.update_all(shared_with_client: true)

  if first_client.portal_user.nil?
    User.create!(
      name: first_client.name,
      email_address: first_client.email.presence || "cliente@zurex.com.br",
      phone: first_client.phone,
      password: "cliente123",
      password_confirmation: "cliente123",
      role: client_role,
      client_profile: first_client,
      active: true,
      deactivates_on: today + 180.days
    )
  end

end

unless broker.deals.exists?
  sales = CrmPipeline.sales.stages.index_by(&:name)
  broker.deals.create!([
    { title: "Vida para o casal recém-casado", contact_name: "Juliana e Pedro Alves", contact_phone: "(17) 99123-4567",
      product_interest: "Seguro de Vida", estimated_premium: 2_400, expected_close_on: today + 20.days, crm_stage: sales["Lead"] },
    { title: "Seguro do apartamento novo", client: first_client, contact_name: (first_client ? nil : "Cliente demonstração"), product_interest: "Seguro Residencial",
      estimated_premium: 680, expected_close_on: today + 10.days, crm_stage: sales["Cotação"] },
    { title: "Frota da clínica (3 veículos)", contact_name: "Clínica Bem Viver", contact_email: "contato@bemviver.example",
      product_interest: "Seguro Auto", estimated_premium: 9_800, expected_close_on: today - 3.days, crm_stage: sales["Proposta enviada"] }
  ].map { |attrs| attrs.compact })
end

# Agenda: tasks linked to a client (and a policy), to a lead of the funnel, and an internal one.
unless broker.tasks.exists?
  first_policy = first_client&.policies&.order(:id)&.first
  lead = broker.deals.where(client_id: nil).order(:id).first
  broker.tasks.create!([
    { title: "Apresentar revisão de cobertura familiar", kind: "review", client: first_client, policy: first_policy,
      due_on: today, start_on: today, start_time: "10:00", due_time: "11:00", estimate_minutes: 60, priority: "high",
      notes: "Mostrar comparativo de 10× renda anual.", reminder_minutes: 30 },
    { title: "Confirmar recebimento da apólice no Portal", kind: "whatsapp", client: first_client, due_on: today - 2.days, estimate_minutes: 10 },
    { title: "Enviar cotação de vida para o casal", kind: "email", deal: lead, due_on: today + 1.day, due_time: "18:00", estimate_minutes: 30 },
    { title: "Conferir comissões do mês", kind: "other", due_on: today.end_of_month, estimate_minutes: 90, recurrence: "monthly" }
  ].map { |attrs| attrs.compact })
end

unless broker.client_registration_links.self_signup.exists?
  broker.client_registration_links.create!(
    kind: "self_signup",
    label: "Auto-cadastro Clientes Zurex",
    expires_at: 30.days.from_now,
    portal_access_deactivates_on: today + 1.year
  )
end

puts "Seeds concluídos!"
puts "  Master: #{MASTER_EMAIL} (senha em credentials: master_user.password)"
puts "  Admin/Corretor: corretor@zurex.com.br / zurex123"
puts "  Portal Cliente: #{first_client&.portal_user&.email_address} / cliente123"
