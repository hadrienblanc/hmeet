class ChatMessage < ApplicationRecord
  belongs_to :room
  belongs_to :participant

  validates :content, presence: true

  scope :recent, -> { order(:created_at).last(50) }
end
