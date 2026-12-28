class AddFulfillmentToOrders < ActiveRecord::Migration[8.1]
  def change
    change_table :orders, bulk: true do |t|
      t.string :carrier
      t.string :tracking_number
      t.datetime :shipped_at
      t.datetime :delivered_at
      t.datetime :cancelled_at
      t.string :cancel_reason
      t.text :admin_note
      t.index :status
      t.index :created_at
    end
  end
end
