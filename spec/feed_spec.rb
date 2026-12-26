# frozen_string_literal: true

require "rexml/document"

RSpec.describe Shiori::Feed do
  let(:settings) { "title: Tom & Jerry, url: 'https://example.com'" }
  let(:files) do
    {
      "layouts/application.html.erb" => "",
      "layouts/home.html.erb" => "",
      "layouts/post.html.erb" => "",
      "layouts/page.html.erb" => "",
      "content/posts/old.md" => "---\ntitle: Old\ndate: 2026-01-02\n---\n",
      "content/posts/new.md" => <<~MD
        ---
        title: A < B
        date: 2026-03-05
        description: Short & sweet
        ---
        [a](/old/) [b](#part) [c](//cdn.example.com/) [d](https://example.org/)

        ![e](/images/e.png)

        `<a href="/code/">`
      MD
    }
  end

  def build(extra = {})
    in_site(files.merge("shiori.yml" => "site: {#{settings}}").merge(extra)) do |root|
      Shiori::Build.call(root)
      path = root.join("dist/feed.xml")
      path.read if path.exist?
    end
  end

  def texts(xml, path) = REXML::XPath.match(REXML::Document.new(xml), path).map(&:text)

  it "lists the newest posts first" do
    xml = build

    expect(texts(xml, "/feed/entry/title")).to eq(["A < B", "Old"])
    expect(texts(xml, "/feed/entry/id")).to eq(%w[https://example.com/new/ https://example.com/old/])
    expect(texts(xml, "/feed/entry/summary")).to eq(["Short & sweet"])
    expect(texts(xml, "/feed/updated")).to eq(["2026-03-05T00:00:00Z"])
    expect(texts(xml, "/feed/author/name")).to eq(["Tom & Jerry"])
  end

  it "completes the addresses in posts, but not in code" do
    html = texts(build, "/feed/entry/content").first

    expect(html).to include(
      'href="https://example.com/old/"', 'href="https://example.com/new/#part"', 'src="https://example.com/images/e.png"',
      'href="//cdn.example.com/"', 'href="https://example.org/"', "&lt;a href=&quot;/code/&quot;&gt;"
    )
  end

  it "leaves out characters that XML forbids" do
    xml = build("content/posts/new.md" => "---\ntitle: \"A\\bB\"\ndate: 2026-03-05\n---\n")

    expect(texts(xml, "/feed/entry/title").first).to eq("AB")
  end

  it "has at most 20 posts" do
    posts = (1..25).to_h { |n| ["content/posts/p#{n}.md", "---\ntitle: P\ndate: 2026-02-03\n---\n"] }

    expect(texts(build(posts), "/feed/entry/title").size).to eq(20)
  end

  it "keeps the author's own file" do
    expect(build("public/feed.xml" => "mine")).to eq("mine")
  end

  context "without a site URL" do
    let(:settings) { "title: A" }

    it "is not written" do
      expect(build).to be_nil
    end
  end
end
