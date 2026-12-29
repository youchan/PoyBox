# models → components の順に読み込まれたあと、最後に実行される。
# スキーマを読み込んでからでないとモデルが使えないので、start はブロックの中で呼ぶ。
Funicular.load_schemas({ Document => "document" }) do
  Funicular.start(container: "app") do |router|
    router.get("/", to: DocumentList, as: "root")
    router.get("/documents/:id", to: DocumentPage, as: "document")
  end
end
