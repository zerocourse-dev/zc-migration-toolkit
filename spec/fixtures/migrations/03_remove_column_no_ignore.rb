# UNSAFE: dropping a column the running app still selects raises UndefinedColumn.
class RemoveLegacyFlagFromUsers < ActiveRecord::Migration[8.1]
  def change
    remove_column :users, :legacy_flag
  end
end
