# frozen_string_literal: true

RSpec.describe Shiori::Document do
  it "turns the title of an image into a caption" do
    text = <<~MD
      ---
      title: T
      ---
      ![A <b>](/a.jpg 'Tom & "Jerry"')

      In text ![B](/b.jpg "b")

      ![C](/c.jpg)
    MD
    html = described_class.new(source: "a.md", kind: :page, text:).html.to_s

    expect(html).to include("<figcaption>Tom &amp; &quot;Jerry&quot;</figcaption></figure>", 'title="b" /></p>')
    expect(html).to include('<figure><img src="/a.jpg"', '<p><img src="/c.jpg" alt="C" /></p>')
  end

  def document(front_matter, body = "", kind: :post)
    described_class.new(source: "content/posts/hello.md", kind:, text: "---\n#{front_matter}\n---\n#{body}")
  end

  it "reads metadata and renders Markdown" do
    post = document("title: Hello\ndate: 2026-12-25", "## Usage\n\n<b>ok</b>\n\n| a |\n|---|\n| 1 |\n")

    expect(post).to have_attributes(title: "Hello", date: Date.new(2026, 12, 25), url: "/hello/", draft?: false)
    expect(post.html.to_s).to include("<h2>Usage</h2>", "<b>ok</b>", "<table>")
  end

  it "keeps horizontal rules in the body" do
    expect(document("title: A\ndate: 2026-12-25", "one\n\n---\n\ntwo").html.to_s).to include("<hr />", "two")
  end

  it "accepts Windows line endings" do
    text = "---\r\ntitle: Hello\r\ndate: 2026-12-25\r\n---\r\nBody\r\n"

    expect(described_class.new(source: "a.md", kind: :post, text:).title).to eq("Hello")
  end

  it "does not require a date on pages and maps the index page to the home page" do
    expect(document("title: Home\nslug: index", kind: :page)).to have_attributes(url: "/", date: nil)
  end

  {
    "date: 2026-12-25" => /title is required/,
    "title: A" => /date is required/,
    "title: A\ndate: 2026-12-25 10:00:00" => /without a time/,
    "title: A\ndate: 2026" => /YYYY-MM-DD/,
    "title: A\ndate: December" => /YYYY-MM-DD/,
    "title: A\ndate: 2026-12-25\nslug: ../../escape" => /invalid slug/,
    "title: A\ndate: 2026-12-25\ndraft: 'yes'" => /draft must be/,
    "title: A\ndate: !ruby/object:Object {}" => /unspecified class/,
    "title: A\ndate: 2026-12-25\nlayout: ../secret" => /invalid layout/,
    "title: A\ndate: 2026-12-25\nredirect_from: [1]" => /redirect_from must be/,
    "title: [" => %r{content/posts/hello.md:}
  }.each do |front_matter, message|
    it "rejects #{front_matter.inspect}" do
      expect { document(front_matter) }.to raise_error(Shiori::Error, message)
    end
  end

  it "requires front matter" do
    expect { described_class.new(source: "a.md", kind: :post, text: "# Hi") }
      .to raise_error(Shiori::Error, /a.md: front matter/)
  end
end
