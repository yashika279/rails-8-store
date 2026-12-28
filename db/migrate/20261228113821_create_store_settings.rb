class CreateStoreSettings < ActiveRecord::Migration[8.1]
  def change
    # One row per store database: the store's own settings.
    create_table :store_settings do |t|
      t.string :support_email
      t.string :support_phone
      t.text :business_address
      t.decimal :delivery_fee, precision: 10, scale: 2, null: false, default: 0
      t.decimal :free_delivery_threshold, precision: 10, scale: 2
      t.integer :delivery_days, null: false, default: 4
      t.decimal :min_order_amount, precision: 10, scale: 2
      t.boolean :accepting_orders, null: false, default: true
      t.string :closed_message
      t.string :announcement
      t.timestamps
    end

    # What this order paid for delivery; total_amount includes it.
    add_column :orders, :delivery_fee, :decimal, precision: 10, scale: 2, null: false, default: 0
  end
end
