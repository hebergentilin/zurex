module Portability
  class ExportsController < ApplicationController
    def csv
      csv_data = Portability::CsvExporter.call(current_user)
      filename = "zurex-vida-carteira-#{Date.current.iso8601}.csv"
      send_data csv_data, filename: filename, type: "text/csv; charset=utf-8", disposition: "attachment"
    end

    def backup_json
      json_data = Portability::BackupExporter.call(current_user)
      filename = "zurex-vida-backup-#{Date.current.iso8601}.json"
      send_data json_data, filename: filename, type: "application/json; charset=utf-8", disposition: "attachment"
    end
  end
end
