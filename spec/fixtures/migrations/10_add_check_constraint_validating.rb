# UNSAFE: a validating CHECK constraint scans the whole table under lock.
class CheckPositiveAmounts < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :payments, "amount > 0", name: "payments_amount_positive"
  end
end
