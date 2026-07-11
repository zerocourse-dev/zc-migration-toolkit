# UNSAFE: change_column_null(..., false) scans the whole table under ACCESS EXCLUSIVE.
class RequireEmailOnUsers < ActiveRecord::Migration[8.1]
  def change
    change_column_null :users, :email, false
  end
end
