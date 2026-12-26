# frozen_string_literal: true

require "rack/mock"
require "shiori/dashboard"

RSpec.describe Shiori::Dashboard do
  let(:files) do
    {
      "shiori.yml" => "site: {title: Tom & Jerry}",
      "layouts/application.html.erb" => '<img src="/images/logo.png"><%= content %>',
      "layouts/post.html.erb" => "<%= post.html %>",
      "layouts/page.html.erb" => "",
      "content/posts/hi.md" => <<~MD,
        ---
        title: <b>Hi
        date: 2026-01-01
        description: D
        ---
        ![A](/images/a%20b.png) [x](/gone/)
      MD
      "content/posts/wip.md" => "---\ntitle: Work\ndate: 2026-01-02\ndraft: true\n---\n",
      "public/images/a b.png" => "png",
      "public/images/logo.png" => "png",
      "public/images/old.jpg" => "x" * 500_001,
      "public/robots.txt" => "User-agent: *",
      "public/files/cv.pdf" => "pdf"
    }
  end

  def get(path = "/_shiori/", drafts: false, **env)
    in_site(files) do |root|
      app = described_class.new(->(_) { [200, {}, ["site"]] }, root, drafts:)
      response = Rack::MockRequest.new(app).get(path, "REMOTE_ADDR" => "127.0.0.1", **env)
      expect(root.join("dist")).not_to exist
      response
    end
  end

  it "shows posts, drafts, and problems, escaped" do
    body = get.body

    expect(body).to include("Tom &amp; Jerry", '<a href="/hi/">&lt;b&gt;Hi</a>', "/gone/ is not in the site")
    expect(body).to include("1 published, 1 draft", "description is missing", "--drafts")
    expect(body).not_to include('href="/wip/"')
    expect(get(drafts: true).body).to include('href="/wip/"').and(not_include("--drafts"))
  end

  it "shows how assets are used" do
    cards = get.body.scan(%r{<li>\s*<a class="thumb".*?</li>}m).to_h { |card| [card[/Open ([^"]+)"/, 1], card] }

    expect(cards["public/images/a b.png"]).to include("Used in posts/hi.md", 'data-copy="![](/images/a%20b.png)"')
    expect(cards["public/images/logo.png"]).to include("Used in layouts or styles")
    expect(cards["public/images/old.jpg"]).to include("Not used", "Large", "500 KB")
    expect(cards["public/robots.txt"]).to not_include("Not used")
    expect(cards["public/files/cv.pdf"]).to include("Not used", 'data-copy="[cv.pdf](/files/cv.pdf)"')
  end

  it "knows that the main stylesheet imports others" do
    files["assets/css/application.css"] = '@import "./cards.css";'
    files["assets/css/cards.css"] = ".card { color: red }"

    expect(get.body[%r{Open assets.*?</li>}m]).to include("Used in layouts or styles").and(not_include("Copy Markdown"))
  end

  it "shows build errors" do
    files["content/posts/hi.md"] = "no front matter <x>"
    response = get

    expect(response.status).to eq(500)
    expect(response.body).to include("content/posts/hi.md: front matter", "The site has an error")
  end

  it "leaves other paths to the site" do
    expect(get("/").body).to eq("site")
    expect(get("/_shiori").location).to eq("/_shiori/")
  end

  it "is not available to other computers" do
    expect(get("REMOTE_ADDR" => "192.168.0.9").status).to eq(403)
  end
end
