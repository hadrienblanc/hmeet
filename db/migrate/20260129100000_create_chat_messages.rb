class CreateChatMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :chat_messages do |t|
      t.references :room, null: false, foreign_key: true
      t.references :participant, null: false, foreign_key: true
      t.text :content, null: false

      t.timestamps
    end
  end
end
