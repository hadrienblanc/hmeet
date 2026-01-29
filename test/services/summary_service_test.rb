require "test_helper"

class SummaryServiceTest < ActiveSupport::TestCase
  test "returns empty result for blank transcript" do
    result = SummaryService.generate("")
    assert_nil result[:summary]
    assert_nil result[:todos]

    result = SummaryService.generate(nil)
    assert_nil result[:summary]
    assert_nil result[:todos]
  end

  test "parses valid JSON response" do
    mock_client = Class.new do
      def chat(parameters:)
        {
          "choices" => [
            {
              "message" => {
                "content" => '{"summary":"Test summary","todos":["Task 1","Task 2"]}'
              }
            }
          ]
        }
      end
    end.new

    service = SummaryService.new
    service.instance_variable_set(:@client, mock_client)

    result = service.generate("Some transcript")
    assert_equal "Test summary", result[:summary]
    assert_equal ["Task 1", "Task 2"], result[:todos]
  end

  test "raises SummaryError on invalid JSON" do
    mock_client = Class.new do
      def chat(parameters:)
        {
          "choices" => [
            {
              "message" => {
                "content" => "not valid json"
              }
            }
          ]
        }
      end
    end.new

    service = SummaryService.new
    service.instance_variable_set(:@client, mock_client)

    error = assert_raises SummaryService::SummaryError do
      service.generate("Some transcript")
    end
    assert_includes error.message, "Invalid JSON"
  end
end
