# Zurex Vida

Aplicação web responsiva em **Ruby on Rails 8.1** + **Hotwire (Turbo & Stimulus)** + **PostgreSQL** + **Tailwind CSS v4** para cadastro e acompanhamento inteligente de apólices de seguro de vida individual, com a identidade visual oficial da **Zurex Seguros e Previdência**.

## Funcionalidades Principais

- **Painel Executivo**: Capital sob proteção, prêmio anualizado, comissão estimada por ano (50% no 1º ano e 5% na renovação, ajustáveis) e nota consolidada de saúde da carteira (`0–100`), com gráficos de prêmios previstos para os próximos 6 meses, distribuição por status e participação por seguradoras.
- **Cadastro Completo**: Segurado (nascimento, renda anual e WhatsApp), seguradora, produto, vigência, capital segurado, parcela, periodicidade, **beneficiários** (com alerta dinâmico em tempo real quando a soma $\neq 100\%$) e **coberturas contratadas**.
- **Acompanhamento de Parcelas e Saúde (`0–100`)**: Geração automática de parcelas, baixa instantânea via Turbo Stream, entrada e saída automática de atraso (`overdue`), histórico cronológico de anotações e detalhamento dos fatores da nota de saúde por apólice.
- **Radar Priorizado**: Fila ordenada por urgência reunindo parcelas vencidas, fim de vigência próximo, parcelas a vencer, propostas paradas há $\ge 15$ dias, beneficiários inconsistentes, aniversário da apólice e aniversário do segurado.
- **Lacuna de Proteção**: Compara o capital contratado atual com `renda anual × múltiplo configurável` (padrão `10×`), destacando quanto falta proteger e quais clientes abordar primeiro.
- **Mensagens Prontas + WhatsApp**: Modelos prontos e editáveis para cobrança amigável, renovação, parabéns de aniversário e revisão de cobertura, com disparo via `wa.me` e registro automático no histórico.
- **Portabilidade e Espaço Privado**: Autenticação multi-corretor isolada no PostgreSQL, exportação **CSV para Excel** (UTF-8 BOM) e exportação/importação de **Backup JSON**.
- **Identidade Zurex**: Fonte `Ubuntu`, paleta institucional (`#323A6E`, `#F26B35`, `#585858`), modo claro/escuro e logotipo vetorial extraído do manual oficial (incluindo versão negativa no modo escuro e escudo simplificado).

## Requisitos

- Ruby `3.4.1` (definido em `.ruby-version`)
- PostgreSQL `14+`

## Configuração e Execução

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/dev
```

Acesse `http://localhost:3000`.
- **Login demonstrativo (`db:seed`)**: `corretor@zurex.com.br` / `zurex123`

## Testes e Cobertura (SimpleCov)

```bash
# Testes unitários, serviços, jobs e integração (SimpleCov >= 90%)
bin/rails test

# Testes de sistema E2E com Hotwire / Capybara / Headless Chrome
bin/rails test:system
```
