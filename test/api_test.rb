ENV["APP_ENV"] = "test"
ENV["POYBOX_DATABASE"] = ":memory:"

require_relative "../app/server"
require "minitest/autorun"
require "rack/test"

ActiveRecord::Migration.verbose = false
ActiveRecord::MigrationContext.new(File.join(PoyBox::ROOT, "db", "migrate")).migrate

class ApiTest < Minitest::Test
  include Rack::Test::Methods

  def app = PoyBox::Server

  def setup
    Document.delete_all
  end

  def send_json(method, path, data)
    public_send(method, path, JSON.generate(data), "CONTENT_TYPE" => "application/json")
  end

  def body = JSON.parse(last_response.body)

  def test_schema_has_endpoints_and_validations
    get "/api/schema/document"

    assert_equal %w[all create destroy find update], body["endpoints"].keys.sort
    assert_equal({ "presence" => true, "length" => { "maximum" => 200 } },
                 body["attributes"]["title"]["validations"])
    assert body["attributes"]["id"]["readonly"]
  end

  def test_create_and_list
    send_json :post, "/api/documents", { title: "メモ", body: "# 見出し", id: 999 }

    assert_equal 201, last_response.status
    refute_equal 999, body["id"]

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
    path = "/api/documents/#{body['id']}"

    get "/api/documents"
    assert_equal [["議事録", "仕事/議事録"], ["そのまま", ""]], body.map { |d| d.values_at("title", "directory") }

    send_json :patch, path, { title: "改題" }
    assert_equal "仕事/議事録", body["directory"]
    send_json :patch, path, { directory: nil }
    assert_equal "", body["directory"]
  end

  def test_directory_is_normalized
    { " /仕事// 議事録 / " => "仕事/議事録", "仕事／議事録" => "仕事/議事録", " / " => "" }.each do |input, expected|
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
    path = "/api/documents/#{body['id']}"

    send_json :patch, path, { body: "**太字**", body_html: "<script>" }
    assert_equal "<p><strong>太字</strong></p>\n", body["body_html"]

    get path
    assert_equal "**太字**", body["body"]
    assert_equal "<p><strong>太字</strong></p>\n", body["body_html"]

    get "/api/documents"
    refute body.first.key?("body_html")
  end

  def test_update_and_destroy
    document = Document.create!(title: "before")

    send_json :patch, "/api/documents/#{document.id}", { title: "after" }
    assert_equal "after", body["title"]

    delete "/api/documents/#{document.id}"
    assert_equal 204, last_response.status

    get "/api/documents/#{document.id}"
    assert_equal 404, last_response.status
  end

  def test_rejects_bad_requests
    post "/api/documents", "title=x"
    assert_equal 415, last_response.status

    post "/api/documents", "{", "CONTENT_TYPE" => "application/json"
    assert_equal 400, last_response.status
  end
end
