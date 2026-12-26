# frozen_string_literal: true

RSpec.describe Shiori::Helpers do
  def render(template, helpers, **locals)
    files = helpers.transform_keys { |name| "helpers/#{name}" }
    in_site(files.merge("layouts/test.html.erb" => template)) do |root|
      Shiori::Template.new(root, :the_site).render("layouts/test.html.erb", **locals).to_s
    end
  end

  it "makes module methods available and escapes what they return" do
    helper = "module TextHelper\n  def shout(text) = \"<b>\#{text.upcase}\"\nend\n"

    expect(render("<%= shout('hi') %>", { "text_helper.rb" => helper })).to eq("&lt;b&gt;HI")
  end

  it "lets helpers use the built-in methods" do
    helper = "module A\n  def badge(text) = raw(\"<i>\#{h(text)}</i>\#{site}\")\nend"

    expect(render("<%= badge('<x>') %>", { "a.rb" => helper })).to eq("<i>&lt;x&gt;</i>the_site")
  end

  it "lets helpers use other files, constants, and classes" do
    helpers = {
      "a.rb" => "module A\n  def total = B::ONE + Counter.new.two\nend",
      "b.rb" => "module B\n  ONE = 1\nend\nclass Counter\n  def two = 2\nend"
    }

    expect(render("<%= total %>", helpers)).to eq("3")
  end

  it "makes helpers available in partials" do
    in_site("helpers/a.rb" => "def hi = 'hi'", "partials/_p.html.erb" => "<%= hi %>") do |root|
      expect(Shiori::Template.new(root, nil).render("partials/_p.html.erb").to_s).to eq("hi")
    end
  end

  it "forgets removed methods and leaks nothing into Ruby" do
    in_site("helpers/a.rb" => "module LeakTest\n  def old = 1\nend", "layouts/x.html.erb" => "<%= old %>") do |root|
      expect(Shiori::Template.new(root, nil).render("layouts/x.html.erb").to_s).to eq("1")
      root.join("helpers/a.rb").write("module LeakTest\nend")

      expect { Shiori::Template.new(root, nil).render("layouts/x.html.erb") }.to raise_error(Shiori::Error, /old/)
      expect(Object.const_defined?(:LeakTest)).to be(false)
    end
  end

  %w[h raw site partial initialize].each do |name|
    it "does not let a helper redefine #{name}" do
      expect { render("", { "a.rb" => "module A\n  def #{name}(*) = 1\nend" }) }
        .to raise_error(Shiori::Error, /#{name} is built into Shiori/)
    end
  end

  it "reports the helper's file and line" do
    expect { render("\n<%= bad %>", { "a.rb" => "module A\n  def bad\n    nope\n  end\nend" }) }
      .to raise_error(Shiori::Error, %r{\Ahelpers/a.rb:3: .*nope})
    expect { render("", { "a.rb" => "\nraise 'boom'" }) }.to raise_error(Shiori::Error, %r{\Ahelpers/a.rb:2: boom})
    expect { render("", { "a.rb" => "require 'no_such_gem'" }) }
      .to raise_error(Shiori::Error, %r{\Ahelpers/a.rb:1: .*no_such_gem})
    expect { render("", { "a.rb" => "module A" }) }.to raise_error(Shiori::Error, %r{\Ahelpers/a.rb:})
  end
end
