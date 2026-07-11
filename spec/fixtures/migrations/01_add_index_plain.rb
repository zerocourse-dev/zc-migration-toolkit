# UNSAFE: plain add_index takes a SHARE lock and blocks writes for the whole build.
class AddIndexOnUsersEmail < ActiveRecord::Migration[8.1]
  def change
    add_index :users, :email
  end
end
