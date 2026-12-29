# サーバ側のドキュメント。body は Markdown のまま保存する。
class Document < ActiveRecord::Base
  # クライアントに見せる属性。ここに無いものはスキーマにも JSON にも出ない。
  ATTRIBUTES = {
    "id" => { type: "integer", readonly: true },
    "title" => { type: "string", readonly: false },
    "body" => { type: "text", readonly: false },
    "body_html" => { type: "text", readonly: true },
    "created_at" => { type: "datetime", readonly: true },
    "updated_at" => { type: "datetime", readonly: true }
  }.freeze

  WRITABLE = ATTRIBUTES.reject { |_name, definition| definition[:readonly] }.keys.freeze

  validates :title, presence: true, length: { maximum: 200 }

  def body_html = Markdown.to_html(body)

  # 一覧では body_html を使わないので、list: true で変換を省く
  def as_json(options = nil)
    json = super(only: ATTRIBUTES.keys)
    json["body_html"] = body_html unless options && options[:list]
    json
  end
end
