require "simplecov"
SimpleCov.start "rails" do
  enable_coverage :branch
end

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "ostruct"

class ActiveSupport::TestCase
  # Disable parallelization due to minitest 6.0.1 incompatibility
  parallelize(workers: 1)

  # Add more helper methods to be used by all tests here...
end
