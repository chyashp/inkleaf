// Runs in an isolated content world; page JavaScript is disabled.
// Raw HTML stays off: documents are untrusted.
(function (root) {
  "use strict";
  var md = root.markdownit({
    html: false,
    linkify: true,
    highlight: function (code, lang) {
      var hljs = root.hljs;
      if (lang && hljs.getLanguage(lang)) {
        return hljs.highlight(code, { language: lang, ignoreIllegals: true }).value;
      }
      return ""; // markdown-it escapes it
    }
  });
  var esc = md.utils.escapeHtml;

  function decode(s) { try { return decodeURIComponent(s); } catch (e) { return s; } }
  function hasScheme(s) { return /^[a-z][a-z0-9+.-]*:/i.test(s) || s.indexOf("//") === 0; }
  function local(path, fragment) {
    return "inkleaf://file/?p=" + encodeURIComponent(decode(path)) + (fragment ? "#" + fragment : "");
  }

  md.renderer.rules.image = function (tokens, i, options, env, self) {
    var t = tokens[i];
    var src = t.attrGet("src") || "";
    var alt = self.renderInlineAsText(t.children || [], options, env);
    if (/^data:image\//i.test(src)) return '<img src="' + esc(src) + '" alt="' + esc(alt) + '">';
    if (hasScheme(src) && !/^file:/i.test(src)) {
      return '<span class="blocked" title="' + esc(src) + '">Remote image not loaded' + (alt ? ": " + esc(alt) : "") + "</span>";
    }
    var title = t.attrGet("title");
    return '<img src="' + esc(local(src.replace(/^file:\/\//i, "").split(/[?#]/)[0])) + '" alt="' + esc(alt) + '"' +
      (title ? ' title="' + esc(title) + '"' : "") + ">";
  };

  md.renderer.rules.link_open = function (tokens, i, options, env, self) {
    var t = tokens[i];
    var href = t.attrGet("href") || "";
    if (href && href.charAt(0) !== "#" && !hasScheme(href)) {
      var hash = href.indexOf("#");
      t.attrSet("href", local(hash < 0 ? href : href.slice(0, hash), hash < 0 ? "" : href.slice(hash + 1)));
    }
    return self.renderToken(tokens, i, options);
  };

  // GitHub-style heading anchors.
  md.core.ruler.push("heading_ids", function (state) {
    var seen = Object.create(null);
    state.tokens.forEach(function (t, i) {
      if (t.type !== "heading_open") return;
      var text = (state.tokens[i + 1].children || []).map(function (c) {
        return c.type === "text" || c.type === "code_inline" ? c.content : "";
      }).join("");
      var slug = text.trim().toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, "").replace(/\s/g, "-");
      var n = seen[slug] || 0;
      seen[slug] = n + 1;
      t.attrSet("id", n ? slug + "-" + n : slug);
    });
  });

  // Task lists: "- [ ] item" and "- [x] item".
  md.core.ruler.push("task_lists", function (state) {
    var tokens = state.tokens;
    for (var i = 2; i < tokens.length; i++) {
      var t = tokens[i];
      if (t.type !== "inline" || tokens[i - 1].type !== "paragraph_open" || tokens[i - 2].type !== "list_item_open") continue;
      var first = t.children && t.children[0];
      var m = first && first.type === "text" && /^\[([ xX])\](\s+|$)/.exec(first.content);
      if (!m) continue;
      first.content = first.content.slice(m[0].length);
      var box = new state.Token("html_inline", "", 0);
      box.content = '<input type="checkbox" disabled' + (m[1] === " " ? "" : " checked") + ">";
      t.children.unshift(box);
      tokens[i - 2].attrJoin("class", "task");
    }
  });

  function render(source) {
    // YAML front matter is shown as a code block, not as headings and rules.
    var fm = /^---\n([\s\S]*?)\n---[ \t]*(\n|$)/.exec(source);
    if (fm) source = "```yaml\n" + fm[1] + "\n```\n" + source.slice(fm[0].length);
    return md.render(source);
  }

  root.inkleafHTML = render;
  root.inkleafRender = function (source, font) {
    document.documentElement.dataset.font = font;
    var y = window.scrollY;
    document.getElementById("inkleaf-content").innerHTML = render(source);
    window.scrollTo(0, y);
  };
})(typeof window === "undefined" ? globalThis : window);
