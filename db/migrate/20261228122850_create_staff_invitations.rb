class CreateStaffInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :staff_invitations do |t|
      t.string :email_address, null: false
      t.string :name
      t.references :invited_by, null: false, foreign_key: { to_table: :users }
      t.datetime :accepted_at
      t.timestamps
    end
    # One open invitation per email address
    add_index :staff_invitations, :email_address, unique: true, where: "accepted_at IS NULL"
  end
end
