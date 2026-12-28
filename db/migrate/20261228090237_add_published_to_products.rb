# Lets a store owner hide a product from the shop without deleting it (and
# its order history).
class AddPublishedToProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :products, :published, :boolean, null: false, default: true
    add_index :products, :published
  end
end
