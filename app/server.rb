require_relative "../config/environment"

module PoyBox
  class Server < Sinatra::Base
    PICORUBY_FILES = %w[init.iife.js picoruby.js picoruby.wasm irb-gems.json].freeze

    set :root, ROOT
    set :public_folder, File.join(ROOT, "public")
    set :views, File.join(ROOT, "views")
    set :bundle, FunicularBundle.new(
      source_dir: File.join(ROOT, "app", "funicular"),
      output: File.join(ROOT, "tmp", "funicular", settings.environment.to_s, "app.mrb"),
      env: settings.environment.to_s
    )

    helpers do
      def json(data, status_code = 200)
        content_type :json
        status status_code
        JSON.generate(data.as_json)
      end

      # Funicular::Model は { errors: { 属性 => [メッセージ] } } を受け取ると、
      # クライアント側のバリデーションと同じ Errors としてコールバックに渡す
      def save(document, status_code)
        if document.save
          json(document, status_code)
        else
          json({ errors: document.errors }, 422)
        end
      end

      def document_params
        # JSON 以外は受け付けない。別サイトのフォームからは送れなくなる
        halt json({ error: "Content-Type must be application/json" }, 415) unless request.media_type == "application/json"

        data = JSON.parse(request.body.read)
        halt json({ error: "JSON object expected" }, 400) unless data.is_a?(Hash)
        data.slice(*Document::WRITABLE)
      rescue JSON::ParserError
        halt json({ error: "invalid JSON" }, 400)
      end

      def find_document
        Document.find(params[:splat].first) || halt(json({ error: "document not found" }, 404))
      end
    end

    # --- Object REST Mapper 用のスキーマ ---
    # Funicular.load_schemas が起動時に取りに来る。バリデーションは Document の
    # 定義から自動で入る。Rails のルートが無いので endpoints は手で書く。
    get "/api/schema/document" do
      json Funicular::Schema.build(
        Document,
        attributes: Document::ATTRIBUTES,
        endpoints: {
          "all" => { method: "GET", path: "/api/documents" },
          "find" => { method: "GET", path: "/api/documents/:id" },
          "create" => { method: "POST", path: "/api/documents" },
          "update" => { method: "PATCH", path: "/api/documents/:id" },
          "destroy" => { method: "DELETE", path: "/api/documents/:id" }
        }
      )
    end

    # --- REST API ---
    # id は "仕事/議事録/メモ" のようなパス。%2F は rack-protection が / に戻すので、* で受ける
    get("/api/documents") { json Document.all.map { |document| document.as_json(list: true) } }
    get("/api/documents/*") { json find_document }
    post("/api/documents") { save Document.new(document_params), 201 }

    patch "/api/documents/*" do
      document = find_document
      document.assign_attributes(document_params)
      save document, 200
    end

    delete "/api/documents/*" do
      find_document.destroy
      status 204
    end

    # --- アセット ---
    get "/assets/app.mrb" do
      send_file settings.bundle.path, type: "application/octet-stream"
    end

    get "/picoruby/:file" do
      pass unless PICORUBY_FILES.include?(params[:file])
      variant = settings.production? ? "dist" : "debug"
      send_file File.join(Funicular::VENDOR_PICORUBY_DIR, variant, params[:file])
    end

    # --- 画面 ---
    # URL の解釈は app/funicular/initializer.rb のルータに任せ、同じ HTML を返す
    ["/", "/documents"].each do |path|
      get path do
        settings.bundle.path # コンパイルエラーをこのページで見せる
        erb :index
      end
    end
  end
end
