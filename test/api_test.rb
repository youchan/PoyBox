require_relative "test_helper"

class ApiTest < Minitest::Test
  include Rack::Test::Methods
  include DocumentFiles

  def app = PoyBox::Server

  def send_json(method, path, data)
    public_send(method, path, JSON.generate(data), "CONTENT_TYPE" => "application/json")
  end

  # クライアントと同じく、id を丸ごと1つのセグメントとしてエンコードする
  def api_path(id) = "/api/documents/#{URI.encode_www_form_component(id).gsub("+", "%20")}"

  def body = JSON.parse(last_response.body)

  def test_schema_has_endpoints_and_validations
    get "/api/schema/document"

    assert_equal %w[all create destroy find update], body["endpoints"].keys.sort
    assert_equal({ "presence" => true, "length" => { "maximum" => 200 } },
                 body["attributes"]["title"]["validations"])
    assert body["attributes"]["id"]["readonly"]
  end

  def test_create_and_list
    send_json :post, "/api/documents", { title: "メモ", body: "# 見出し", id: "x" }

    assert_equal 201, last_response.status
    assert_equal "メモ", body["id"]

    get "/api/documents"
    assert_equal [["メモ", "# 見出し"]], body.map { |d| d.values_at("title", "body") }
  end

  def test_create_without_title_returns_errors
    send_json :post, "/api/documents", { title: "" }

    assert_equal 422, last_response.status
    assert_equal ["title"], body["errors"].keys
  end

  def test_directory_is_optional
    send_json :post, "/api/documents", { title: "そのまま" }
    assert_equal "", body["directory"]
    send_json :post, "/api/documents", { title: "議事録", directory: "仕事/議事録" }
    assert_equal "仕事/議事録", body["directory"]
    path = api_path(body["id"])

    touch "そのまま.md", 60
    get "/api/documents"
    assert_equal [["議事録", "仕事/議事録"], ["そのまま", ""]], body.map { |d| d.values_at("title", "directory") }

    send_json :patch, path, { title: "改題" }
    assert_equal "仕事/議事録", body["directory"]
    send_json :patch, api_path(body["id"]), { directory: nil }
    assert_equal "", body["directory"]
  end

  def test_directory_is_normalized
    { " /仕事// 議事録 / " => "仕事/議事録", "私用／議事録" => "私用/議事録", " / " => "" }.each do |input, expected|
      send_json :post, "/api/documents", { title: "メモ", directory: input }
      assert_equal expected, body["directory"], input.inspect
    end

    send_json :post, "/api/documents", { title: "メモ", directory: "a" * 201 }
    assert_equal 422, last_response.status
    assert_equal ["directory"], body["errors"].keys
  end

  def test_body_html_is_returned_for_a_single_document
    send_json :post, "/api/documents", { title: "メモ", body: "# 見出し" }
    assert_equal "<h1>見出し</h1>\n", body["body_html"]
    path = api_path(body["id"])

    send_json :patch, path, { body: "**太字**", body_html: "<script>" }
    assert_equal "<p><strong>太字</strong></p>\n", body["body_html"]

    get path
    assert_equal "**太字**", body["body"]
    assert_equal "<p><strong>太字</strong></p>\n", body["body_html"]

    get "/api/documents"
    refute body.first.key?("body_html")
  end

  def test_update_and_destroy
    write "before.md", "本文"

    send_json :patch, api_path("before"), { title: "after" }
    assert_equal ["after", "after", "本文"], body.values_at("id", "title", "body")
    assert_equal ["after.md"], files

    delete api_path("after")
    assert_equal 204, last_response.status
    assert_empty files

    get api_path("after")
    assert_equal 404, last_response.status
  end

  def test_rejects_bad_requests
    post "/api/documents", "title=x"
    assert_equal 415, last_response.status

    post "/api/documents", "{", "CONTENT_TYPE" => "application/json"
    assert_equal 400, last_response.status
  end

  def test_documents_are_stored_as_files
    send_json :post, "/api/documents", { title: "キックオフ", directory: "仕事/議事録", body: "# 本文\n" }

    assert_equal "仕事/議事録/キックオフ", body["id"]
    assert_equal ["仕事", "仕事/議事録", "仕事/議事録/キックオフ.md"], files
    assert_equal "# 本文\n", read("仕事/議事録/キックオフ.md")
  end

  def test_files_changed_outside_are_reflected
    write "外/メモ.md", "一"
    write ".git/中.md", "x"
    write "画像.png", "x"
    get "/api/documents"
    assert_equal ["外/メモ"], body.map { |d| d["id"] }

    write "外/メモ.md", "二"
    get api_path("外/メモ")
    assert_equal "二", body["body"]
  end

  def test_moving_removes_only_empty_directories
    write "a/b/メモ.md", "本文"
    write "a/残る.txt", "x"

    send_json :patch, api_path("a/b/メモ"), { directory: "c" }
    assert_equal ["a", "a/残る.txt", "c", "c/メモ.md"], files
    assert_equal "本文", read("c/メモ.md")
  end

  def test_existing_files_are_never_overwritten
    write "a.md", "A"
    write "b.md", "B"

    send_json :post, "/api/documents", { title: "a", body: "x" }
    assert_equal [422, ["title"]], [last_response.status, body["errors"].keys]
    send_json :patch, api_path("b"), { title: "a" }
    assert_equal [422, ["title"]], [last_response.status, body["errors"].keys]
    send_json :post, "/api/documents", { title: "x", directory: "a.md" }
    assert_equal [422, ["directory"]], [last_response.status, body["errors"].keys]
    assert_equal %w[A B], [read("a.md"), read("b.md")]
  end

  def test_names_stay_inside_the_root
    send_json :post, "/api/documents", { title: "../../x", directory: "../.git/a\\b" }
    assert_equal "．./．git/a＼b/．.／..／x", body["id"]
    get api_path(body["id"])
    assert_equal 200, last_response.status

    Dir.mktmpdir do |outside|
      File.write(File.join(outside, "secret.md"), "secret")
      File.symlink(outside, File.join(Document.root, "link"))
      File.symlink(File.join(outside, "secret.md"), File.join(Document.root, "link2.md"))
      relative = "../#{File.basename(outside)}/secret"

      [relative, "x/../#{relative}", "link/secret", "link2", ".git/x", "a\0b", "", "/etc/x", "\xff"].each do |id|
        assert_nil Document.find(id), id.inspect
        get api_path(id)
        refute_equal "secret", (body["body"] if last_response.ok? && body.is_a?(Hash)), id.inspect
      end
      send_json :post, "/api/documents", { title: "x", directory: "link" }
      assert_equal 422, last_response.status
      assert_equal ["secret.md"], Dir.children(outside)
    end
  end

  def test_titles_with_url_characters
    ["C++ 100%", "a%2Fb", "q?x=1&y#z", "50%2e", "a;b:c*"].each do |title|
      send_json :post, "/api/documents", { title: title }
      assert_equal title, body["id"]
      get api_path(title)
      assert_equal title, body["title"]
      delete api_path(title)
      assert_equal 204, last_response.status
    end
  end

  def test_title_must_fit_in_a_file_name
    send_json :post, "/api/documents", { title: "あ" * 84 }
    assert_equal 201, last_response.status
    send_json :post, "/api/documents", { title: "あ" * 85 }
    assert_equal [422, ["title"]], [last_response.status, body["errors"].keys]
  end

  def test_unchanged_values_do_not_rewrite_the_file
    write " 外 .md", "一\r\n二"
    send_json :patch, api_path(" 外 "), { title: " 外 ", directory: "", body: "一\n二" }

    assert_equal " 外 ", body["id"]
    assert_equal "一\r\n二", read(" 外 .md")
  end

  def test_files_in_other_encodings_are_kept
    sjis = "日本語".encode("Shift_JIS").b
    write "sjis.md", sjis

    get "/api/documents"
    assert_equal 200, last_response.status
    send_json :patch, api_path("sjis"), { body: "x" }
    assert_equal [422, ["body"]], [last_response.status, body["errors"].keys]
    assert_equal sjis, read("sjis.md").b
  end
end
