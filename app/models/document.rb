# サーバ側のドキュメント。body は Markdown のまま保存する。
class Document < ActiveRecord::Base
  # クライアントに見せる属性。ここに無いものはスキーマにも JSON にも出ない。
  ATTRIBUTES = {
    "id" => { type: "integer", readonly: true },
    "title" => { type: "string", readonly: false },
    "directory" => { type: "string", readonly: false },
    "body" => { type: "text", readonly: false },
    "body_html" => { type: "text", readonly: true },
    "created_at" => { type: "datetime", readonly: true },
    "updated_at" => { type: "datetime", readonly: true }
  }.freeze

  WRITABLE = ATTRIBUTES.reject { |_name, definition| definition[:readonly] }.keys.freeze

  # ディレクトリは任意で、空文字は指定なし。"仕事/議事録" のように / で区切ると階層になる。
  # 余分な / や空白を取り除いて、同じディレクトリが別の書き方で増えないようにする
  normalizes :directory, apply_to_nil: true, with: ->(directory) {
    directory.to_s.tr("／", "/").split("/").map(&:strip).reject(&:empty?).join("/")
  }

  validates :title, presence: true, length: { maximum: 200 }
  validates :directory, length: { maximum: 200 }

  def body_html = Markdown.to_html(body)

  # 一覧では body_html を使わないので、list: true で変換を省く
  def as_json(options = nil)
    json = super(only: ATTRIBUTES.keys)
    json["body_html"] = body_html unless options && options[:list]
    json
  end
end
