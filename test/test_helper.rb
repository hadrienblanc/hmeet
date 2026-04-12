require "simplecov"
SimpleCov.start "rails" do
  enable_coverage :branch
end

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "ostruct"

module StubHelper
  # Temporarily replace a class method with `replacement` for the duration
  # of the block. Restores the original method even if the block raises.
  #
  # Usage:
  #   stub_class_method(LivekitService, :start_recording, ->(**_) { mock_response }) do
  #     # test code
  #   end
  def stub_class_method(klass, method_name, replacement)
    original = klass.method(method_name)
    klass.define_singleton_method(method_name, replacement)
    yield
  ensure
    klass.define_singleton_method(method_name, original)
  end
end

class ActiveSupport::TestCase
  # Disable parallelization due to minitest 6.0.1 incompatibility
  parallelize(workers: 1)

  include StubHelper
end

class ActionDispatch::IntegrationTest
  include StubHelper
end
