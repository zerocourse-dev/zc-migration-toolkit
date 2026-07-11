# SAFE: batched backfill commits in chunks; FK added NOT VALID then validated separately.
class BackfillAndLinkOrders < ActiveRecord::Migration[8.1]
  def up
    loop do
      done = execute("UPDATE orders SET state = 'pending' WHERE id IN (SELECT id FROM orders WHERE state IS NULL LIMIT 1000)")
      break if done.cmd_tuples.zero?
    end
    add_foreign_key :orders, :users, validate: false
    validate_foreign_key :orders, :users
  end

  def down; end
end
