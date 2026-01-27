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

  private

  def generate_code
    self.code ||= SecureRandom.alphanumeric(8).downcase
  end
end
