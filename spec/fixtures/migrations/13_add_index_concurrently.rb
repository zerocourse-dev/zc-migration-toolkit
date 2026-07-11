# SAFE: CONCURRENTLY builds without blocking writes (needs disable_ddl_transaction!).
class IndexOrdersOnState < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :orders, :state, algorithm: :concurrently
  end
end
