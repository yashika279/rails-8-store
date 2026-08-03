class AddProductionReadinessFields < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :name, :string unless column_exists?(:users, :name)
    add_column :users, :phone, :string unless column_exists?(:users, :phone)

    add_column :orders, :payment_method, :string unless column_exists?(:orders, :payment_method)

    execute <<~SQL
      UPDATE orders SET status = 'pending' WHERE status IS NULL OR status = '';
    SQL
    execute <<~SQL
      UPDATE orders SET payment_method = 'cod' WHERE payment_method IS NULL OR payment_method = '';
    SQL

    change_column_default :orders, :status, "pending"
    change_column_default :orders, :payment_method, "cod"
    change_column_null :orders, :status, false
    change_column_null :orders, :payment_method, false

    # Keep the oldest cart per user and reassign items from duplicates
    execute <<~SQL
      UPDATE cart_items
      SET cart_id = (
        SELECT MIN(c2.id) FROM carts c2 WHERE c2.user_id = (
          SELECT c1.user_id FROM carts c1 WHERE c1.id = cart_items.cart_id
        )
      )
      WHERE cart_id NOT IN (
        SELECT MIN(id) FROM carts GROUP BY user_id
      );
    SQL
    execute <<~SQL
      DELETE FROM carts
      WHERE id NOT IN (SELECT id FROM (SELECT MIN(id) AS id FROM carts GROUP BY user_id) AS keepers);
    SQL

    remove_index :carts, :user_id if index_exists?(:carts, :user_id)
    add_index :carts, :user_id, unique: true unless index_exists?(:carts, :user_id, unique: true)

    execute <<~SQL
      DELETE FROM wishlists
      WHERE id NOT IN (
        SELECT id FROM (
          SELECT MIN(id) AS id FROM wishlists GROUP BY user_id, product_id
        ) AS keepers
      );
    SQL

    unless index_exists?(:wishlists, [ :user_id, :product_id ])
      add_index :wishlists, [ :user_id, :product_id ], unique: true
    end

    execute <<~SQL
      DELETE FROM product_tags
      WHERE id NOT IN (
        SELECT id FROM (
          SELECT MIN(id) AS id FROM product_tags GROUP BY product_id, tag_id
        ) AS keepers
      );
    SQL

    unless index_exists?(:product_tags, [ :product_id, :tag_id ])
      add_index :product_tags, [ :product_id, :tag_id ], unique: true
    end
  end

  def down
    remove_index :product_tags, [ :product_id, :tag_id ] if index_exists?(:product_tags, [ :product_id, :tag_id ])
    remove_index :wishlists, [ :user_id, :product_id ] if index_exists?(:wishlists, [ :user_id, :product_id ])

    remove_index :carts, :user_id if index_exists?(:carts, :user_id)
    add_index :carts, :user_id

    change_column_null :orders, :payment_method, true
    change_column_null :orders, :status, true
    change_column_default :orders, :payment_method, nil
    change_column_default :orders, :status, nil
    remove_column :orders, :payment_method if column_exists?(:orders, :payment_method)

    remove_column :users, :phone if column_exists?(:users, :phone)
    remove_column :users, :name if column_exists?(:users, :name)
  end
end
