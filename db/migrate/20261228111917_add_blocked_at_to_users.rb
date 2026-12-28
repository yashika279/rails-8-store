class AddBlockedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.datetime :blocked_at
      t.text :admin_note
    end
  end
end
