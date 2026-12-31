# frozen_string_literal: true

RSpec.describe Shiori::Publication do
  let(:path) { "content/posts/2026/hi.md" }
  let(:draft) { "---\ntitle: Hi # note\ndate: 2026-01-01\ndraft: true\ndescription: D\n---\ndraft: true\ndate: x\n" }
  let(:files) do
    {
      "shiori.yml" => "site: {title: A}",
      "layouts/application.html.erb" => "<%= content %>",
      "layouts/post.html.erb" => "<%= post.html %>",
      "layouts/page.html.erb" => "<%= page.html %>",
      path => draft
    }
  end

  def publish(name, extra = {})
    in_site(files.merge(extra)) do |root|
      result = described_class.create(root, name)
      yield root.join(result.first), result.last
    end
  end

  it "changes only the draft and date lines, by slug or by path" do
    ["hi", path, "./#{path}"].each do |name|
      publish(name) do |file, problems|
        today = Date.today.iso8601
        expect(file.read).to eq("---\ntitle: Hi # note\ndate: #{today}\ndescription: D\n---\ndraft: true\ndate: x\n")
        expect(problems).to be_empty
      end
    end
  end

  it "returns what is still missing" do
    publish("hi", path => draft.sub("description: D\n", "")) do |_, problems|
      expect(problems.map(&:message)).to eq(["description is missing"])
    end
  end

  it "keeps Windows line endings, and pages without a date" do
    publish("about", "content/pages/about.md" => "---\r\ntitle: A\r\ndraft: true\r\n---\r\nHi\r\n") do |file|
      expect(file.binread).to eq("---\r\ntitle: A\r\n---\r\nHi\r\n")
    end
  end

  it "explains which drafts there are" do
    expect { publish("nope") }.to raise_error(Shiori::Error, "no draft is named nope. Drafts: hi")
    published = { path => draft.sub("draft: true\n", "") }
    expect { publish("hi", published) }.to raise_error(Shiori::Error, /There are no drafts/)
  end

  it "asks for the path when a post and a page have the same name" do
    page = { "content/pages/hi.md" => "---\ntitle: A\ndraft: true\n---\n", "shiori.yml" => <<~YAML }
      site: {title: A}
      posts: {permalink: /blog/:slug/}
    YAML
    expect { publish("hi", page) }.to raise_error(Shiori::Error, /use the path/)
    publish("content/pages/hi.md", page) { |file| expect(file.read).not_to include("draft") }
  end

  it "changes nothing when it cannot find the line or the site has errors" do
    { "{title: Hi, date: 2026-01-01, draft: true}" => /by hand/ }.each do |yaml, message|
      in_site(files.merge(path => "---\n#{yaml}\n---\n")) do |root|
        expect { described_class.create(root, "hi") }.to raise_error(Shiori::Error, message)
        expect(root.join(path).read).to include("draft: true")
      end
    end
    in_site(files.merge("layouts/post.html.erb" => "<%= oops %>")) do |root|
      expect { described_class.create(root, "hi") }.to raise_error(Shiori::Error, /oops/)
      expect(root.join(path).read).to eq(draft)
    end
  end
end
