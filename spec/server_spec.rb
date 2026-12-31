# frozen_string_literal: true

require "json"
require "net/http"
require "open3"
require "rbconfig"
require "timeout"

# Runs the real executable, as an author would.
RSpec.describe "shiori serve" do
  def serve(root)
    load_path = $LOAD_PATH.flat_map { |directory| ["-I", directory.to_s] }
    executable = File.expand_path("../exe/shiori", __dir__)
    command = [RbConfig.ruby, *load_path, executable, "serve", "--port", "0"]
    Open3.popen2e(*command, chdir: root.to_s) do |_, output, process|
      yield URI(wait_for(output, %r{http://\S+})), output, process
    ensure
      Process.kill("KILL", process.pid) if process.alive?
    end
  end

  def wait_for(output, pattern)
    seen = +""
    Timeout.timeout(20) do
      while (line = output.gets)
        seen << line
        return line[pattern] if line.match?(pattern)
      end
    end
    raise "server exited without #{pattern.inspect}:\n#{seen}"
  rescue Timeout::Error
    raise "timed out waiting for #{pattern.inspect}:\n#{seen}"
  end

  def status(url) = JSON.parse(Net::HTTP.get(URI.join(url, "/_shiori/status")))

  it "shows drafts without writing to the directory that gets published" do
    in_site do |root|
      Shiori::Scaffold.create(root)
      Shiori::NewDocument.create(root, :post, "Work in progress")

      serve(root) do |url|
        expect(Net::HTTP.get(url)).to include("Work in progress")
        expect(root.join("dist")).not_to exist
      end
    end
  end

  it "rebuilds on changes, keeps the last good build on errors, and stops cleanly" do
    in_site do |root|
      Shiori::Scaffold.create(root)
      post = root.join("content/posts/2026/hello-shiori.md")
      original = post.read

      serve(root) do |url, output, process|
        page = URI.join(url, "/hello-shiori/")
        expect(Net::HTTP.get(page)).to include("Hello, Shiori")
        expect(Net::HTTP.get(URI.join(url, "/_shiori/"))).to include("Nothing to fix")

        expect(status(url)).to include("error" => nil)

        post.write(original.sub("Hello, Shiori", "Changed title"))
        wait_for(output, /Built in/)
        expect(Net::HTTP.get(page)).to include("Changed title")

        post.write("no front matter")
        wait_for(output, %r{Build failed: content/posts/2026/hello-shiori.md})
        expect(status(url)["error"]).to include("front matter")
        expect(Net::HTTP.get(page)).to include("Changed title")

        post.write(original)
        wait_for(output, /Built in/)
        expect(Net::HTTP.get(page)).to include("Hello, Shiori")
        expect(status(url)["error"]).to be_nil

        root.join("helpers/date_helper.rb").write("module DateHelper\n  def long_date(_) = 'someday'\nend\n")
        wait_for(output, /Built in/)
        expect(Net::HTTP.get(page)).to include("someday")

        Process.kill("INT", process.pid)
        expect(process.value).to be_success
      end
    end
  end

  it "starts with a broken site and recovers" do
    in_site do |root|
      Shiori::Scaffold.create(root)
      layout = root.join("layouts/post.html.erb")
      original = layout.read
      layout.write("<%= oops %>")

      serve(root) do |url, output|
        expect(Net::HTTP.get_response(url)).to have_attributes(code: "503", body: %r{layouts/post.html.erb:1})

        layout.write(original)
        wait_for(output, /Built in/)
        expect(Net::HTTP.get_response(url).code).to eq("200")
      end
    end
  end
end
