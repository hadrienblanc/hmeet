class CreateRooms < ActiveRecord::Migration[8.0]
  def change
    create_table :rooms do |t|
      t.string :name
      t.string :code
      t.datetime :started_at
      t.datetime :ended_at
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end
    add_index :rooms, :code, unique: true
  end
end
