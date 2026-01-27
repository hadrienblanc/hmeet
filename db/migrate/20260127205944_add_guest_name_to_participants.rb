class AddGuestNameToParticipants < ActiveRecord::Migration[8.0]
  def change
    add_column :participants, :guest_name, :string
    change_column_null :participants, :user_id, true
  end
end
