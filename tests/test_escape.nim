import std/syncio
import ../src/folio
import ./harness

check(render(text("<b>")) == "&lt;b&gt;", "text escapes")
check(render(raw("<b>")) == "<b>", "raw is raw")
check(render(url("javascript:alert(1)")) == "#", "javascript is neutralized")
check(render(url("/a b")).len > 0, "relative url survives")
check(render(url("https://x.test/a?b=1")) == "https://x.test/a?b=1", "https url")
check(render(css("red")) == "red", "css value")
check(render(css("red; background: url(x)")) == "#", "css injection")
check(render(jsonScript("{\"a\":\"<b>\"}")) == "{\"a\":\"\\u003cb>\"}", "json <")
check(render(el("p", [text("x")])) == "<p>x</p>", "element")
check(render(el("br", [])) == "<br>", "void element")
check(render(el("a", [text("x")]).withAttrs([attr("href", "/y")])) ==
      "<a href=\"/y\">x</a>", "attributes")
check(render(el("input", []).withAttrs([attr("disabled")])) ==
      "<input disabled>", "bare attribute")
check(render(doc([text("a"), raw("b")])) == "ab", "fragment")
check(render(empty & text("x")) == "x", "empty is the identity")
check(render(text("a") & text("b")) == "ab", "concatenation")
harness.finish()