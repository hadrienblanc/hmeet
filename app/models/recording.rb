class Recording < ApplicationRecord
  belongs_to :room
  has_many :transcript_segments, dependent: :destroy

  enum :status, { recording: 0, processing: 1, completed: 2, failed: 3 }

  scope :recent, -> { order(created_at: :desc) }

  # Filename must be a safe recording file name — alphanumeric, underscore,
  # dash, dot — no path separators or traversal sequences. The file_path
  # is sourced from LiveKit egress output and must not be blindly trusted.
  SAFE_FILENAME_PATTERN = /\A[\w\-\.]+\.ogg\z/

  validates :file_path, format: { with: SAFE_FILENAME_PATTERN }, allow_nil: true

  def file_exists?
    file_path.present? && safe_filename? && File.exist?(full_path)
  end

  def full_path
    return nil unless file_path.present? && safe_filename?
    Rails.root.join("storage/recordings", filename)
  end

  def filename
    File.basename(file_path.to_s).presence
  end

  def safe_filename?
    filename.to_s.match?(SAFE_FILENAME_PATTERN)
  end

  def duration_formatted
    return nil unless duration
    minutes = duration / 60
    seconds = duration % 60
    format("%d:%02d", minutes, seconds)
  end
end
