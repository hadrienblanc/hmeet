class RemoveEgressIdFromRooms < ActiveRecord::Migration[8.0]
  def change
    remove_column :rooms, :egress_id, :string
  end
end
