# frozen_string_literal: true

RSpec.describe Shiori::Permalink do
  let(:post) do
    Shiori::Document.new(source: "content/posts/hello.md", kind: :post, text: "---\ntitle: A\ndate: 2026-03-05\n---\n")
  end

  {
    "/:slug/" => "/hello/",
    "/:year/:month/:day/:slug/" => "/2026/03/05/hello/",
    "/blog/:year-:month-:slug/" => "/blog/2026-03-hello/"
  }.each do |pattern, url|
    it "expands #{pattern}" do
      expect(described_class.new(pattern).url_for(post)).to eq(url)
    end
  end

  {
    "/blog/" => /must include :slug/,
    "/:title/:slug/" => /unknown placeholder :title/,
    "/:slugs/" => /unknown placeholder :slugs/,
    "/:/:slug/" => /unknown placeholder :;/,
    ":slug" => %r{start and end with /},
    "/:slug" => %r{start and end with /},
    "/../:slug/" => /use only letters/,
    "//:slug/" => /use only letters/,
    "/my blog/:slug/" => /use only letters/,
    "/:slug/\n/x/" => /start and end|use only letters/
  }.each do |pattern, message|
    it "rejects #{pattern.inspect}" do
      expect { described_class.new(pattern) }.to raise_error(Shiori::Error, message)
    end
  end
end
