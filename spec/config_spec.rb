# frozen_string_literal: true

RSpec.describe Shiori::Config do
  def load(yaml) = in_site("shiori.yml" => yaml) { |root| described_class.load(root) }

  it "reads settings and applies defaults" do
    config = load("site:\n  title: My Site\n")

    expect(config).to have_attributes(title: "My Site", language: "en", destination: "dist")
  end

  it "accepts a URL with a final slash" do
    expect(load("site: {title: A, url: 'https://example.com/'}").url).to eq("https://example.com")
  end

  {
    "site: {}" => /site.title is required/,
    "" => /site.title is required/,
    "- list" => /must be a mapping/,
    "site: text" => /site must be a mapping/,
    "site: {title: A}\nlanguages: {prefixed: [pt-br]}" => /unsupported setting languages.prefixed/,
    "site: {title: A}\ndestination: out" => /unsupported setting destination/,
    "site: {title: A}\nposts: {permalink: /blog/}" => %r{shiori.yml: invalid posts.permalink "/blog/"},
    "site: {title: A}\nredirects: [/a/]" => /redirects must map/,
    "site: {title: A}\nredirects: {/a/: 1}" => /redirects must map/,
    "site: {title: A, url: example.com}" => /site.url must be/,
    "site: {title: A, url: 'https://example.com/blog'}" => /site.url must be/,
    "site: {title: 2026}" => /site.title must be text/,
    "site: {title: 'A" => /shiori.yml:/,
    "site: !ruby/object:Object {}" => /shiori.yml:/
  }.each do |yaml, message|
    it "rejects #{yaml.inspect}" do
      expect { load(yaml) }.to raise_error(Shiori::Error, message)
    end
  end

  it "explains when the directory is not a site" do
    in_site { |root| expect { described_class.load(root) }.to raise_error(Shiori::Error, /shiori.yml: file not found/) }
  end
end
