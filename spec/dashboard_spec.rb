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
        It's ![A](/images/a%20b.png) [x](/gone/) [y](/gone/) [z](https://example.org/)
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

  it "starts with the drafts and what they need" do
    body = get.body

    expect(body).to include("Tom &amp; Jerry", "1 draft in progress", "text is missing", "description is missing")
    expect(body).to include("1 published post<", "0 pages<").and(not_include("publish wip"))
    expect(body).to include('href="/_shiori/content/posts/hi.md">&lt;b&gt;Hi</a>', "/gone/ is not in the site")
    expect(body).not_to include('class="grid"')
  end

  it "gives the command to publish a draft that is ready" do
    files["content/posts/wip.md"] = "---\ntitle: Work\ndate: 2026-01-02\ndescription: D\ndraft: true\n---\nText\n"

    expect(get.body).to include("Ready to publish", 'data-copy="shiori publish wip"')
    expect(get("/_shiori/content/posts/wip.md").body).to include('data-copy="shiori publish wip"')
  end

  it "keeps suggestions apart from problems" do
    files["content/posts/hi.md"] = "---\ntitle: #{'t' * 61}\ndate: 2026-01-01\ndescription: D\n---\nText\n"
    files.delete("content/posts/wip.md")

    expect(get.body).to include("No drafts in progress", "Nothing to fix", "<summary>1 suggestion</summary>")
    expect(get("/_shiori/posts/").body).not_to include("1 problem")
  end

  it "lists posts with links to their own pages" do
    body = get("/_shiori/posts/").body

    expect(body).to include("1 published, 1 draft", 'href="/_shiori/content/posts/wip.md"', "1 problem")
    expect(body).not_to include('href="/hi/"')
    expect(get("/_shiori/pages/").body).to include("0 published, 0 drafts")
  end

  it "shows the numbers and problems of one post" do
    body = get("/_shiori/content/posts/hi.md").body

    expect(body).to include("<b>4</b> Words", "<b>1 min</b>", "<b>1</b> Image<", "<b>2</b> Links to this site")
    expect(body).to include("<b>1</b> Links to other sites", "/gone/ is not in the site", "public/images/a b.png")
    expect(body).to include('href="/hi/">Open the preview').and(not_include("description is missing"))
  end

  it "links to the preview of a draft only when there is one" do
    path = "/_shiori/content/posts/wip.md"

    expect(get(path).body).to include("To preview this", "description is missing").and(not_include('href="/wip/"'))
    expect(get(path, drafts: true).body).to include('href="/wip/"').and(not_include("To preview this draft"))
  end

  it "shows how assets are used" do
    found = get("/_shiori/assets/").body.scan(%r{<li>\s*<a class="thumb".*?</li>}m)
    cards = found.to_h { |card| [card[/Open ([^"]+)"/, 1], card] }

    expect(cards["public/images/a b.png"]).to include(">&lt;b&gt;Hi</a>", 'data-copy="![](/images/a%20b.png)"')
    expect(cards["public/images/logo.png"]).to include("Used in layouts or styles")
    expect(cards["public/images/old.jpg"]).to include("Not used", "Large", "500 KB")
    expect(cards["public/robots.txt"]).to not_include("Not used")
    expect(cards["public/files/cv.pdf"]).to include("Not used", 'data-copy="[cv.pdf](/files/cv.pdf)"')
  end

  it "knows that the main stylesheet imports others" do
    files["assets/css/application.css"] = '@import "./cards.css";'
    files["assets/css/cards.css"] = ".card { color: red }"

    card = get("/_shiori/assets/").body[%r{Open assets.*?</li>}m]
    expect(card).to include("Used in layouts or styles").and(not_include("Copy Markdown"))
  end

  it "has help with the commands for this site" do
    expect(get("/_shiori/posts/").body).to include("<code>shiori check</code>", "shiori post new &quot;My title&quot;")
    files["Gemfile"] = ""
    expect(get.body).to include("<code>bundle exec shiori check</code>")
  end

  it "shows build errors" do
    files["content/posts/hi.md"] = "no front matter <x>"
    response = get

    expect(response.status).to eq(500)
    expect(response.body).to include("content/posts/hi.md: front matter", "The site has an error")
  end

  it "leaves other paths to the site" do
    expect(get("/").body).to eq("site")
    expect(get("/_shiorix").body).to eq("site")
    expect(get("/_shiori").location).to eq("/_shiori/")
    expect(get("/_shiori/posts").location).to eq("/_shiori/posts/")
    expect(get("/_shiori/shiori.yml").status).to eq(404)
  end

  it "is not available to other computers" do
    expect(get("REMOTE_ADDR" => "192.168.0.9").status).to eq(403)
  end
end
