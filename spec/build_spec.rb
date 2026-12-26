# frozen_string_literal: true

require "rbconfig"

RSpec.describe Shiori::Build do
  let(:files) do
    {
      "shiori.yml" => "site:\n  title: Tom & Jerry\n",
      "layouts/application.html.erb" => "<title><%= title || site.title %></title><%= content %>",
      "layouts/post.html.erb" => '<article class="prose text-teal-600"><%= post.html %></article>',
      "layouts/page.html.erb" => "<main><%= page.html %></main>",
      "layouts/home.html.erb" => '<% site.posts.each do |p| %><a href="<%= p.url %>"><%= p.title %></a><% end %>',
      "content/posts/first.md" => "---\ntitle: First <1>\ndate: 2026-01-01\n---\n**Hello**\n",
      "content/posts/second.md" => "---\ntitle: Second\ndate: 2026-02-01\n---\nHi\n",
      "content/pages/about.md" => "---\ntitle: About\n---\nMe\n"
    }
  end

  def build(root, **) = described_class.call(root, **)

  def dist(root)
    Dir.glob("**/*", File::FNM_DOTMATCH, base: root.join("dist")).select { |name| root.join("dist", name).file? }
  end

  # Ruby warns when the default encoding changes.
  def silence
    verbose = $VERBOSE
    $VERBOSE = nil
    yield
  ensure
    $VERBOSE = verbose
  end

  it "generates posts, pages, and a home page with the newest post first" do
    in_site(files) do |root|
      build(root)

      expect(dist(root)).to contain_exactly("index.html", "first/index.html", "second/index.html", "about/index.html")
      expect(root.join("dist/index.html").read)
        .to eq('<title>Tom &amp; Jerry</title><a href="/second/">Second</a><a href="/first/">First &lt;1&gt;</a>')
      expect(root.join("dist/first/index.html").read).to include("<strong>Hello</strong>")
    end
  end

  it "leaves drafts out unless they are requested" do
    files["content/posts/first.md"] = "---\ntitle: First\ndate: 2026-01-01\ndraft: true\n---\n"
    in_site(files) do |root|
      build(root)
      expect(dist(root)).not_to include("first/index.html")

      build(root, drafts: true)
      expect(dist(root)).to include("first/index.html")
    end
  end

  it "uses the layout named in the front matter" do
    files["content/pages/archive.md"] = "---\ntitle: Archive\nlayout: archive\n---\nAll posts\n"
    files["layouts/archive.html.erb"] = "<%= page.html %><% site.posts.each do |post| %>[<%= post.title %>]<% end %>"
    in_site(files) do |root|
      build(root)

      expect(root.join("dist/archive/index.html").read).to include("<p>All posts</p>\n[Second][First &lt;1&gt;]")
      expect(root.join("dist/about/index.html").read).to include("<main><p>Me</p>")
    end
  end

  it "names the file that asks for a missing layout" do
    files["content/pages/about.md"] = "---\ntitle: About\nlayout: gone\n---\n"
    in_site(files) do |root|
      expect { build(root) }
        .to raise_error(Shiori::Error, "content/pages/about.md: layouts/gone.html.erb not found")
    end
  end

  it "publishes posts, but not pages, at the configured permalink" do
    files["shiori.yml"] = "site: {title: A}\nposts: {permalink: '/:year/:month/:slug/'}"
    in_site(files) do |root|
      build(root)

      expect(dist(root)).to include("2026/01/first/index.html", "2026/02/second/index.html", "about/index.html")
      expect(dist(root)).not_to include("first/index.html")
      expect(root.join("dist/index.html").read).to include('href="/2026/01/first/"')
    end
  end

  it "copies public files and assets, including hidden ones" do
    in_site(files.merge("public/.well-known/a.txt" => "a", "public/images/b.bin" => "\xFF\x00",
                        "assets/js/app.js" => "1")) do |root|
      build(root)

      expect(dist(root)).to include(".well-known/a.txt", "images/b.bin", "assets/js/app.js")
      expect(root.join("dist/images/b.bin").binread).to eq("\xFF\x00".b)
    end
  end

  it "removes the page of a deleted post" do
    in_site(files) do |root|
      build(root)
      root.join("content/posts/first.md").delete
      build(root)

      expect(dist(root)).not_to include("first/index.html")
    end
  end

  {
    "a post and a page" => ["content/pages/first.md", "---\ntitle: X\n---\n", "content/posts/first.md"],
    "URLs that differ in case" => ["content/pages/x.md", "---\ntitle: X\nslug: FIRST\n---\n", "content/posts/first.md"],
    "a post's permalink" => ["shiori.yml", "site: {title: A}\nposts: {permalink: /x/:slug/}",
                             "public/x/first/index.html"],
    "a public file" => ["public/first/index.html", "x", "public/first/index.html"],
    "an index page and the home layout" => ["content/pages/index.md", "---\ntitle: X\n---\n", "layouts/home.html.erb"]
  }.each do |description, (path, body, reported)|
    it "stops on a collision with #{description}" do
      in_site({ "public/x/first/index.html" => "x" }.merge(files, path => body)) do |root|
        expect { build(root) }.to raise_error(Shiori::Error, /URL collision.*#{Regexp.escape(reported)}/)
        expect(root.join("dist")).not_to exist
      end
    end
  end

  it "keeps the last good build when a template fails" do
    in_site(files) do |root|
      build(root)
      root.join("layouts/page.html.erb").write("<%= oops %>")

      expect { build(root) }.to raise_error(Shiori::Error, %r{layouts/page.html.erb:1})
      expect(dist(root)).to include("about/index.html")
    end
  end

  it "ignores post folders in URLs and dates" do
    files["content/posts/1999/misc/third.md"] = "---\ntitle: Third\ndate: 2026-03-01\n---\n"
    in_site(files) do |root|
      build(root)

      expect(dist(root)).to include("third/index.html")
      expect(root.join("dist/index.html").read).to match(%r{/third/.*/second/.*/first/})
    end
  end

  it "stops when posts in different folders have the same slug" do
    in_site(files.merge("content/posts/2020/first.md" => files["content/posts/first.md"])) do |root|
      expect { build(root) }
        .to raise_error(Shiori::Error, %r{collision at /first: content/posts/2020/first.md and content/posts/first.md})
    end
  end

  it "rejects pages in subdirectories" do
    in_site(files.merge("content/pages/a/b.md" => "")) do |root|
      expect { build(root) }.to raise_error(Shiori::Error, %r{a/b.md: pages cannot be in subdirectories})
    end
  end

  describe "the page for missing addresses" do
    before do
      files["shiori.yml"] = "site: {title: A, url: 'https://example.com'}"
      files["content/pages/404.md"] = "---\ntitle: Lost\n---\nNothing *here*"
      files["layouts/home.html.erb"] = "<% site.pages.each do |page| %>[<%= page.title %>]<% end %>"
    end

    it "is published where hosts look for it, outside menus and the sitemap" do
      in_site(files) do |root|
        build(root)

        expect(root.join("dist/404.html").read).to include("Nothing <em>here</em>")
        expect(dist(root)).not_to include("404/index.html")
        expect(root.join("dist/index.html").read).to include("[").and(not_include("Lost"))
        expect(root.join("dist/sitemap.xml").read).not_to include("404")
      end
    end

    it "is checked" do
      files["content/pages/404.md"] = "---\ntitle: Lost\ndescription: D\n---\n[a](/gone/)"
      problems = in_site(files) { |root| Shiori::Check.call(root).map(&:to_s) }

      expect(problems).to include("content/pages/404.md: /gone/ is not in the site")
      expect(problems.grep(/layouts/)).to be_empty
    end
  end

  describe "sitemap" do
    before { files["shiori.yml"] = "site: {title: A, url: 'https://example.com'}\nredirects: {/old/: /about/}" }

    it "lists every page once, without drafts, redirects, or files" do
      files["content/posts/draft.md"] = "---\ntitle: D\ndate: 2026-01-01\ndraft: true\n---\n"
      in_site(files.merge("public/a.pdf" => "pdf")) do |root|
        build(root)

        expect(root.join("dist/sitemap.xml").read).to eq(<<~XML)
          <?xml version="1.0" encoding="UTF-8"?>
          <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
            <url><loc>https://example.com/</loc></url>
            <url><loc>https://example.com/about/</loc></url>
            <url><loc>https://example.com/first/</loc></url>
            <url><loc>https://example.com/second/</loc></url>
          </urlset>
        XML
      end
    end

    it "keeps the author's own file" do
      in_site(files.merge("public/sitemap.xml" => "mine")) do |root|
        build(root)

        expect(root.join("dist/sitemap.xml").read).to eq("mine")
      end
    end

    it "needs a site URL" do
      in_site(files.merge("shiori.yml" => "site: {title: A}")) do |root|
        build(root)

        expect(dist(root)).not_to include("sitemap.xml")
      end
    end
  end

  describe "Tailwind CSS" do
    let(:css) { %(@import "tailwindcss";\n@plugin "@tailwindcss/typography";\n) }

    it "compiles utilities and Typography without Node.js" do
      files["assets/css/application.css"] = css
      files["content/posts/second.md"] = "---\ntitle: S\ndate: 2026-02-01\n---\n<b class=\"text-pink-600\">x</b>\n"
      files["layouts/unused.html.erb"] = '<p class="text-lime-600">'
      in_site(files) do |root|
        # An empty PATH proves that node, npm, and npx are not used.
        script = "require 'shiori'; Shiori::Build.call(ARGV.fetch(0))"
        load_path = $LOAD_PATH.flat_map { |directory| ["-I", directory.to_s] }
        command = [RbConfig.ruby, *load_path, "-e", script, root.to_s]
        expect(system({ "PATH" => "", "RUBYOPT" => nil }, *command)).to be(true)

        output = root.join("dist/assets/css/application.css").read
        expect(output).to include(".text-teal-600", ".text-pink-600", ".prose :where(h2)", ".prose :where(blockquote)")
        expect(output).not_to include("text-lime-600")
      end
    end

    it "reports invalid CSS in any locale" do
      locale = Encoding.default_external
      silence { Encoding.default_external = Encoding::US_ASCII }
      in_site(files.merge("assets/css/application.css" => '@import "missing";')) do |root|
        expect { build(root) }.to raise_error(Shiori::Error, /\A[^\e]*Can't resolve 'missing'[^\e]*\z/)
      end
    ensure
      silence { Encoding.default_external = locale }
    end

    it "reports invalid CSS and keeps the last good build" do
      in_site(files.merge("dist/index.html" => "old")) do |root|
        write(root, "assets/css/application.css" => '@import "missing";')

        expect { build(root) }.to raise_error(Shiori::Error, /Tailwind CSS failed\n.*missing/m)
        expect(root.join("dist/index.html").read).to eq("old")
      end
    end
  end
end
