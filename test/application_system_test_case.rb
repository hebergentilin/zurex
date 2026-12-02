ENV["COVERAGE"] ||= "false"
require "test_helper"

# Chrome 158+ rejects wildcard origin '*' in CDP Storage.clearDataForOrigin used by Capybara 3.40.
module CapybaraChrome158ResetCompat
  def execute_cdp(cmd, **params)
    if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      browser.manage.delete_all_cookies
      execute_script("try { window.localStorage.clear(); window.sessionStorage.clear(); } catch(e) {}")
      return
    end
    super
  end
end

Capybara.register_driver :zurex_headless_chrome do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument("--headless=new")
  options.add_argument("--window-size=1400,900")
  options.add_argument("--no-sandbox")
  options.add_argument("--disable-dev-shm-usage")
  options.add_argument("--disable-gpu")

  cached_drivers = Dir.glob(File.expand_path("~/.cache/selenium/chromedriver/**/chromedriver"))
  latest_driver = cached_drivers.max_by { |path| Gem::Version.new(path[%r{(\d+\.\d+\.\d+\.\d+)/chromedriver\z}, 1] || "0") }

  service = latest_driver ? Selenium::WebDriver::Chrome::Service.new(path: latest_driver) : Selenium::WebDriver::Chrome::Service.new

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options, service: service).tap do |driver|
    driver.singleton_class.prepend(CapybaraChrome158ResetCompat)
  end
end

Capybara.default_max_wait_time = 8

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :zurex_headless_chrome

  # Capybara's session reset doesn't reach the app's localStorage (theme, sidebar state), so one test's choices
  # would leak into the next. Clear it while still on the app's origin: Rails resets the session in after_teardown,
  # before any `teardown` block runs, so this has to happen here (after the failure screenshot is taken).
  def before_teardown
    super
  ensure
    page.execute_script("try { window.localStorage.clear(); window.sessionStorage.clear() } catch (e) {}")
  end
end
