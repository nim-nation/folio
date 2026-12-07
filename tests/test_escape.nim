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
check(render(el("p", [], text("x"))) == "<p>x</p>", "element")
check(render(el("br", [])) == "<br>", "void element")
check(render(el("a", [href("/y")], text("x"))) == "<a href=\"/y\">x</a>",
      "attributes")
check(render(el("input", [attr("disabled")])) == "<input disabled>",
      "bare attribute")
check(render(doc(text("a"), raw("b"))) == "ab", "fragment")
check(render(empty & text("x")) == "x", "empty is the identity")
check(render(text("a") & text("b")) == "ab", "concatenation")
# scalar overloads: the type check moved from the compiler plugin to here
eqStr(render(text(42)), "42", "text int")
eqStr(render(text(true)), "true", "text bool")
eqStr(render(text('x')), "x", "text char")
eqStr(render(text(1.5)), "1.5", "text float")
harness.finish()