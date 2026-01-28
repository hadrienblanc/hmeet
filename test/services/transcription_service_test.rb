require "test_helper"

class TranscriptionServiceTest < ActiveSupport::TestCase
  test "raises error when file not found" do
    assert_raises TranscriptionService::TranscriptionError do
      TranscriptionService.transcribe("/nonexistent/file.ogg")
    end
  end

  test "error message includes file path" do
    error = assert_raises TranscriptionService::TranscriptionError do
      TranscriptionService.transcribe("/path/to/missing.ogg")
    end
    assert_includes error.message, "/path/to/missing.ogg"
  end
end
