class Participant < ApplicationRecord
  belongs_to :room
  belongs_to :user, optional: true
  has_many :transcript_segments, dependent: :destroy
  has_many :chat_messages, dependent: :destroy

  enum :status, { pending: 0, accepted: 1, rejected: 2 }

  scope :hosts, -> { where(host: true) }

  validates :guest_name, presence: true, unless: :user_id?

  def display_name
    user&.email || guest_name
  end

  def guest?
    user_id.nil?
  end
end
