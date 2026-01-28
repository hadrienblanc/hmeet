class CreateTranscriptSegments < ActiveRecord::Migration[8.0]
  def change
    create_table :transcript_segments do |t|
      t.references :recording, null: false, foreign_key: true
      t.references :participant, null: false, foreign_key: true
      t.text :text
      t.decimal :started_at
      t.integer :source

      t.timestamps
    end
  end
end
