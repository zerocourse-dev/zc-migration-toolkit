# UNSAFE: one giant UPDATE holds row locks and bloats WAL in a single transaction.
class BackfillUsersScore < ActiveRecord::Migration[8.1]
  def up
    execute("UPDATE users SET score = 0 WHERE score IS NULL")
  end

  def down; end
end
