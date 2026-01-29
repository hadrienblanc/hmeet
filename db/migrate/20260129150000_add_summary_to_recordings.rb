class AddSummaryToRecordings < ActiveRecord::Migration[8.0]
  def change
    add_column :recordings, :summary, :text
    add_column :recordings, :todos, :text
  end
end
