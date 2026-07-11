# SAFE: on modern PostgreSQL a constant default is a catalog-only change.
class AddStateToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :state, :string, default: "pending", null: true
  end
end
