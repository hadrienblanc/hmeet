class SummaryService
  class SummaryError < StandardError; end

  def self.generate(transcript)
    new.generate(transcript)
  end

  def generate(transcript)
    return { summary: nil, todos: nil } if transcript.blank?

    response = client.chat(
      parameters: {
        model: "gpt-4o-mini",
        messages: [
          { role: "system", content: system_prompt },
          { role: "user", content: transcript }
        ],
        response_format: { type: "json_object" }
      }
    )

    content = response.dig("choices", 0, "message", "content")
    JSON.parse(content, symbolize_names: true)
  rescue JSON::ParserError => e
    raise SummaryError, "Invalid JSON response: #{e.message}"
  end

  private

  def client
    @client ||= OpenAI::Client.new(access_token: api_key)
  end

  def api_key
    Rails.application.credentials.dig(:openai, :api_key) ||
      raise(SummaryError, "OpenAI API key not configured")
  end

  def system_prompt
    <<~PROMPT
      Tu es un assistant qui analyse des transcripts de réunions.
      Réponds en JSON avec exactement cette structure:
      {
        "summary": "Résumé concis de la réunion en 2-3 phrases",
        "todos": ["TODO 1", "TODO 2", ...]
      }
      Si aucun TODO n'est mentionné, retourne une liste vide.
      Réponds en français.
    PROMPT
  end
end
