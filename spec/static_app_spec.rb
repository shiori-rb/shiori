# frozen_string_literal: true

require "rack/mock"
require "shiori/static_app"

RSpec.describe Shiori::StaticApp do
  def app_for(files)
    in_site(files) do |root|
      app = described_class.new.tap { |a| a.output = Shiori::Output.new(root, "dist") }
      yield Rack::MockRequest.new(app)
    end
  end

  let(:files) do
    { "dist/index.html" => "home", "dist/about/index.html" => "about", "dist/a b.css" => "css", "secret.txt" => "no" }
  end

  it "serves files and directory indexes" do
    app_for(files) do |request|
      expect(request.get("/").body).to eq("home")
      expect(request.get("/about/")).to have_attributes(status: 200, body: "about")
      expect(request.get("/a%20b.css").headers["content-type"]).to eq("text/css; charset=utf-8")
      expect(request.head("/").body).to be_empty
    end
  end

  it "redirects directories to a trailing slash on the same host" do
    app_for(files) do |request|
      expect(request.get("/about")).to have_attributes(status: 302, location: "/about/")
      expect(request.get("/", "PATH_INFO" => "//about").location).to eq("/about/")
    end
  end

  it "follows the site's redirects without making them permanent" do
    app_for(files.merge("dist/_redirects" => "/me /about/ 301\n/me/ /about/ 301\n")) do |request|
      expect(request.get("/me")).to have_attributes(status: 302, location: "/about/")
      expect(request.get("/me/")).to have_attributes(status: 302, location: "/about/")
      expect(request.get("/about/").status).to eq(200)
    end
  end

  it "reads a hand-written _redirects file" do
    rules = "# Olá, comment\n\n/broken\n/a /about/\n/a /other/ 301\n"
    app_for(files.merge("dist/_redirects" => rules)) do |request|
      expect(request.get("/a").location).to eq("/about/")
      expect(request.get("/broken").status).to eq(404)
    end
  end

  it "does not leave the output directory" do
    app_for(files) do |request|
      %w[/../secret.txt /%2e%2e/secret.txt /about/..%2f..%2fsecret.txt /%00 /%ff /a%20b.css/].each do |path|
        expect(request.get("/", "PATH_INFO" => path).status).to eq(404), path
      end
    end
  end

  it "uses the site's 404 page" do
    app_for(files.merge("dist/404.html" => "lost")) do |request|
      expect(request.get("/nope")).to have_attributes(status: 404, body: "lost")
    end
  end

  it "rejects other methods" do
    app_for(files) { |request| expect(request.post("/").status).to eq(405) }
  end

  it "explains why there is nothing to serve" do
    app = described_class.new.tap { |a| a.failure = "Build failed: <oops>" }

    expect(Rack::MockRequest.new(app).get("/")).to have_attributes(status: 503, body: /Build failed: &lt;oops&gt;/)
  end
end
