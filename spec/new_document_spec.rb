# frozen_string_literal: true

RSpec.describe Shiori::NewDocument do
  def in_new_site(files = {}, &) = in_site({ "shiori.yml" => "site: {title: A}" }.merge(files), &)
  def create(root, title, kind: :post, **) = described_class.create(root, kind, title, **)

  let(:year) { Date.today.year }

  it "creates a draft dated today that the site can load" do
    in_new_site do |root|
      path = create(root, "My first post")

      expect(path).to eq("content/posts/#{year}/my-first-post.md")
      expect(root.join(path).read).to eq(<<~MD)
        ---
        title: "My first post"
        date: #{Date.today.iso8601}
        description:
        draft: true
        ---

      MD
      expect(Shiori::Document.load(root, path, :post))
        .to have_attributes(title: "My first post", date: Date.today, draft?: true, description: nil)
    end
  end

  it "creates a page without a date" do
    in_new_site do |root|
      path = create(root, "About", kind: :page)

      expect(path).to eq("content/pages/about.md")
      expect(root.join(path).read).to eq("---\ntitle: \"About\"\ndescription:\n---\n\n")
    end
  end

  {
    "Olá, São Paulo!" => "ola-sao-paulo",
    "What's new in Ruby 4.0?" => "whats-new-in-ruby-4-0",
    "  C++ & C#: a \"tale\"\\ " => "c-c-a-tale",
    "../../escape" => "escape"
  }.each do |title, slug|
    it "turns #{title.inspect} into #{slug} and keeps the title" do
      in_new_site do |root|
        path = create(root, title)

        expect(path).to eq("content/posts/#{year}/#{slug}.md")
        expect(Shiori::Document.load(root, path, :post).title).to eq(title.strip)
      end
    end
  end

  it "asks for a slug when the title has no Latin letters or digits" do
    in_new_site do |root|
      expect { create(root, "栞") }.to raise_error(Shiori::Error, /--slug/)
      expect(create(root, "栞", slug: "shiori")).to eq("content/posts/#{year}/shiori.md")
      expect(Shiori::Document.load(root, "content/posts/#{year}/shiori.md", :post).title).to eq("栞")
    end
  end

  it "accepts titles in any locale" do
    in_new_site do |root|
      expect(create(root, "Olá".dup.force_encoding("US-ASCII"))).to eq("content/posts/#{year}/ola.md")
      expect { create(root, "\xFF") }.to raise_error(Shiori::Error, /not valid UTF-8/)
    end
  end

  it "never overwrites or repeats a post, whatever its folder" do
    ["hello.md", "2019/hello.md", "#{Date.today.year}/hello.md"].map { |name| "content/posts/#{name}" }.each do |path|
      in_new_site(path => "mine") do |root|
        expect { create(root, "Hello") }.to raise_error(Shiori::Error, "#{path} already exists")
        expect(root.glob("content/posts/**/*.md").map(&:read)).to eq(["mine"])
      end
    end
  end

  it "rejects unsafe slugs" do
    in_new_site { |root| expect { create(root, "A", slug: "../a") }.to raise_error(Shiori::Error, /invalid slug/) }
  end

  it "writes nothing outside a site" do
    in_site do |root|
      expect { create(root, "Hello") }.to raise_error(Shiori::Error, /shiori.yml: file not found/)
      expect(root.children).to be_empty
    end
  end
end
