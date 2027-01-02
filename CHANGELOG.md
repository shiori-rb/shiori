# Changelog

## 0.1.0 - 2027-01-02

First release.

- `new`, `build`, and `serve`, with Markdown, ERB layouts, and Tailwind CSS.
- `post new` and `page new` create content files. Posts start as drafts, and
  `publish` takes them out of draft.
- The preview reloads on every change and shows errors in the browser.
- `check` finds broken links and missing texts, and suggests shorter titles.
- A read-only dashboard at `/_shiori/` shows what each draft needs.
- `seo_tags`, `sitemap.xml`, and an Atom feed.
- Permanent redirects with `redirect_from` and `redirects`.
- Custom post addresses with `posts.permalink`.
- Ruby methods in `helpers/`, and a layout of its own for any post or page.
- Image captions, and a page for missing addresses.
