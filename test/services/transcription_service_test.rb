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

  test "transcribes file with mocked client" do
    service = TranscriptionService.new

    mock_audio = Class.new do
      def transcribe(parameters:)
        "Transcription result"
      end
    end.new

    mock_client = Class.new do
      attr_accessor :audio_mock
      def audio
        @audio_mock
      end
    end.new
    mock_client.audio_mock = mock_audio

    service.instance_variable_set(:@client, mock_client)

    temp_file = Tempfile.new(["test", ".ogg"])
    temp_file.write("fake audio")
    temp_file.close

    result = service.transcribe(temp_file.path)
    assert_equal "Transcription result", result
  ensure
    temp_file&.unlink
  end

  test "closes file handle after transcription" do
    service = TranscriptionService.new
    file_received = nil

    mock_audio = Class.new do
      define_method(:transcribe) do |parameters:|
        file_received = parameters[:file]
        "result"
      end
    end.new

    mock_client = Class.new do
      attr_accessor :audio_mock
      def audio
        @audio_mock
      end
    end.new
    mock_client.audio_mock = mock_audio

    service.instance_variable_set(:@client, mock_client)

    temp_file = Tempfile.new(["test", ".ogg"])
    temp_file.write("fake audio")
    temp_file.close

    service.transcribe(temp_file.path)
    assert file_received.closed?, "File handle should be closed after transcription"
  ensure
    temp_file&.unlink
  end
end
