# frozen_string_literal: true

RSpec.describe Shiori::Output do
  def publish(root, body, destination = "dist")
    described_class.new(root, destination).publish { |stage| stage.join("index.html").write(body) }
  end

  def leftovers(root) = root.glob(".shiori-*", File::FNM_DOTMATCH)

  it "replaces the previous version and removes stale files" do
    in_site("dist/old/index.html" => "old") do |root|
      publish(root, "new")

      expect(root.glob("dist/**/*").select(&:file?).map(&:read)).to eq(["new"])
      expect(leftovers(root)).to be_empty
    end
  end

  it "publishes a directory other users can read" do
    in_site do |root|
      publish(root, "new")

      expect(root.join("dist").stat.mode & 0o777).to eq(0o777 & ~File.umask)
    end
  end

  it "keeps the previous version when generation fails" do
    in_site("dist/index.html" => "old") do |root|
      expect { described_class.new(root, "dist").publish { raise "boom" } }.to raise_error("boom")

      expect(root.join("dist/index.html").read).to eq("old")
      expect(leftovers(root)).to be_empty
    end
  end

  it "restores the previous version when the swap fails" do
    in_site("dist/index.html" => "old") do |root|
      output = described_class.new(root, "dist")

      # Removing the stage makes the second rename fail.
      expect { output.publish(&:rmdir) }.to raise_error(Errno::ENOENT)
      expect(root.join("dist/index.html").read).to eq("old")
    end
  end

  it "recovers from an interrupted swap even if the next build fails" do
    in_site(".shiori-previous-dist/index.html" => "old") do |root|
      expect { described_class.new(root, "dist").publish { raise "boom" } }.to raise_error("boom")

      expect(root.join("dist/index.html").read).to eq("old")
    end
  end

  it "supports nested destinations" do
    in_site do |root|
      publish(root, "new", "out/site")

      expect(root.join("out/site/index.html").read).to eq("new")
    end
  end

  [".", "..", "../other", "/tmp", ".git", "content", "Content", "public/site", "a/../assets"].each do |destination|
    it "refuses to replace #{destination.inspect}" do
      in_site { |root| expect { publish(root, "x", destination) }.to raise_error(Shiori::Error, /unsafe build/) }
    end
  end

  it "refuses destinations behind symbolic links" do
    in_site("real/keep.txt" => "keep") do |root|
      root.join("link").make_symlink("real")

      expect { publish(root, "x", "link") }.to raise_error(Shiori::Error, /symbolic links/)
      expect { publish(root, "x", "link/site") }.to raise_error(Shiori::Error, /symbolic links/)
      expect(root.join("real/keep.txt").read).to eq("keep")
    end
  end
end
