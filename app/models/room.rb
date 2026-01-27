class Room < ApplicationRecord
  belongs_to :user
  has_many :participants, dependent: :destroy
  has_many :users, through: :participants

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
    egress_id.present?
  end

  def start_recording!
    return if recording?

    response = LivekitService.start_recording(room_name: code)
    update!(egress_id: response.egress_id)
    response
  end

  def stop_recording!
    return unless recording?

    response = LivekitService.stop_recording(egress_id: egress_id)
    update!(egress_id: nil)
    response
  end

  private

  def generate_code
    self.code ||= SecureRandom.alphanumeric(8).downcase
  end
end
