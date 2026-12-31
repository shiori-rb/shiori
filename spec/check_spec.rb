# frozen_string_literal: true

require "shiori/cli"
require "stringio"

RSpec.describe Shiori::Check do
  let(:files) do
    {
      "shiori.yml" => "site: {title: A, url: 'https://example.com'}\nredirects: {/old/: /about/}",
      "layouts/application.html.erb" => "<%= content %>",
      "layouts/home.html.erb" => '<a href="/about/">About</a>',
      "layouts/post.html.erb" => "<%= post.html %>",
      "layouts/page.html.erb" => "<%= page.html %>",
      "public/images/a b.png" => "png",
      "content/pages/about.md" => "---\ntitle: About\ndescription: Me\n---\n"
    }
  end

  def check(extra = {}) = in_site(files.merge(extra)) { |root| described_class.call(root).map(&:to_s) }

  def post(body, front_matter = "description: D")
    { "content/posts/hi.md" => "---\ntitle: Hi\ndate: 2026-01-01\n#{front_matter}\n---\n#{body}" }
  end

  it "accepts links that work" do
    body = <<~MD
      [a](/about/) [b](/about) [c](/old/) [d](../about/#me) [e](#part) [f](?q=1) [g](https://example.com/about/)
      [h](https://example.org/x) [i](mailto:a@example.org) [j](//cdn.example.com/x) [k](/feed.xml) [l](/)
      ![m](/images/a%20b.png) `<a href="/code/">`
    MD
    expect(check(post(body))).to be_empty
  end

  it "finds broken links" do
    body = "[a](/gone/) [b](nope.png) [c](https://example.com/lost/?a=1&b=2) [d](/About/) ![e](/images/100%.png)"

    expect(check(post(body))).to eq(
      %w[/gone/ nope.png https://example.com/lost/?a=1&b=2 /About/ /images/100%25.png]
        .map { |link| "content/posts/hi.md: #{link} is not in the site" }
    )
  end

  it "reports a broken link in a layout once" do
    layout = { "layouts/application.html.erb" => '<a href="/gone/">x</a><%= content %>' }

    expect(check(post("[a](/about/)").merge(layout))).to eq(["layouts: /gone/ is not in the site"])
  end

  it "finds links to drafts in published content" do
    draft = { "content/pages/wip.md" => "---\ntitle: W\ndescription: D\ndraft: true\n---\n[a](/gone/)" }

    expect(check(post("[a](/wip/)").merge(draft)))
      .to eq(["content/posts/hi.md: /wip/ is a draft", "content/pages/wip.md: /gone/ is not in the site"])
  end

  it "finds missing and long texts" do
    expect(check(post("", "description: ''")))
      .to eq(["content/posts/hi.md: text is missing", "content/posts/hi.md: description is missing"])
    expect(check(post("a", "description: #{'d' * 161}")).first).to include("description has 161 characters")
    expect(check("content/pages/b.md" => "---\ntitle: #{'t' * 61}\ndescription: D\n---\n").first)
      .to include("title has 61 characters")
  end

  it "finds images without alt text" do
    body = "![](/images/a%20b.png)\n\n<img src=\"/images/a%20b.png\">\n\n![ok](/images/a%20b.png)"

    expect(check(post(body))).to eq(["content/posts/hi.md: image /images/a%20b.png has no alt text"])
  end

  describe "the command" do
    let(:out) { StringIO.new }

    def run(root) = Shiori::CLI.new(out:, directory: root.to_s).run(["check"])

    it "succeeds without problems and leaves dist/ alone" do
      in_site(files) do |root|
        expect(run(root)).to eq(0)
        expect(out.string).to eq("0 problems found\n")
        expect(root.join("dist")).not_to exist
      end
    end

    it "fails with problems" do
      in_site(files.merge(post("[a](/gone/)"))) do |root|
        expect(run(root)).to eq(1)
        expect(out.string).to eq("content/posts/hi.md: /gone/ is not in the site\n1 problem found\n")
      end
    end

    it "succeeds with only suggestions" do
      in_site(files.merge(post("a", "description: #{'d' * 161}"))) do |root|
        expect(run(root)).to eq(0)
        expect(out.string).to include("(suggestion)\n0 problems and 1 suggestion found\n")
      end
    end

    it "finds nothing in a new site" do
      in_site do |root|
        Shiori::Scaffold.create(root.join("site"))
        expect(run(root.join("site"))).to eq(0), out.string
      end
    end
  end
end
