# frozen_string_literal: true

RSpec.describe Shiori::Redirects do
  let(:files) do
    {
      "layouts/application.html.erb" => "<%= content %>",
      "layouts/page.html.erb" => "<%= page.title %>",
      "content/pages/about.md" => "---\ntitle: About\n---\n",
      "public/cv.pdf" => "pdf"
    }
  end

  # Builds a site with these rules in shiori.yml and returns its _redirects file.
  def build(rules, extra = {})
    lines = rules.map { |from, to| "  #{from.to_json}: #{to.to_json}\n" }.join
    config = "site: {title: A}\n#{"redirects:\n#{lines}" if rules.any?}"
    in_site(files.merge("shiori.yml" => config).merge(extra)) do |root|
      Shiori::Build.call(root)
      file = root.join("dist/_redirects")
      file.read if file.exist?
    end
  end

  it "writes permanent redirects with and without the final slash" do
    expect(build({ "/me/" => "/about/" })).to eq("/me /about/ 301\n/me/ /about/ 301\n")
  end

  it "accepts files, external addresses, queries, and fragments" do
    expect(build({ "/resume.php" => "/cv.pdf", "/news" => "https://example.com/a?b=1#c", "/x/" => "/about/#team" }))
      .to eq("/resume.php /cv.pdf 301\n" \
             "/news https://example.com/a?b=1#c 301\n/news/ https://example.com/a?b=1#c 301\n" \
             "/x /about/#team 301\n/x/ /about/#team 301\n")
  end

  it "reads redirect_from in the front matter" do
    page = "---\ntitle: About\nredirect_from:\n  - /me/\n  - /pt-br/sobre/\n---\n"

    expect(build({}, "content/pages/about.md" => page))
      .to eq("/me /about/ 301\n/me/ /about/ 301\n/pt-br/sobre /about/ 301\n/pt-br/sobre/ /about/ 301\n")
  end

  it "writes no file without redirects" do
    expect(build({})).to be_nil
  end

  {
    { "/a/" => "/gone/" } => %r{from /a/ leads to /gone/, which is not in the site},
    { "/a/" => "/b/", "/b/" => "/about/" } => %r{from /a/ leads to /b/},
    { "/a/" => "/b/", "/b/" => "/a/" } => /which is not in the site/,
    { "/a/" => "/a/" } => /which is not in the site/,
    { "/About" => "/cv.pdf" } => %r{collision at /about: content/pages/about.md and redirect in shiori.yml},
    { "/a/" => "/about/", "/A" => "/about/" } => %r{collision at /a:},
    { "/_redirects" => "/about/" } => /collision/,
    { "old/" => "/about/" } => /invalid redirect from "old/,
    { "//evil.com/" => "/about/" } => /invalid redirect from/,
    { "/a/*" => "/about/" } => /invalid redirect from/,
    { "/a b/" => "/about/" } => /invalid redirect from/,
    { "/a/" => "//evil.com" } => /invalid redirect to/,
    { "/a/" => "javascript:x" } => /invalid redirect to/,
    { "/a/" => "/about/#x\n/b /c 301" } => /invalid redirect to/
  }.each do |rules, message|
    it "rejects #{rules}" do
      expect { build(rules) }.to raise_error(Shiori::Error, message)
    end
  end

  it "does not replace the author's own _redirects file" do
    expect { build({ "/me/" => "/about/" }, "public/_redirects" => "/a /b") }
      .to raise_error(Shiori::Error, %r{public/_redirects and generated redirects})
    expect(build({}, "public/_redirects" => "/a /b")).to eq("/a /b")
  end
end
