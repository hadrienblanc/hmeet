class AddUniqueIndexToParticipants < ActiveRecord::Migration[8.0]
  def change
    add_index :participants, [:room_id, :user_id], unique: true, where: "user_id IS NOT NULL",
              name: "index_participants_on_room_id_and_user_id_unique"
  end
end
