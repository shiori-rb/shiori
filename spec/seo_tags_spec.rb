# frozen_string_literal: true

RSpec.describe Shiori::SEOTags do
  let(:settings) { "title: Tom & Jerry, description: Cartoons, url: 'https://example.com', author: Tom" }
  let(:files) do
    {
      "layouts/application.html.erb" => "<%= seo_tags %>",
      "layouts/home.html.erb" => "",
      "layouts/post.html.erb" => "",
      "layouts/page.html.erb" => "",
      "public/images/share.png" => "png",
      "content/pages/about.md" => "---\ntitle: About\n---\n",
      "content/posts/hi.md" => "---\ntitle: Say \"hi\"</script>\ndate: 2026-03-05\ndescription: A <b>\n#{extra}---\n"
    }
  end
  let(:extra) { "" }

  def build(path)
    in_site(files.merge("shiori.yml" => "site: {#{settings}}")) do |root|
      Shiori::Build.call(root)
      root.join("dist", path, "index.html").read
    end
  end

  it "describes a post" do
    expect(build("hi").lines.first(8).join).to eq(<<~HTML)
      <link rel="canonical" href="https://example.com/hi/">
      <meta property="og:type" content="article">
      <meta property="og:site_name" content="Tom &amp; Jerry">
      <meta property="og:title" content="Say &quot;hi&quot;&lt;/script&gt;">
      <meta property="og:description" content="A &lt;b&gt;">
      <meta property="og:url" content="https://example.com/hi/">
      <meta property="article:published_time" content="2026-03-05">
      <meta name="twitter:card" content="summary">
    HTML
  end

  it "adds structured data that cannot break out of its script" do
    json = build("hi")[%r{<script type="application/ld\+json">(.*?)</script>\z}, 1]

    expect(json).not_to include("<")
    expect(JSON.parse(json)).to eq(
      "@context" => "https://schema.org", "@type" => "BlogPosting", "headline" => 'Say "hi"</script>',
      "description" => "A <b>", "datePublished" => "2026-03-05",
      "author" => { "@type" => "Person", "name" => "Tom" }, "url" => "https://example.com/hi/"
    )
  end

  it "describes pages and the home page as a website" do
    expect(build("about")).to include('og:type" content="website"', 'og:title" content="About"', "com/about/")
      .and(not_include("og:description", "ld+json"))
    expect(build("")).to include('href="https://example.com/"', 'og:title" content="Tom &amp; Jerry"', "Cartoons")
  end

  context "without a site URL" do
    let(:settings) { "title: A, image: /images/share.png" }

    it "leaves out complete addresses" do
      expect(build("hi")).to include("og:title").and(not_include("canonical", "og:url", "og:image", '"url"'))
    end
  end

  describe "images" do
    let(:settings) { "title: A, url: 'https://example.com', image: /images/share.png" }

    it "uses the site's image by default" do
      expect(build("about")).to include('image" content="https://example.com/images/share.png"', "summary_large_image")
    end

    context "with an image in the front matter" do
      let(:extra) { "image: https://cdn.example.com/a.png\n" }

      it "uses it" do
        expect(build("hi")).to include('og:image" content="https://cdn.example.com/a.png"')
      end
    end

    context "with a missing image" do
      let(:extra) { "image: /images/gone.png\n" }

      it "stops the build" do
        expect { build("hi") }
          .to raise_error(Shiori::Error, "content/posts/hi.md: image /images/gone.png is not in the site")
      end
    end
  end
end
