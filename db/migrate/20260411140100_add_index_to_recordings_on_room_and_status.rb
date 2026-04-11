class AddIndexToRecordingsOnRoomAndStatus < ActiveRecord::Migration[8.0]
  def change
    add_index :recordings, [:room_id, :status]
  end
end
