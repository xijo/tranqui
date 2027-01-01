# SQLite can't alter most things in place, so Rails rebuilds the table (copy, drop, create, copy back) for add_foreign_key,
# remove_column, change_column, change_column_null, change_column_default, rename_column and some add_columns. It switches
# foreign keys off for that, but inside a transaction SQLite ignores the switch, and dropping the old table then runs
# ON DELETE CASCADE on every table that references it. That deleted all review items on 2026-12-31 (docs/DECISIONS.md #17).
#
# This guard refuses such a rebuild while foreign keys are on and a transaction is open, so a migration that forgot
# `disable_ddl_transaction!` fails before it touches any data.
module SqliteRebuildGuard
  class UnsafeRebuild < ActiveRecord::MigrationError; end

  private
    def alter_table(table_name, *, **)
      if transaction_open? && query_value("PRAGMA foreign_keys").to_i == 1
        raise UnsafeRebuild, "Rebuilding #{table_name} inside a transaction would cascade deletes through its foreign keys. " \
                             "Add `disable_ddl_transaction!` to the migration (see docs/DECISIONS.md #17)."
      end
      super
    end
end

ActiveSupport.on_load(:active_record_sqlite3adapter) { prepend SqliteRebuildGuard }
