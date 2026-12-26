---
title: How many pages do I need?
date: 2026-05-11
description: A little arithmetic before cutting any paper
---

Every folded sheet gives you four pages. That is the whole trick, but I still get
it wrong when I am holding scissors, so I wrote it down:

```ruby
def sheets_for(pages)
  (pages / 4.0).ceil
end

sheets_for(30) # => 8
```

Eight sheets make 32 pages, which leaves two spare ones. Use them for a title
page and for the mistake you will make on page three.

Sheets are easier to sew in small groups, called *signatures*. I use four sheets
in each `signature`, because more than that makes the fold bulky.[^creep]

[^creep]: The inner pages also start to stick out past the outer ones. Binders
    call this *creep*, and trim the edge to hide it.
