class AddEgressIdToRooms < ActiveRecord::Migration[8.0]
  def change
    add_column :rooms, :egress_id, :string
  end
end
