if ENV["COVERAGE"] != "false"
  require "simplecov"
  is_subset_run = ARGV.any? { |arg| arg.include?("test/system") || arg.end_with?("_test.rb") }

  SimpleCov.command_name(ARGV.any? { |a| a.include?("system") } ? "System Tests" : "Unit & Integration")
  SimpleCov.start "rails" do
    add_filter "/test/"
    add_filter "/config/"
    add_filter "/vendor/"
    add_filter "/app/channels/"
    add_filter "/app/mailers/application_mailer.rb"
    add_filter "/app/jobs/application_job.rb"

    add_group "Models", "app/models"
    add_group "Services", "app/services"
    add_group "Controllers", "app/controllers"
    add_group "Jobs", "app/jobs"
    add_group "Helpers", "app/helpers"

    minimum_coverage 90 unless is_subset_run
  end
end

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/fake_google_client"

module ActiveSupport
  class TestCase
    parallelize(workers: 1)

    set_fixture_class coverages: PolicyCoverage
    fixtures :all
  end
end
