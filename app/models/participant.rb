class Participant < ApplicationRecord
  belongs_to :room
  belongs_to :user

  enum :status, { pending: 0, accepted: 1, rejected: 2 }

  scope :hosts, -> { where(host: true) }
end
