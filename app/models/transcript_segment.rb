class TranscriptSegment < ApplicationRecord
  belongs_to :recording
  belongs_to :participant

  enum :source, { live: 0, whisper: 1 }

  scope :chronological, -> { order(:started_at) }
  scope :by_source, ->(source) { where(source: source) }

  def speaker_name
    participant.display_name
  end

  def timestamp_formatted
    return "00:00" unless started_at
    minutes = (started_at / 60).to_i
    seconds = (started_at % 60).to_i
    format("%02d:%02d", minutes, seconds)
  end
end
