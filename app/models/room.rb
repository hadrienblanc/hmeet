class Room < ApplicationRecord
  belongs_to :user
  has_many :participants, dependent: :destroy
  has_many :users, through: :participants
  has_many :recordings, dependent: :destroy
  has_many :chat_messages, dependent: :destroy

  validates :code, presence: true, uniqueness: true

  before_validation :generate_code, on: :create

  def active?
    started_at.present? && ended_at.nil?
  end

  def ended?
    ended_at.present?
  end

  def host
    participants.hosts.first
  end

  def host?(user)
    return false unless user
    participants.hosts.exists?(user: user)
  end

  def pending_participants
    participants.pending
  end

  def accepted_participants
    participants.accepted
  end

  def recording?
    current_recording.present?
  end

  def current_recording
    recordings.recording.first
  end

  def start_recording!
    with_lock do
      return current_recording if recording?

      response = LivekitService.start_recording(room_name: code)
      raise response.error if response.error

      recordings.create!(
        egress_id: response.data.egress_id,
        status: :recording,
        started_at: Time.current
      )
    end
  end

  def stop_recording!
    with_lock do
      recording = current_recording
      return unless recording

      response = LivekitService.stop_recording(egress_id: recording.egress_id)
      raise response.error if response.error

      finalize_recording(recording, response.data)
      TranscribeRecordingJob.perform_later(recording.id)
      recording
    end
  end

  private

  def finalize_recording(recording, egress_info)
    # LiveKit returns a full path; we only keep the basename, and fall back
    # to a deterministic filename if missing. The filename is validated
    # downstream via Recording::SAFE_FILENAME_PATTERN.
    raw_filename = egress_info.file_results&.first&.filename
    file_path = File.basename(raw_filename.to_s).presence ||
                "#{code}_#{recording.started_at.to_i}.ogg"

    recording.update!(
      status: :processing,
      ended_at: Time.current,
      file_path: file_path,
      duration: (Time.current - recording.started_at).to_i
    )
  end

  def generate_code
    self.code ||= SecureRandom.alphanumeric(8).downcase
  end
end
