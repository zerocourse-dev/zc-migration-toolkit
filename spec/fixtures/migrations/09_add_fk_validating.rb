# UNSAFE: add_foreign_key without validate: false scans both tables under lock.
class AddOrdersUserFk < ActiveRecord::Migration[8.1]
  def change
    add_foreign_key :orders, :users
  end
end
