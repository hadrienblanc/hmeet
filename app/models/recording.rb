class Recording < ApplicationRecord
  belongs_to :room
  has_many :transcript_segments, dependent: :destroy

  enum :status, { recording: 0, processing: 1, completed: 2, failed: 3 }

  scope :recent, -> { order(created_at: :desc) }

  def file_exists?
    file_path.present? && File.exist?(full_path)
  end

  def full_path
    return nil unless file_path.present?
    Rails.root.join("storage/recordings", filename)
  end

  def filename
    File.basename(file_path.to_s).presence
  end

  def duration_formatted
    return nil unless duration
    minutes = duration / 60
    seconds = duration % 60
    format("%d:%02d", minutes, seconds)
  end
end
