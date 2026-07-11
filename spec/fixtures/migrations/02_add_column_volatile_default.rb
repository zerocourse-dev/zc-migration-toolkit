# UNSAFE: a volatile default is evaluated per-row and forces a full table rewrite.
class AddUuidToOrders < ActiveRecord::Migration[8.1]
  def change
    add_column :orders, :public_id, :uuid, default: -> { "gen_random_uuid()" }
  end
end
