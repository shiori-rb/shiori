# Changelog

## Unreleased

- `post new` creates drafts, and `publish` takes them out of draft.
- `serve` shows drafts, and no longer writes to `dist/`.
- The preview reloads on every change and shows errors in the browser.
- The dashboard starts with the drafts and what each one needs.
- `check` separates suggestions, such as long titles, from problems.
- An image with a title gets a caption.
- New sites show their description and have a footer. Code has no backticks around it.
- `content/pages/404.md` is published as `/404.html`, for missing addresses.
- `serve` has a read-only dashboard at `/_shiori/`.
- `check` finds broken links and missing texts.
- `feed.xml`, an Atom feed, for sites with a `url`.
- A search page in the example site.
- Larger text and a wider column in new sites.
- `sitemap.xml`, for sites with a `url`.
- `seo_tags` for search engines and link previews.
- Permanent redirects with `redirect_from` and `redirects`.
- Posts can be organized in folders, and `post new` uses one per year.
- `layout` in the front matter chooses the layout of a post or page.
- `posts.permalink` sets the URL format of posts.
- Ruby methods in `helpers/` are available in templates.
- `post new` and `page new` create content files.
- First vertical slice: `new`, `build`, and `serve`.
