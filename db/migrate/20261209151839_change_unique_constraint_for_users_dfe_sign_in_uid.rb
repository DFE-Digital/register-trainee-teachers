# frozen_string_literal: true

class ChangeUniqueConstraintForUsersDfESignInUid < ActiveRecord::Migration[7.2]
  disable_ddl_transaction!

  def up
    add_active_users_index
    remove_index :users, name: "index_users_on_dfe_sign_in_uid" if index_name_exists?(:users, "index_users_on_dfe_sign_in_uid")
  end

  def down
    add_all_users_index
    remove_index :users, name: "index_unique_active_dfe_sign_in_uids" if index_name_exists?(:users, "index_unique_active_dfe_sign_in_uids")
  end

private

  def add_active_users_index
    drop_index_if_invalid("index_unique_active_dfe_sign_in_uids")
    return if index_name_exists?(:users, "index_unique_active_dfe_sign_in_uids")

    add_index :users,
              :dfe_sign_in_uid,
              unique: true,
              where: "discarded_at IS NULL",
              name: "index_unique_active_dfe_sign_in_uids",
              algorithm: :concurrently
  end

  def add_all_users_index
    drop_index_if_invalid("index_users_on_dfe_sign_in_uid")
    return if index_name_exists?(:users, "index_users_on_dfe_sign_in_uid")

    add_index :users,
              :dfe_sign_in_uid,
              unique: true,
              name: "index_users_on_dfe_sign_in_uid",
              algorithm: :concurrently
  end

  # A failed CREATE INDEX CONCURRENTLY leaves an invalid index that index_exists? still sees.
  def drop_index_if_invalid(name)
    return unless index_name_exists?(:users, name)
    return if index_valid?(name)

    remove_index :users, name:
  end

  def index_valid?(name)
    connection.select_value(<<~SQL.squish)
      SELECT i.indisvalid
      FROM pg_index i
      JOIN pg_class c ON c.oid = i.indexrelid
      WHERE c.relname = #{connection.quote(name)}
    SQL
  end
end
