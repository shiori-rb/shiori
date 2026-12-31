# frozen_string_literal: true

require "json"
require "rack/mock"
require "shiori/live_reload"
require "shiori/static_app"

RSpec.describe Shiori::LiveReload do
  let(:site) { Shiori::StaticApp.new }

  def request(type: "text/html; charset=utf-8", body: "<p>Olá</p>")
    Rack::MockRequest.new(described_class.new(->(_) { [200, { "content-type" => type }, [body].compact] }, site))
  end

  it "adds the script to HTML and to nothing else" do
    expect(request.get("/").body).to start_with("<p>Olá</p><script data-version=\"\">").and(end_with("</script>"))
    expect(request(type: "text/css", body: "a {}").get("/").body).to eq("a {}")
    expect(request(body: nil).head("/").body).to be_empty
  end

  it "tells the browser about new versions and errors" do
    status = -> { JSON.parse(request.get("/_shiori/status").body) }
    expect(status.call).to eq("version" => nil, "error" => nil)

    site.output = :first
    first = status.call["version"]
    site.failure = "Build failed"
    expect(status.call).to eq("version" => first, "error" => "Build failed")

    site.output = :second
    expect(status.call).to include("error" => nil).and(satisfy { |now| now["version"] > first })
  end
end
