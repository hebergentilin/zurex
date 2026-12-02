# Zurex Vida

Aplicação web responsiva em **Ruby on Rails 8.1** + **Hotwire (Turbo & Stimulus)** + **PostgreSQL** + **Tailwind CSS v4** para cadastro e acompanhamento inteligente de apólices de seguro de vida individual, com a identidade visual oficial da **Zurex Seguros e Previdência**.

## Funcionalidades Principais

- **Painel Executivo**: Capital sob proteção, prêmio anualizado, comissão estimada por ano (50% no 1º ano e 5% na renovação, ajustáveis) e nota consolidada de saúde da carteira (`0–100`), com gráficos de prêmios previstos (6 meses), distribuição por status e participação por seguradoras.
- **Clientes, Portal do Cliente e RBAC (`admin`, `broker`, `client`)**:
  - Papéis e matriz de permissões persistidos em banco (`roles`, `permissions`, `role_permissions`), preparados para customização dinâmica.
  - Cadastro de clientes **manual** ou via **links compartilháveis com validade** (`/convite/:token` — tanto convite individual por cliente quanto auto-cadastro de novos clientes).
  - **Portal do Cliente (`/portal`)** com layout dedicado, controle de ativo + **data de desativação automática (`deactivates_on`)** e visualização somente-leitura das apólices marcadas como compartilhadas (`1 login por Cliente PF`).
  - **Lista de Atividades e Follow-ups por Cliente**: agendamento de próximos contatos (ligação, WhatsApp, reunião, revisão, pós-venda) com destaque de atraso e baixa instantânea via Turbo Stream.
- **Cadastro e Acompanhamento de Apólices**: Segurado, seguradora, produto, vigência, capital, parcela, periodicidade, **beneficiários** (com alerta ao vivo quando a soma $\neq 100\%$), **coberturas contratadas**, geração/baixa de parcelas, entrada automática em atraso e nota de saúde `0–100`.
- **Kanban de Aniversários das Apólices (`/anniversary_kanban`)**: Quadro interativo com Drag-and-Drop (Stimulus + Turbo Stream) nas etapas *Próximos Aniversários → Em Análise → Contato Feito → Revisão / Proposta → Concluído*.
- **Radar Priorizado, Lacuna de Proteção & WhatsApp**: Fila de urgências da carteira, simulador `renda anual × múltiplo` e 4 templates prontos de WhatsApp.
- **Portabilidade**: Exportação **CSV para Excel** (UTF-8 BOM) e exportação/importação de **Backup JSON**.

## Configuração e Execução

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/dev
```

Acesse `http://localhost:3000`:
- **Master (`db:seed`, todos os ambientes)**: `gilbert@zurex.com.br`, senha em `bin/rails credentials:edit` → `master_user.password`
- **Admin / Corretor (`db:seed`, só fora de produção)**: `corretor@zurex.com.br` / `zurex123`
- **Portal do Cliente (`db:seed`)**: `mariana.ferreira@exemplo.com` / `cliente123`

## Testes e Cobertura (SimpleCov)

```bash
# Testes unitários, serviços, jobs e integração (SimpleCov >= 90%)
bin/rails test

# Testes de sistema E2E com Hotwire / Capybara / Headless Chrome
bin/rails test:system
```


```sh
export BWS_ACCESS_TOKEN=$(security find-generic-password -s church-lamb-token -w)
export BWS_PROJECT=084ff277-2ea9-42f6-ad4c-b514011a8b28
kamal secrets fetch --adapter bitwarden-sm --from $BWS_PROJECT all

bin/kamal secrets print   # confere o que o deploy vai ler (imprime os valores!)
bin/credentials           # edita as credentials com a chave vinda do cofre
bin/kamal deploy          # publica
```
