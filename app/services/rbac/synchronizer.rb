module Rbac
  class Synchronizer
    PERMISSIONS = [
      { key: "dashboard.view", name: "Visualizar painel executivo", category: "Painel" },
      { key: "clients.manage", name: "Cadastrar e gerenciar clientes", category: "Clientes" },
      { key: "clients.grant_access", name: "Conceder e gerenciar acesso ao Portal do Cliente", category: "Clientes" },
      { key: "activities.manage", name: "Usar a Agenda (tarefas e follow-ups)", category: "Agenda" },
      { key: "policies.manage", name: "Cadastrar e acompanhar apólices e parcelas", category: "Apólices" },
      { key: "policies.share", name: "Compartilhar apólices no Portal do Cliente", category: "Apólices" },
      { key: "kanban.manage", name: "Gerenciar Kanban de aniversários de apólices", category: "CRM" },
      { key: "deals.manage", name: "Gerenciar o Funil de Vendas (oportunidades)", category: "CRM" },
      { key: "crm.manage", name: "Configurar as fases dos funis do CRM", category: "CRM" },
      { key: "radar.view", name: "Acessar Radar de ações priorizadas", category: "Inteligência" },
      { key: "protection_gaps.view", name: "Analisar lacuna de proteção", category: "Inteligência" },
      { key: "settings.manage", name: "Configurar comissões e preferências da conta", category: "Configurações" },
      { key: "portability.manage", name: "Exportar CSV e gerenciar backups JSON", category: "Configurações" },
      { key: "users.manage", name: "Gerenciar usuários, roles e acessos da plataforma", category: "Administração" },
      { key: "portal.view_shared_policies", name: "Visualizar apólices compartilhadas no Portal do Cliente", category: "Portal do Cliente" }
    ].freeze

    ROLES = {
      "admin" => {
        name: "Administrador",
        description: "Acesso administrativo total à corretora, equipe, permissões e carteira.",
        permissions: %w[
          dashboard.view clients.manage clients.grant_access activities.manage
          policies.manage policies.share kanban.manage deals.manage crm.manage radar.view protection_gaps.view
          settings.manage portability.manage users.manage
        ]
      },
      "broker" => {
        name: "Corretor",
        description: "Gestão completa da carteira de clientes, apólices, Kanban, follow-ups e acessos do portal.",
        permissions: %w[
          dashboard.view clients.manage clients.grant_access activities.manage
          policies.manage policies.share kanban.manage deals.manage radar.view protection_gaps.view
          settings.manage portability.manage
        ]
      },
      "client" => {
        name: "Cliente (Portal)",
        description: "Acesso restrito ao Portal do Cliente para consultar apólices compartilhadas enquanto válido.",
        permissions: %w[portal.view_shared_policies]
      }
    }.freeze

    def self.call!
      new.call!
    end

    def call!
      ActiveRecord::Base.transaction do
        permissions_by_key = PERMISSIONS.each_with_object({}) do |attrs, memo|
          perm = Permission.find_or_initialize_by(key: attrs[:key])
          perm.update!(name: attrs[:name], category: attrs[:category])
          memo[attrs[:key]] = perm
        end

        ROLES.each do |role_key, config|
          role = Role.find_or_initialize_by(key: role_key)
          role.update!(
            name: config[:name],
            description: config[:description],
            system_role: true
          )

          desired_perms = config[:permissions].map { |k| permissions_by_key.fetch(k) }
          role.permissions = desired_perms
        end
      end
    end
  end
end
