# サーバ側のドキュメント。body は Markdown のまま保存する。
class Document < ActiveRecord::Base
  # クライアントに見せる属性。ここに無いものはスキーマにも JSON にも出ない。
  ATTRIBUTES = {
    "id" => { type: "integer", readonly: true },
    "title" => { type: "string", readonly: false },
    "body" => { type: "text", readonly: false },
    "created_at" => { type: "datetime", readonly: true },
    "updated_at" => { type: "datetime", readonly: true }
  }.freeze

  WRITABLE = ATTRIBUTES.reject { |_name, definition| definition[:readonly] }.keys.freeze

  validates :title, presence: true, length: { maximum: 200 }

  def as_json(_options = nil)
    super(only: ATTRIBUTES.keys)
  end
end
