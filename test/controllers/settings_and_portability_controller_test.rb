require "test_helper"

class SettingsAndPortabilityControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "shows and updates broker commission rates, protection multiple, and theme" do
    get settings_path
    assert_response :success
    assert_select "h1", /Configurações e Dados/

    patch settings_path, params: {
      user: {
        name: "Gilbert Souza Zurex",
        first_year_commission_rate: "60.0",
        renewal_commission_rate: "8.5",
        protection_gap_multiple: "12",
        theme_preference: "dark"
      }
    }
    assert_redirected_to settings_path
    @user.reload
    assert_equal 60.0, @user.first_year_commission_rate.to_f
    assert_equal 8.5, @user.renewal_commission_rate.to_f
    assert_equal 12.0, @user.protection_gap_multiple.to_f
    assert_equal "dark", @user.theme_preference

    patch settings_path, params: { user: { first_year_commission_rate: "999" } }
    assert_response :unprocessable_entity
  end

  test "exports CSV and JSON backup and imports backup file upload" do
    get portability_export_csv_path
    assert_response :success
    assert_includes response.media_type, "text/csv"
    assert_includes response.body, "Mariana Costa"

    get portability_export_json_path
    assert_response :success
    assert_includes response.media_type, "application/json"
    backup_payload = response.body

    # Test missing file alert
    post portability_import_json_path
    assert_redirected_to settings_path

    # Test invalid file alert
    bad_file = Rack::Test::UploadedFile.new(StringIO.new("{bad"), "application/json", false, original_filename: "bad.json")
    post portability_import_json_path, params: { backup_file: bad_file }
    assert_redirected_to settings_path

    # Test valid restore
    good_file = Rack::Test::UploadedFile.new(StringIO.new(backup_payload), "application/json", false, original_filename: "backup.json")
    post portability_import_json_path, params: { backup_file: good_file, replace_existing: "1" }
    assert_redirected_to settings_path
    follow_redirect!
    assert_match "Backup restaurado", response.body
  end
end
