# Shiori (栞)

A small static site generator for Ruby developers. It turns Markdown, ERB, and
Tailwind CSS into static HTML that any host can serve. No Node.js, no database.

See what it does at <https://shiori-rb.github.io/shiori/>.

## Install

Shiori needs Ruby 3.4 or newer. On Ruby 4.1, the first installation takes a minute
or two, because some dependencies are compiled on your computer.

```sh
gem install shiori
shiori new my-website
cd my-website
shiori serve
```

Open <http://127.0.0.1:4000/>. The page reloads on every change.

## Write

```sh
shiori post new "My first post"
```

This creates a Markdown file in `content/posts/`, as a draft. You see drafts in
the preview, and nobody else does until you publish them:

```sh
shiori check
shiori publish my-first-post
```

`check` finds broken links and missing texts. `publish` takes the post out of
draft and dates it today. It goes online the next time you deploy the site.

## Deploy

`shiori build` writes the site to `dist/`. Upload that folder to any host, or let
the host build the site on every push. For that, add a `Gemfile` to your site:

```ruby
source "https://rubygems.org"

gem "shiori"
```

Then create the lockfile, with Linux included, since that is what most hosts run:

```sh
bundle install
bundle lock --add-platform x86_64-linux
```

Commit both files, and give your host these settings:

| Setting | Value |
|---|---|
| Build command | `bundle exec shiori build` |
| Output directory | `dist` |
| Ruby version | 3.4 or newer |

Set `site.url` in `shiori.yml` to the address of the site, to get a feed, a
sitemap, and link previews. Shiori expects the site at the root of a domain, not
in a folder such as `example.com/blog/`.

## Commands

| Command | What it does |
|---|---|
| `shiori new PATH` | Creates a site |
| `shiori post new "TITLE"` | Creates a draft post, in a folder for the year |
| `shiori page new "TITLE"` | Creates a page in `content/pages/` |
| `shiori serve` | Previews the site, with drafts. The page reloads on every change, and shows any error |
| `shiori publish NAME` | Takes a draft out of draft and dates a post today |
| `shiori build` | Generates the site in `dist/`, without drafts |
| `shiori check` | Lists broken internal links, missing texts, and images without alt text. Suggests shorter titles and descriptions |


The [guide](https://github.com/shiori-rb/shiori/blob/main/docs/guide.md) covers
front matter, layouts, helpers, URLs, redirects, the feed, search, and the
dashboard.

Shiori is young. It does not support multiple languages or image processing yet,
and details may change before version 1.0.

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
