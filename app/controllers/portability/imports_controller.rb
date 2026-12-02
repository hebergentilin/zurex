module Portability
  class ImportsController < ApplicationController
    def create
      uploaded = params[:backup_file]
      if uploaded.blank?
        redirect_to settings_path, alert: "Selecione um arquivo JSON de backup para importar."
        return
      end

      raw_json = uploaded.respond_to?(:read) ? uploaded.read : uploaded.to_s
      replace_existing = ActiveModel::Type::Boolean.new.cast(params[:replace_existing]) || false

      result = Portability::BackupImporter.call(current_user, raw_json, replace_existing: replace_existing)
      redirect_to settings_path, notice: "Backup restaurado: #{result.clients_count} segurado(s) e #{result.policies_count} apólice(s) importados!"
    rescue Portability::BackupImporter::InvalidBackupError => e
      redirect_to settings_path, alert: e.message
    end
  end
end
