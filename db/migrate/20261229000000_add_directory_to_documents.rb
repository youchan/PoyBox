class AddDirectoryToDocuments < ActiveRecord::Migration[8.1]
  def change
    # 空文字は「ディレクトリ指定なし」
    add_column :documents, :directory, :string, null: false, default: ""
  end
end
