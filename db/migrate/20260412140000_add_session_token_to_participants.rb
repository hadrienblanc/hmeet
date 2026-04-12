class AddSessionTokenToParticipants < ActiveRecord::Migration[8.0]
  def change
    add_column :participants, :session_token, :string
    add_index :participants, :session_token, unique: true, where: "session_token IS NOT NULL"
  end
end
