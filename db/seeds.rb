puts "Populando carteira demonstrativa Zurex Vida..."

broker = User.find_or_initialize_by(email_address: "corretor@zurex.com.br")
broker.assign_attributes(
  name: "Gilbert Souza",
  phone: "(17) 99715-4189",
  first_year_commission_rate: 50.0,
  renewal_commission_rate: 5.0,
  protection_gap_multiple: 10.0,
  theme_preference: "system"
)
broker.password = "zurex123"
broker.password_confirmation = "zurex123"
broker.save!

return if broker.policies.exists?

today = Date.current

# 1. Apólice exemplar 100% saudável + aniversariante nos próximos 3 dias + lacuna de proteção
c1 = broker.clients.create!(
  name: "Mariana Costa Ferreira",
  document_number: "312.456.789-10",
  birth_date: Date.new(1986, (today + 3.days).month, (today + 3.days).day),
  phone: "(11) 99123-4567",
  email: "mariana.ferreira@exemplo.com",
  annual_income_cents: 24_000_000 # R$ 240.000/ano -> ideal 10x = R$ 2.4M
)
p1 = broker.policies.create!(
  client: c1,
  policy_number: "ZRX-2026-1001",
  insurer: "Prudential",
  product_name: "Vida Inteira Resgatável",
  status: "active",
  effective_from: today - 2.months,
  effective_until: today + 10.months,
  coverage_amount_cents: 150_000_000, # R$ 1.500.000
  installment_amount_cents: 68_000, # R$ 680/mês
  payment_frequency: "monthly",
  is_renewal: false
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
p1.installments.where("due_date <= ?", today).find_each do |inst|
  inst.update!(status: "paid", paid_on: inst.due_date)
end
Policies::StatusSynchronizer.call(p1, actor: broker)
p1.policy_notes.create!(user: broker, kind: "manual", body: "Cliente satisfeita; deseja avaliar ampliação de cobertura no próximo semestre.")

# 2. Apólice com parcela em atraso + beneficiários somando 80%
c2 = broker.clients.create!(
  name: "Eduardo Henrique Almeida",
  document_number: "198.765.432-00",
  birth_date: Date.new(1979, 5, 14),
  phone: "(17) 99811-2233",
  email: "eduardo.almeida@exemplo.com",
  annual_income_cents: 36_000_000 # R$ 360.000/ano
)
p2 = broker.policies.create!(
  client: c2,
  policy_number: "ZRX-2026-1042",
  insurer: "Icatu",
  product_name: "Horizonte Proteção Familiar",
  status: "active",
  effective_from: today - 1.month - 12.days,
  effective_until: today + 10.months + 18.days,
  coverage_amount_cents: 100_000_000, # R$ 1.000.000 (lacuna de R$ 2.6M!)
  installment_amount_cents: 52_000,
  payment_frequency: "monthly",
  is_renewal: false
)
p2.beneficiaries.create!(name: "Patrícia Almeida", relationship: "Cônjuge", percentage: 80)
p2.coverages.create!(name: "Morte Qualquer Causa", insured_amount_cents: 100_000_000)
Policies::InstallmentGenerator.call(p2)
p2.installments.find_by(number: 1)&.update!(status: "paid", paid_on: p2.effective_from)
Policies::StatusSynchronizer.call(p2, actor: broker)

# 3. Apólice perto do fim de vigência (renovação em 14 dias)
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
  is_renewal: true
)
p3.beneficiaries.create!(name: "Helena Ribeiro Gomes", relationship: "Pai/Mãe", percentage: 100)
p3.coverages.create!([
  { name: "Morte Qualquer Causa", insured_amount_cents: 150_000_000 },
  { name: "Assistência Funeral Familiar", insured_amount_cents: 1_500_000 }
])
Policies::InstallmentGenerator.call(p3)
p3.installments.where("due_date <= ?", today).update_all(status: "paid", paid_on: today - 30.days)
Policies::StatusSynchronizer.call(p3, actor: broker)

# 4. Proposta parada há 19 dias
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

puts "Carteira demonstrativa criada com sucesso! Login: corretor@zurex.com.br / Senha: zurex123"
