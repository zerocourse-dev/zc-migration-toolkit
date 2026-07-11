# UNSAFE: renames break every reader deployed before the rename.
class RenameUsersHandle < ActiveRecord::Migration[8.1]
  def change
    rename_column :users, :handle, :username
  end
end
