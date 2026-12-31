# frozen_string_literal: true

require "shiori/cli"
require "stringio"

RSpec.describe Shiori::CLI do
  let(:out) { StringIO.new }
  let(:err) { StringIO.new }

  def run(*arguments, directory: Dir.pwd) = described_class.new(out:, err:, directory: directory.to_s).run(arguments)

  it "creates a site that builds without changes" do
    in_site do |root|
      expect(run("new", "Renato's: site", directory: root)).to eq(0)
      site = root.join("Renato's: site")
      expect(run("build", directory: site)).to eq(0), err.string

      expect(site.join("dist/hello-shiori/index.html").read).to include("Renato&#39;s: site", '<div class="prose')
      expect(site.join("dist/assets/css/application.css").read).to include(".prose")
      expect(site.join(".gitignore").read).to include("/dist/")
    end
  end

  it "does not overwrite an existing directory" do
    in_site("site/keep.txt" => "keep") do |root|
      expect(run("new", "site", directory: root)).to eq(1)
      expect(root.join("site").children.size).to eq(1)
      expect(err.string).to include("not empty")
    end
  end

  it "includes drafts on request" do
    in_site do |root|
      run("new", "site", directory: root)
      write(root, "site/content/posts/wip.md" => "---\ntitle: W\ndate: 2026-01-01\ndraft: true\n---\n")

      run("build", directory: root.join("site"))
      expect(root.join("site/dist/wip")).not_to exist
      run("build", "--drafts", directory: root.join("site"))
      expect(root.join("site/dist/wip/index.html")).to exist
    end
  end

  it "creates posts and pages that build" do
    in_site do |root|
      run("new", "site", directory: root)
      site = root.join("site")

      expect(run("post", "new", "My first post", directory: site)).to eq(0)
      expect(run("page", "new", "Contact", "--slug", "hi", directory: site)).to eq(0)
      expect(out.string).to include("/#{Date.today.year}/my-first-post.md", "Created content/pages/hi.md")

      expect(run("build", directory: site)).to eq(0), err.string
      expect(site.join("dist/hi/index.html")).to exist
      expect(site.join("dist/my-first-post")).not_to exist

      expect(run("publish", "my-first-post", directory: site)).to eq(0), err.string
      expect(out.string).to include("my-first-post.md: text is missing", "my-first-post.md is no longer a draft")
      run("build", directory: site)
      expect(site.join("dist/my-first-post/index.html")).to exist
    end
  end

  it "reports author errors without a backtrace" do
    in_site do |root|
      expect(run("build", directory: root)).to eq(1)
      expect(err.string).to eq("shiori: shiori.yml: file not found\n")
    end
  end

  it "shows help and the version" do
    [[], %w[--help], %w[build --help], %w[new -h], %w[post --help], %w[--version]].each do |arguments|
      expect(run(*arguments)).to eq(0)
    end
    expect(out.string).to include("Usage: shiori COMMAND", "Usage: shiori build", "--drafts", Shiori::VERSION)
  end

  [["deploy"], ["new"], %w[new a b], %w[build extra], %w[build --nope], %w[serve --port abc],
   %w[post], %w[post new], %w[post old Title], %w[page new Two words], %w[publish], %w[publish a b]].each do |arguments|
    it "rejects #{arguments.inspect}" do
      expect(run(*arguments)).to eq(1)
      expect(err.string).to start_with("shiori: ")
    end
  end
end
