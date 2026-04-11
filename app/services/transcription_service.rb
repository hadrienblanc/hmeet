class TranscriptionService
  class TranscriptionError < StandardError; end

  def self.transcribe(file_path)
    new.transcribe(file_path)
  end

  def transcribe(file_path)
    raise TranscriptionError, "File not found: #{file_path}" unless File.exist?(file_path)

    File.open(file_path, "rb") do |file|
      client.audio.transcribe(
        parameters: {
          model: "whisper-1",
          file: file,
          response_format: "text"
        }
      )
    end
  end

  private

  def client
    @client ||= OpenAI::Client.new(access_token: api_key)
  end

  def api_key
    Rails.application.credentials.dig(:openai, :api_key) ||
      raise(TranscriptionError, "OpenAI API key not configured in credentials")
  end
end
