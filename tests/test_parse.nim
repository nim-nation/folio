import std/[syncio, result]
import ../src/folio/parse
import ./harness

proc ok(path, text: string): Template =
  case parseTemplate(path, text)
  of Ok(t): result = t
  of Err(e):
    raiseAssert("unexpected parse error: " & $e)

proc err(path, text: string): ParseError =
  case parseTemplate(path, text)
  of Ok(t): raiseAssert("expected a parse error")
  of Err(e): result = e

# text and expressions
let t1 = ok("a.html", "<h1>{{ v.title }}</h1>")
eqInt(t1.nodes.len, 1, "one element")
eqStr(t1.nodes[0].tag, "h1", "tag")
eqInt(t1.nodes[0].kids.len, 1, "one child")
eqStr(t1.nodes[0].kids[0].text, "v.title", "expr source")
check(t1.nodes[0].kids[0].ctx == cxText, "text context")

# attributes and contexts
let t2 = ok("a.html", "<a href=\"/x/{{ v.slug }}\" title=\"{{ v.name }}\" hidden>x</a>")
eqInt(t2.nodes[0].attrs.len, 3, "three attributes")
check(t2.nodes[0].attrs[0].nodes[1].ctx == cxUrl, "href is a URL context")
check(t2.nodes[0].attrs[1].nodes[0].ctx == cxAttr, "title is an attr context")
check(t2.nodes[0].attrs[2].nodes.len == 0, "hidden is bare")

# control flow
let t3 = ok("a.html", "{% if v.a %}<b>x</b>{% elif v.b %}y{% else %}z{% end if %}")
check(t3.nodes[0].kind == nkIf, "if node")
eqInt(t3.nodes[0].branches.len, 3, "three branches")

let t4 = ok("a.html", "{% for f in v.features %}<li>{{ f.name }}</li>{% end for %}")
eqStr(t4.nodes[0].iterVar, "f", "loop var")
eqStr(t4.nodes[0].iterExpr, "v.features", "loop expr")

# slots, blocks, extends
let t5 = ok("a.html", "{% extends base %}{% block content %}<p>{{ v.x }}</p>{% end block %}")
eqStr(t5.extends, "base", "extends symbol")
eqStr(t5.blocks[0], "content", "block name")

let t6 = ok("a.html", "<main>{% slot body %}<p>empty</p>{% end slot %}</main>")
eqStr(t6.slots[0], "body", "slot name")

# json script vs js script
let t7 = ok("a.html", "<script type=\"application/json\">{{ v.json }}</script>")
check(t7.nodes[0].kids[0].ctx == cxJson, "json script context")

let e1 = err("a.html", "<script>{{ v.x }}</script>")
check(e1.kind == peScriptExpr, "no expressions in <script>")
eqInt(e1.line, 1, "script error line")

# errors carry position
let e2 = err("pages/x.html", "<div>\n  <span>x</div>")
check(e2.kind == peMismatchedTag, "mismatched close")
eqInt(e2.line, 2, "mismatch line")
eqInt(e2.col, 12, "mismatch col")
eqStr(e2.path, "pages/x.html", "error path")

let e3 = err("a.html", "<p>{{ v.x</p>")
check(e3.kind == peUnclosedExpr, "unclosed expression")

# comments vanish, doctype survives
let t8 = ok("a.html", "<!doctype html>{# nada #}<p>x</p>")
eqInt(t8.nodes.len, 2, "doctype plus paragraph")
eqStr(t8.nodes[0].text, "<!doctype html>", "doctype raw")

# control flow inside an HTML attribute value
let t9 = ok("a.html", "<div class=\"a{% if v.x %} b{% end if %}\">x</div>")
eqInt(t9.nodes[0].attrs[0].nodes.len, 2, "attr segments")
check(t9.nodes[0].attrs[0].nodes[1].kind == nkIf, "if inside an attribute")

let e4 = err("a.html", "<Feature x=\"{% if v.x %}a{% end if %}\" />")
check(e4.kind == peBadSegment, "component attributes are values")

let e5 = err("a.html", "<div title=\"<b>x</b>\"></div>")
check(e5.kind == peAttrTag, "no tags inside attributes")

harness.finish()