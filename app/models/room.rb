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
      rec = current_recording
      return unless rec

      response = LivekitService.stop_recording(egress_id: rec.egress_id)
      raise response.error if response.error

      egress_info = response.data
      file_path = egress_info.file_results&.first&.filename || "#{code}_#{rec.started_at.to_i}.ogg"

      rec.update!(
        status: :processing,
        ended_at: Time.current,
        file_path: file_path,
        duration: (Time.current - rec.started_at).to_i
      )

      TranscribeRecordingJob.perform_later(rec.id)

      rec
    end
  end

  private

  def generate_code
    self.code ||= SecureRandom.alphanumeric(8).downcase
  end
end
