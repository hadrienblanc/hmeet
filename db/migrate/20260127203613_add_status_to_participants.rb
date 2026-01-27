class AddStatusToParticipants < ActiveRecord::Migration[8.0]
  def change
    add_column :participants, :status, :integer, default: 0, null: false
    add_column :participants, :host, :boolean, default: false, null: false
    add_index :participants, [:room_id, :status]
  end
end
