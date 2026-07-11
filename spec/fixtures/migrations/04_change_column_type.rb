# UNSAFE: changing a column type rewrites the table under ACCESS EXCLUSIVE.
class WidenAmountOnPayments < ActiveRecord::Migration[8.1]
  def change
    change_column :payments, :amount, :bigint
  end
end
