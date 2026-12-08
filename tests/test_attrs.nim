import std/syncio
import folio
import ./harness

# URL context: the scheme is filtered, not just escaped
eqStr(render(el("a", [href("javascript:alert(1)")], text("x"))),
      "<a href=\"#\">x</a>", "href javascript")
eqStr(render(el("a", [href("/a b")], text("x"))),
      "<a href=\"/a%20b\">x</a>", "href percent-encodes space")
eqStr(render(el("a", [href("https://x.test/a?b=1")], text("x"))),
      "<a href=\"https://x.test/a?b=1\">x</a>", "href https unchanged")
eqStr(render(el("img", [src("javascript:alert(1)")])),
      "<img src=\"#\">", "src javascript")
eqStr(render(el("form", [action("data:text/html,x")])),
      "<form action=\"#\"></form>", "action data")
eqStr(render(el("button", [formAction("vbscript:x")], text("go"))),
      "<button formaction=\"#\">go</button>", "formAction vbscript")
eqStr(render(el("blockquote", [cite("javascript:x")], text("q"))),
      "<blockquote cite=\"#\">q</blockquote>", "cite javascript")
eqStr(render(el("video", [poster("javascript:x")])),
      "<video poster=\"#\"></video>", "poster javascript")

# CSS context
eqStr(render(el("div", [style("red; background:url(x)")], text("x"))),
      "<div style=\"#\">x</div>", "style injection")
eqStr(render(el("div", [style("red")], text("x"))),
      "<div style=\"red\">x</div>", "style value")
eqStr(render(el("div", [style("url(x)")], text("x"))),
      "<div style=\"url(x)\">x</div>", "style allows url()")

# text context, spelled once
eqStr(render(el("div", [cls(["a", "b"])], text("x"))),
      "<div class=\"a b\">x</div>", "cls joins")
eqStr(render(el("div", [cls([])], text("x"))),
      "<div class=\"\">x</div>", "cls empty")
eqStr(render(el("div", [cls("nav")], text("x"))),
      "<div class=\"nav\">x</div>", "cls single")
eqStr(render(el("div", [data("current", "home")], text("x"))),
      "<div data-current=\"home\">x</div>", "data")
eqStr(render(el("div", [aria("label", "x")], text("x"))),
      "<div aria-label=\"x\">x</div>", "aria")

# the name of data-*/aria-* is markup: a computed name cannot become markup
eqStr(render(el("div", [data("x onload=alert(1)", "v")], text("y"))),
      "<div data-invalid=\"v\">y</div>", "data name is sanitized")
eqStr(render(el("div", [aria("a\" onclick=\"b", "v")], text("y"))),
      "<div aria-invalid=\"v\">y</div>", "aria name is sanitized")
eqStr(render(el("div", [data("currentValue", "v")], text("y"))),
      "<div data-currentvalue=\"v\">y</div>", "data name folded to lowercase")
eqStr(render(el("div", [data("", "v")], text("y"))),
      "<div data-invalid=\"v\">y</div>", "empty data name is invalid")
eqStr(render(el("div", [data("user.id", "v")], text("y"))),
      "<div data-invalid=\"v\">y</div>", "dot in data name is invalid")
eqStr(render(el("div", [id("main")], text("x"))),
      "<div id=\"main\">x</div>", "id")

# attr() is text context — and the trap href() exists to avoid
eqStr(render(el("div", [attr("title", "<x>")], text("y"))),
      "<div title=\"&lt;x&gt;\">y</div>", "attr escapes as text")
eqStr(render(el("input", [attr("disabled")])), "<input disabled>", "attr bare")
eqStr(render(el("div", [attrRaw("title", "<x>")], text("y"))),
      "<div title=\"<x>\">y</div>", "attrRaw verbatim")

harness.finish()