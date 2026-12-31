// Added to every page of the preview, and never to the published site.
(() => {
  const version = document.currentScript.dataset.version;
  let banner;

  // Some pages of the preview already show the error.
  const show = (error) => {
    if (document.querySelector("[data-shiori-error]")) return;
    if (!banner) {
      banner = document.createElement("pre");
      banner.setAttribute("role", "alert");
      banner.style.cssText =
        "position:fixed;inset:auto 0 0;z-index:2147483647;margin:0;padding:16px 24px;max-height:50vh;overflow:auto;" +
        "white-space:pre-wrap;background:#a42639;color:#fff;font:14px/1.5 ui-monospace,Menlo,monospace";
      document.body.append(banner);
    }
    if (banner.textContent !== error) banner.textContent = error;
  };

  const check = async () => {
    try {
      const status = await (await fetch("/_shiori/status")).json();
      if (String(status.version ?? "") !== version) return location.reload();
      if (status.error) show(status.error);
    } catch {
      // The server stopped. The page keeps asking, in case it returns.
    }
    setTimeout(check, 700);
  };
  check();
})();
