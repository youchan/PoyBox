# documents テーブルの中身を POYBOX_DOCUMENTS の下の .md ファイルに書き出す。
# テーブルは控えとして残す。アプリからはもう読み書きしない。
class MoveDocumentsToFiles < ActiveRecord::Migration[8.1]
  class Row < ActiveRecord::Base
    self.table_name = "documents"
  end

  def up
    Row.order(:id).each { |row| export(row) }
  end

  def down
    # テーブルには触っていないので、戻すものはない
  end

  private

  def export(row)
    directory = Document.normalize_directory(row.directory).split("/").map { |name| shorten(name, 255) }.join("/")
    title = Document.normalize_name(row.title).presence || "無題"
    title = shorten(title, 240) if title.bytesize > 252

    # 同じ名前があれば「メモ (2)」のように番号を付ける
    (1..).each do |number|
      name = number == 1 ? title : "#{title[0, 190]} (#{number})"
      document = Document.new(title: name, directory: directory, body: row.body)
      path = [directory, name].reject(&:empty?).join("/")

      # 途中で失敗したあとにもう一度実行しても、同じものを二重に書き出さない
      unless Document.find(path)&.body == row.body
        unless document.save
          next if document.errors.of_kind?(:title, :taken)

          raise "「#{row.title}」を書き出せません: #{document.errors.full_messages.join(', ')}"
        end
        File.utime(row.updated_at, row.updated_at, Document.file_for(document.id))
      end

      original = [row.directory, row.title].reject(&:empty?).join("/")
      say "#{path}.md#{" ← #{original}（名前を変えました）" unless path == original}"
      return
    end
  end

  def shorten(name, bytes) = name.truncate_bytes(bytes, omission: "")
end
