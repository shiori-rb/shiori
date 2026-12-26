// Searches the posts inside the page itself. No text leaves the browser.
const posts = JSON.parse(document.getElementById("posts").textContent);
const input = document.getElementById("q");
const results = document.getElementById("results");
const statusLine = document.getElementById("status");
const template = document.getElementById("result");

for (const post of posts) {
  post.titleKey = post.title.toLowerCase();
  post.textKey = post.text.toLowerCase();
}

const count = (text, word) => text.split(word).length - 1;

// A post must have every word. Words in the title weigh more.
function score(post, words) {
  let total = 0;
  for (const word of words) {
    const inTitle = post.titleKey.includes(word);
    const inText = count(post.textKey, word);
    if (!inTitle && !inText) return 0;
    total += (inTitle ? 50 : 0) + Math.min(inText, 20);
  }
  return total;
}

// Puts the text around the first match in the element, with the words marked.
function showExcerpt(element, post, words) {
  const found = words.map((word) => post.textKey.indexOf(word)).filter((index) => index >= 0);
  const match = found.length ? Math.min(...found) : 0;
  let start = Math.max(0, match - 60);
  if (start > 0) start = post.text.indexOf(" ", start) + 1;
  if (start > match) start = match;
  // Ends at a space, so no word is cut.
  const space = post.text.indexOf(" ", start + 170);
  const end = space < 0 ? post.text.length : space;
  const excerpt = (start > 0 ? "… " : "") + post.text.slice(start, end) + (end < post.text.length ? " …" : "");

  const pattern = words.map((word) => word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|");
  excerpt.split(new RegExp(`(${pattern})`, "gi")).forEach((part, index) => {
    if (index % 2 === 0) return element.append(part);
    const mark = document.createElement("mark");
    mark.textContent = part;
    element.append(mark);
  });
}

function search() {
  const query = input.value.trim();
  // Longer words first, so "rails" is marked before "rail".
  const words = [...new Set(query.toLowerCase().split(/\s+/).filter(Boolean))].sort((a, b) => b.length - a.length);
  history.replaceState(null, "", query ? `?q=${encodeURIComponent(query)}` : location.pathname);
  results.replaceChildren();
  statusLine.textContent = "";
  if (!words.length) return;

  const found = posts
    .map((post) => ({ post, score: score(post, words) }))
    .filter((result) => result.score > 0)
    .sort((a, b) => b.score - a.score);

  for (const { post } of found) {
    const item = template.content.cloneNode(true);
    const link = item.querySelector("a");
    link.href = post.url;
    link.textContent = post.title;
    item.querySelector("[data-date]").textContent = post.date;
    showExcerpt(item.querySelector("p"), post, words);
    results.append(item);
  }
  statusLine.textContent = found.length
    ? `${found.length} ${found.length === 1 ? "post" : "posts"}`
    : `No posts found for “${query}”`;
}

document.getElementById("search").addEventListener("submit", (event) => {
  event.preventDefault();
  search();
});
input.addEventListener("input", search);
input.value = new URLSearchParams(location.search).get("q") || "";
search();
