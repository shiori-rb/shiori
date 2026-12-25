# frozen_string_literal: true

RSpec.describe Shiori::Template do
  def render(template, files = {}, **)
    in_site(files.merge("layouts/test.html.erb" => template)) do |root|
      described_class.new(root, nil).render("layouts/test.html.erb", **).to_s
    end
  end

  it "escapes text and quoted attributes" do
    html = render('<a title="<%= value %>"><%= value %></a>', value: %("<b>'&))

    expect(html).to eq('<a title="&quot;&lt;b&gt;&#39;&amp;">&quot;&lt;b&gt;&#39;&amp;</a>')
  end

  it "escapes Erubi's raw output tag too" do
    expect(render("<%== value %>", value: "<b>")).to eq("&lt;b&gt;")
  end

  it "outputs raw and SafeHTML once, unescaped" do
    html = render("<%= raw('<b>') %><%= value %>", value: Shiori::SafeHTML.new("<i>&amp;</i>"))

    expect(html).to eq("<b><i>&amp;</i>")
  end

  it "escapes safe HTML again once it is mixed with text" do
    expect(render('<%= "#{value}<script>" %>', value: Shiori::SafeHTML.new("<b>"))) # rubocop:disable Lint/InterpolationCheck
      .to eq("&lt;b&gt;&lt;script&gt;")
  end

  it "renders partials with their own locals" do
    html = render("<%= partial('card', name: '<x>') %>", { "partials/_card.html.erb" => "<p><%= name %></p>" })

    expect(html).to eq("<p>&lt;x&gt;</p>")
  end

  it "reports the file and line of an error" do
    expect { render("one\n<%= nope %>") }.to raise_error(Shiori::Error, %r{\Alayouts/test.html.erb:2: .*nope})
  end

  it "reports syntax errors and missing partials" do
    expect { render("<% if true %>") }.to raise_error(Shiori::Error, %r{\Alayouts/test.html.erb:})
    expect { render("<%= partial 'gone' %>") }.to raise_error(Shiori::Error, %r{\Apartials/_gone.html.erb: file})
  end
end
