# Shiori (栞)

A small static site generator for Ruby developers. It turns Markdown, ERB, and
Tailwind CSS into static HTML that any host can serve. No Node.js, no database.

See what it does at <https://shiori-rb.github.io/shiori/>.

Shiori is an early prototype. It builds posts, pages, and a home page. It does
not support multiple languages or image processing yet.

## Try it

Shiori needs Ruby 3.4 or newer and is not on RubyGems yet. Install it from a
checkout:

```sh
gem build shiori.gemspec
gem install ./shiori-0.1.0.dev.gem
```

Then create a site and open <http://127.0.0.1:4000/>:

```sh
shiori new my-website
cd my-website
shiori serve
```

With asdf, `shiori` runs only where a Ruby version is set. Add a
`.tool-versions` file to the site if you have no global one.

| Command | What it does |
|---|---|
| `shiori new PATH` | Creates a site |
| `shiori post new "TITLE"` | Creates a draft post, in a folder for the year |
| `shiori page new "TITLE"` | Creates a page in `content/pages/` |
| `shiori serve` | Previews the site, with drafts. The page reloads on every change, and shows any error |
| `shiori publish NAME` | Takes a draft out of draft and dates a post today |
| `shiori build` | Generates the site in `dist/`, without drafts |
| `shiori check` | Lists broken internal links, missing texts, and images without alt text. Suggests shorter titles and descriptions |

New posts and pages take their file name, and so their URL, from the title. Use
`--slug` to choose another one.

Posts start with `draft: true`, so an unfinished text never goes online by
accident. `serve` shows drafts and never writes to `dist/`. When a post is ready,
`shiori publish my-first-post` removes that line; the post goes online the next
time you deploy the site. `serve --no-drafts` previews the site as published, and
`build --drafts` includes drafts.

`check` also reads drafts, so you can run it before publishing. It changes
nothing, does not visit other sites, and exits with status 1 if it finds problems.
Suggestions do not count as problems.

## A site

```text
shiori.yml                     Title, description, and other settings
content/posts/2026/my-post.md  Published at /my-post/ by default
content/pages/about.md         Published at /about/
content/pages/404.md           Shown for addresses that do not exist
layouts/application.html.erb   Wraps every page
layouts/{home,post,page}.html.erb
partials/_header.html.erb      Rendered with <%= partial "header" %>
helpers/date_helper.rb         Ruby methods for your templates
assets/css/application.css     Compiled by Tailwind CSS
public/                        Copied as is
```

Content starts with YAML front matter. `title` is required, and so is `date` in
posts. `slug`, `description`, `draft`, `layout`, `image`,
and `redirect_from` are optional.

```markdown
---
title: My first post
date: 2026-12-25
---

Hello!
```

An image alone in its paragraph can have a caption, written as its title:

```markdown
![A booklet on a desk](/images/booklet.jpg "The first one I sewed")
```

Folders in `content/posts/` only organize your files. They can have any name, and
they never change a post's URL or date.

Posts use `layouts/post.html.erb` and pages use `layouts/page.html.erb`. To use
another one, name it in the front matter. With `layout: archive`, for example, a
page uses `layouts/archive.html.erb`, which can list `site.posts`.

Posts are published at `/:slug/`. To use another format, set it in `shiori.yml`
with `:slug`, `:year`, `:month`, and `:day`:

```yaml
posts:
  permalink: /:year/:month/:slug/
```

Changing it moves posts that are already online, so redirect the old addresses.

### Search engines and link previews

`layouts/application.html.erb` outputs `seo_tags` in its `<head>`: the canonical
address, the Open Graph tags that build link previews, and, for posts, structured
data. They use the title, description, date, and image of each page, and these
settings:

```yaml
site:
  url: https://example.com
  author: Your Name
  image: /images/share.png
```

`url` is needed for the canonical address and images. `image` is the default
preview image. A post or page can set its own in the front matter.

With `site.url`, the build also writes `sitemap.xml`, the list of all pages.
To help search engines find it, add its address to `public/robots.txt`:

```text
Sitemap: https://example.com/sitemap.xml
```

If `public/` has its own `sitemap.xml`, Shiori uses that one.

### Dashboard

While `shiori serve` runs, <http://127.0.0.1:4000/_shiori/> starts with
your drafts and what each one still needs, followed by anything to fix on the
site. From there you can open each post, page, and draft, to see its length,
links, and problems, and every asset, with its size and where it is used. The dashboard only reads the site, is never
published, and opens only on your own computer. "Help" lists the main commands.

### Feed

With `site.url`, the build writes `feed.xml`, an Atom feed with the full text of
the 20 latest posts. New sites already point feed readers to it. In an older
site, add this to the `<head>`:

```erb
<link rel="alternate" type="application/atom+xml" title="<%= site.title %>" href="/feed.xml">
```

If `public/` has its own `feed.xml`, Shiori uses that one.

### Search

Shiori has no built-in search, but a small site can search its own pages in the
browser, without a server or an outside service. The example in
`examples/paper-notes` does this with four files you can copy:

- `content/pages/search.md`
- `layouts/search.html.erb`
- `helpers/search_helper.rb`
- `assets/js/search.js`

The search page carries the text of every post, so this suits sites with up to
a few hundred posts.

### Redirects

When a post or page moves, list its old addresses in the front matter:

```yaml
redirect_from:
  - /old-address/
```

For old addresses without a post or page of their own, use `shiori.yml`:

```yaml
redirects:
  /category/ruby/: /blog/
  /newsletter/: https://example.com/
```

The build writes permanent (301) redirects to `dist/_redirects`, which Cloudflare
Pages and Netlify read. Other hosts need their own configuration. The build stops
if a redirect leads to a missing page or replaces an existing one. `shiori serve`
follows the redirects too.

Templates escape everything they output, except rendered Markdown, layouts, and
partials. Use `raw(html)` to output HTML of your own. Shiori trusts the site's
files: HTML in Markdown is kept, and templates run as Ruby code.

Methods in `helpers/*.rb` work in every layout and partial. They can call
`site`, `partial`, `raw`, and `h`, which escapes text:

```ruby
module TextHelper
  def badge(text) = raw("<mark>#{h(text)}</mark>")
end
```

A build replaces the whole `dist/` directory, so do not keep other files there.

## Development

```sh
bundle install
bundle exec rspec
bundle exec rubocop
```

Run the example with `cd examples/paper-notes` and
`BUNDLE_GEMFILE=../../Gemfile bundle exec ruby ../../exe/shiori serve`.

The project page is in `website/`, and is published on every push that changes it.

Until version 1.0, work happens on `main`, with single-line
[Conventional Commits](https://www.conventionalcommits.org/).

## License

[MIT](LICENSE)
