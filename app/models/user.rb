class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  has_many :rooms, dependent: :destroy
  has_many :participants, dependent: :destroy
  has_many :joined_rooms, through: :participants, source: :room
end
