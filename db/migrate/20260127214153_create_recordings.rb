class CreateRecordings < ActiveRecord::Migration[8.0]
  def change
    create_table :recordings do |t|
      t.references :room, null: false, foreign_key: true
      t.string :egress_id
      t.string :file_path
      t.text :transcript
      t.integer :status
      t.datetime :started_at
      t.datetime :ended_at
      t.integer :duration

      t.timestamps
    end
  end
end
