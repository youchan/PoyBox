require_relative "test_helper"

class MigrationTest < Minitest::Test
  include DocumentFiles

  Row = MoveDocumentsToFiles::Row

  def teardown
    Row.delete_all
  end

  def migrate = MoveDocumentsToFiles.new.up

  def test_documents_in_the_database_are_written_to_files
    time = Time.utc(2026, 12, 30, 1, 2, 3)
    Row.create!(title: "メモ", directory: "仕事", body: "一", updated_at: time)
    Row.create!(title: "メモ", directory: "仕事", body: "二")
    Row.create!(title: "a/b", body: "三")
    Row.create!(title: "あ" * 200, body: "四")

    # 2回実行しても増えない
    2.times { migrate }

    long = "#{"あ" * 80}.md"
    assert_equal ["a／b.md", long, "仕事", "仕事/メモ (2).md", "仕事/メモ.md"].sort, files
    assert_equal %w[一 二 三 四], ["仕事/メモ.md", "仕事/メモ (2).md", "a／b.md", long].map { |name| read(name) }
    assert_equal time, Document.find("仕事/メモ").updated_at
    assert_equal 4, Row.count
  end

  def test_existing_files_are_kept
    write "メモ.md", "もとから"
    Row.create!(title: "メモ", body: "DB")
    migrate

    assert_equal %w[もとから DB], [read("メモ.md"), read("メモ (2).md")]
  end
end
