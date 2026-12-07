# folio v2 — typed Nim views (ELM), `Site` as a value, first-class stratus

> **Estado (2026-12-07): implementado en v0.2** (verificable con `./ci/check.sh`).
> Este documento es el spec histórico; donde el código difiere, manda el código
> y estas desviaciones verificadas contra Nimony 0.6.5/stratus reales:
> overload `cls(string)` además del de `openArray` (§3.1.3 vs §3.2); el shell
> usa `src(entry)`, no `href(entry)` (un `<script>` no tiene `href`);
> `siteFaults` no va horneado en `siteRouter` (el fallback raíz del `App` gana
> el empate de prefijo — ver `docs/adapters.md`); el ejemplo importa sólo
> `stratus` de `stratus/http` porque `text`/`empty` de folio colisionan con
> los de Response (ver `AGENTS.md`). La API final: `README.md` y `docs/views.md`.

**Audience:** an agent with no prior context, implementing this from scratch.
**Repo:** `/Users/sebastian.rodriguez/Development/projects/nimony/folio` (all paths below are relative to it).
**Language/toolchain:** Nimony 0.6.5 (the future Nim). Compiler binary `nimony`. It was NOT on `PATH` in the
shell used to write this document; it was found at `/Users/sebastian.rodriguez/Scripts/nimony/bin/nimony`.
Verify with `command -v nimony` and use an absolute path or `NIMONY=...` if needed.
**Sibling repos** live in `/Users/sebastian.rodriguez/Development/projects/nimony/` (stratus, vessel, jot, glyph,
loam, anchor, helm, breeze, pulse, siphon, nimk, …). folio's `nimony.paths` is
`src, ../stratus/src, ../vessel/src, ../jot/src, ../glyph/src` (note: no `../loam/src`).

---

## 0. TL;DR for the implementing agent

1. folio is a compiled HTML page engine. Today a page is authored as an **HTML template file** that a **NIF plugin**
   compiles into a Nim proc returning a `Doc` value. We are deleting the template language, the parser and the
   plugin. **A view becomes a plain typed Nim proc: `proc home(v: Home): Doc`.**
2. The site stops being a loose `seq[Sheet]` plus a separate asset list and becomes **one value**,
   `Site{sheets, assets, outDir}`, consumed by both terminals: `writeSite(site)` (static files) and
   `siteRouter(site)` (stratus routes + assets).
3. The example collapses from three Nim files + eight HTML files into **one Nim file** with a
   `when defined(folioStatic)` switch: with the define it writes `dist/`, without it it serves over HTTP.
4. stratus integration becomes complete: `x.respond(doc)` (already works), an Inertia shell built as a `Doc`
   (`inertiaRoot`), site mounting with `group()`/`mount(sub)` (never `mount("/", …)`), and content-hashed assets
   served by folio (stratus has no static file support at all).
5. **Do not touch stratus.** Every seam needed already exists; a verification table is in §3.6.5.
6. **Working rules of this repo's owner:** show shell commands before running them; never create commits unless
   explicitly asked in the current request; keep the tree compiling after every phase; run `./ci/check.sh`.
7. **folio has no `.git` directory** (verified). Every deletion in §4 is irreversible until it is initialised.
   Phase 0 proposes `git init` + one commit and **requires the owner's explicit approval**.

---

## 1. Context: what folio is today, and why it changes

### 1.1 Current file inventory (verified)

| File | Lines | Purpose |
|---|---|---|
| `src/folio.nim` | 26 | package root: `import ./folio/doc; export doc`, `template view*(decl) {.plugin: "deps/folioview".}`, `template staticView*(render, data) = render(data)` |
| `src/folio/doc.nim` | 240 | the page model: `DocKind`, `Attr`, `Doc`, constructors, `Builder`, emit API, `renderTo`/`render` |
| `src/folio/escape.nim` | 103 | `escapeText`, `escapeUrl`, `escapeCss`, `escapeJsonScript` |
| `src/folio/parse.nim` | 775 | HTML + template parser → `Template`/`ParseError`; assigns the escaping context per `{{ }}` |
| `src/deps/folioview.nim` | 350 | the NIF plugin: `dependsOn(path)`, `slurp(path)`, `parseTemplate`, emits **Nim source text** for `proc <name>*(v: <Ty>; <slot>: Doc = folio.empty …): Doc`, re-parses it to NIF |
| `src/folio/build.nim` | 89 | `Sheet`, `sheetFile`, `writeSite(outDir; sheets; assets)` — runtime only, no page discovery |
| `src/folio/assets.nim` | 63 | `Asset{name, source, target}`, `Assets{items, prefix}`, `assetsOf(dir; names; prefix)` (sha256, first 8 hex chars) |
| `src/folio/stratus.nim` | 28 | `htmlResponse`, `intoResponse`, `sheetHandler`, `mountSheets` — the only HTTP-aware module |
| `examples/site/site.nim` | 87 | 8 types, 8 `view` declarations, 3 demo-data procs, `proc site*(css): seq[Sheet]` |
| `examples/site/build.nim` | 14 | the static generator: `assetsOf(...)` + `writeSite("dist", site(css), assets)` |
| `examples/site/main.nim` | 27 | the server: the same `assetsOf(...)` again, `stratus(newGraph()).mount("/", mountSheets(routes(), site(css)))`, `run(app, defaultConfig(port))` |
| `examples/site/**/*.html` | 8 files, 83 lines | `layouts/{base,marketing}.html`, `pages/{home,pricing,about}.html`, `components/{nav,feature,price}.html` |
| `examples/site/assets/site.css` | 4 | the only asset |
| `tests/` | 5 files | `harness.nim`, `test_escape.nim` (21), `test_parse.nim` (81), `test_view.nim` (58), `test_build.nim` (49), plus 6 fixtures in `tests/views/` |
| `ci/` | 4 scripts | `check.sh` chains `check_layering.sh`, `check_errors.sh`, `check_depends.sh`, `run-tests.sh` |
| `docs/` | 4 files | `design.md`, `template-reference.md`, `escaping.md`, `adapters.md` |
| `spikes/` | 4 files | plugin-mechanism experiments (`spike_a.nim`, `spike_b.nim`, `demo.html`, `deps/minplugin.nim`) |

Nothing outside folio imports folio (grepped the whole `nimony/` tree). `folio.nimble` requires only
`nim >= 0.6.5`.

### 1.2 The two problems

1. **The site is not a value.** `site()` returns `seq[Sheet]` and assets travel separately, so
   `assetsOf("examples/site/assets", @["site.css"])` is duplicated in `examples/site/build.nim:9` and
   `examples/site/main.nim:11`, and a **second program** (`build.nim`) is needed to write `dist/`.
2. **Every component is three artifacts** — a type, a `view x(T, "x.html")` declaration, and an HTML file — with a
   mandatory declaration order, CWD-relative template paths, and `{% extends %}`/`{% slot %}` ceremony. The parser
   (775 lines) plus the plugin (350) are ~1125 of the package's ~1500 lines.

### 1.3 Decisions already made by the owner (fixed — do not relitigate)

1. **Authoring = typed Nim views (ELM pattern, like Lustre for Gleam / Rabbita for MoonBit).** Delete the parser
   and the plugin. A component is a proc from a value to a `Doc`. A layout is a proc taking `Doc` parameters.
   No template files, no `view` declarations, no `dependsOn`, no CWD-relative template paths, no declaration-order
   rule, no `{% extends %}`/`{% slot %}`. Everything stays **compiled**; nothing is evaluated at runtime.
2. **One source file, two modes, selected by `-d:folioStatic`.** With the define the program writes `dist/`;
   without it, the same file serves over HTTP. `examples/site/build.nim` and `examples/site/main.nim` disappear.
3. **First-class stratus = all of it:** (a) `x.respond(doc)` through `IntoResponse`; (b) a folio-provided
   `RootTemplate` for the Inertia shell built from `RootContext`; (c) mounting with `group()`/`mount(sub)` instead
   of `mount("/", …)`; (d) serving the content-hashed assets, because stratus has no static file support.

### 1.4 Alternatives evaluated and rejected (with evidence)

- **A prebuild/task step in `nimk`.** Rejected: `nimk` has **no** `task`, `run`, `build`, `exec` or hook command —
  its dispatch (`/Users/…/nimk/src/nimk/cli.nim:784-801`) knows only
  `init|add|remove|install|lock|skills|doctor|config|nimble|version` and errors on anything else. A task runner
  would have to be built from scratch, and it would add nothing: code generation **already happens inside the
  compiler** (NIF plugin + `dependsOn`, proven by `folio/ci/check_depends.sh`). A prebuild would hide the command,
  not the file.
- **Dynamic/interpreted templates at runtime.** Rejected: contradicts "compiled, not evaluated at runtime", which
  the owner stated explicitly.
- **Hybrid (Nim core + optional `folio/template`).** Rejected by the owner: two ways to do the same thing.

---

## 2. Verified facts you can rely on

### 2.1 Nimony 0.6.5 constraints that shape the design

| Fact | Source | Consequence |
|---|---|---|
| `varargs[T]` is a legal parameter type; multiple args, **zero** args, a fixed param before it, a `seq`/`array` filling the whole slot, and forwarding `varargs` → `openArray` are all proven | `/Users/sebastian.rodriguez/Scripts/nimony/doc/language.md:1107`; compiler test `tests/nimony/calls/tvarargs_openarray.nim`; `siphon/src/siphon/builder.nim:192` | the view DSL can be `el(tag; attrs; kids: varargs[Doc])` |
| `openArray[Attr]` immediately before `varargs[Doc]` is **not** covered by compiler tests | same | Phase 1 is a compile spike with a documented fallback (§3.1.4) |
| A routine may be used **before** its declaration point; forward declarations exist only for backwards compatibility | `doc/language.md:2340-2349` | no declaration-order rule for view procs. Types must still precede their use |
| Nimony forbids iterating a location reached through a `ref` | `folio/src/folio/doc.nim:3-5`, `docs/design.md:43-50` | `Doc` must stay a **value**; every `for` in a view binds the iterable to a `let` first |
| `out` is a keyword | `AGENTS.md:20-22` | never name a parameter `out` (`renderTo(dest: var string)` is already correct) |
| `+` does not concatenate strings | `AGENTS.md:20-22` | use `&` |
| `int` and `int64` are the same type | `AGENTS.md:20-22` | declare **one** `text(x: int)` overload; same suspicion for `float`/`float64` (confirm in the spike) |
| Generic UFCS with brackets does not compile | `stratus/AGENTS.md`, `breeze/AGENTS.md` | `x.respond(d)`, never `x.respond[Doc](d)`; `q.findOne(User, db)` form |
| Named arguments use `=`, not `:` | `stratus/AGENTS.md` | `marketing(v.chrome, hero = h, body = b)`; with `:` Nimony parses an object construction |
| `import` inside a `when` branch is normal | stdlib precedent: `lib/std/dirs.nim:18`, `lib/std/cpuinfo.nim:18`, `lib/std/encodings.nim:68` | the static mode can avoid importing stratus/loam entirely |
| `when` branches preserve module scope | `/Users/sebastian.rodriguez/Scripts/nimony/src/nimony/templates.nim` | a module-level `let app = …` inside the server branch is fine (and required: stratus `AGENTS.md` says a local `App` inside a `{.passive, raises.}` proc miscompiles the middleware seq in 0.6.5) |

### 2.2 folio today — exact API surface

`src/folio/doc.nim`:

```nim
type
  DocKind* = enum dkEmpty, dkRaw, dkText, dkUrl, dkCss, dkJson, dkElement, dkFragment
  Attr* = object
    name*: string
    value*: Doc
    bare*: bool          # `disabled`, not `disabled=""`
  Doc* = object
    kind*: DocKind
    text*: string
    tag*: string
    attrs*: seq[Attr]
    kids*: seq[Doc]

const empty* = Doc(kind: dkEmpty)
proc raw*(s: string): Doc              # emitted verbatim — the only unescaped door
proc text*(s: string): Doc             # HTML-escaped at render
proc url*(s: string): Doc              # URL-filtered at render
proc css*(s: string): Doc              # CSS-filtered at render
proc jsonScript*(s: string): Doc        # JSON inside <script type="application/json">
proc el*(tag: string; kids: openArray[Doc]): Doc
proc doc*(kids: openArray[Doc]): Doc
proc attr*(name, value: string): Attr  # value escaped as text
proc attr*(name: string): Attr         # bare
proc attr*(name: string; value: Doc): Attr
proc attrRaw*(name, value: string): Attr
proc withAttrs*(d: Doc; attrs: openArray[Attr]): Doc
# Builder (newBuilder/open/close/attr/bareAttr/text/url/css/jsonScript/raw/doc/finish)
# emit API (emitText for string|Doc|int|float|bool|char, emitUrl, emitCss, emitJson, part overloads)
proc renderTo*(dest: var string; d: Doc)
proc render*(d: Doc): string
proc `$`*(d: Doc): string
func isEmpty*(d: Doc): bool            # d.kind == dkEmpty — a slot's "not filled" sentinel
proc `&`*(a, b: Doc): Doc              # Doc composition, never string concatenation
```

`renderTo` escapes per `DocKind`: `dkText→escapeText`, `dkUrl→escapeUrl`, `dkCss→escapeCss`,
`dkJson→escapeJsonScript`, `dkRaw` verbatim; void elements (`area base br col embed hr img input link meta param
source track wbr`) emit no closing tag; attributes render `name="<rendered Doc>"` or bare.

Escaping rules (`src/folio/escape.nim`): text escapes `& < > " '`; URL allowlists `http/https/mailto/tel` or a
relative value, rejects `data:` wholesale, anything else becomes `#`; CSS allowlists
`a-zA-Z0-9 space . , # % - _ ( ) /` plus `expression`/`javascript:` rejection, anything else becomes `#`; JSON
escapes only `<` → `\u003c`.

`src/folio/build.nim`: `Sheet{path, doc}`, `BuildError{path, detail}`, `BuildReport{files, bytes}`,
`sheetFile(route)` (`/` → `index.html`, `/precios` → `precios/index.html`, normalises leading/trailing slashes),
`writeSite(outDir; sheets; assets = Assets(items: @[], prefix: "/assets/")): Result[BuildReport, BuildError]`
(creates `outDir`, copies assets to `outDir & prefix & target`, writes each sheet to `outDir & "/" & sheetFile`).

`src/folio/assets.nim`: `AssetError{path, detail}`, `Asset{name, source, target}`,
`Assets{items, prefix}`, `assetsOf(dir; names; prefix = "/assets/")` (reads each file, sha256 hex, first 8 chars,
`target = base & "-" & hash & ext`), `url(a; name): string` (empty for an unknown name), `count(a): int`.

`src/folio/stratus.nim`: `htmlResponse(d; status = 200): Response` (`text(render(d), status)` +
`setHeader("Content-Type", "text/html; charset=utf-8")`), `intoResponse*(d: Doc): Response`,
`sheetHandler(sheet): Handler` (a **factory**, not a loop closure, so each route keeps its own `Doc`),
`mountSheets*(r: Router; sheets: seq[Sheet]): Router`.

Template grammar being deleted (`parse.nim:7-24`): `{{ expr }}`, `{% if/elif/else/end if %}`,
`{% for x in xs %}`, `{% let %}`, `{% extends symbol %}`, `{% slot %}`/`{% block %}`, `{# #}`; uppercase tags
become component calls; `{{ }}` inside a `<script>` without `type="application/json"` is a compile error
(`peScriptExpr`).

### 2.3 stratus seams — exact signatures (all verified by reading the sources)

`stratus/src/stratus/http/types.nim`

```nim
type
  BodyKind* = enum bkEmpty, bkBytes, bkStream, bkUpgrade
  Response* = object
    status*: int
    headers*: Headers
    case body*: BodyKind
    of bkEmpty: discard
    of bkBytes: data*: string
    of bkStream: src*: Reader
    of bkUpgrade: proto*: string

proc empty*(status = 204): Response
proc text*(s: string; status = 200): Response          # text/plain; charset=utf-8
proc json*(s: string; status = 200): Response
proc stream*(r: sink Reader; status = 200, contentType = "application/octet-stream"): Response
proc redirect*(location: string; status = 303): Response
proc withHeader*(r: sink Response; name, value: string): Response
# Headers: add / setHeader / removeHeader / get / getAll / has
type IntoResponse* = concept …                          # :238
proc intoResponse*(s: string): Response                 # :242
proc statusOf*(f: Fault): int                           # :200
proc titleOf*(f: Fault): string                         # :211
proc detailOf*(f: Fault): string                        # :222
```

`stratus/src/stratus/http/exchange.nim`: `Handler* = proc (x: Exchange) {.passive, closure.}` (:32);
`Exchange*` (:43) with `pending*: Response`, `answered*: bool`, `renderer*: FaultRenderer`,
`rendererSet*: bool`, `scope*: Resolver`; `respond*(x; r: sink Response)` (:164, merges `x.pending.headers` into
the answered response and replaces the body); `respond*[T: IntoResponse](x; v: T)` (:180);
`respond*[T: IntoResponse](x; r: Result[T, Fault])` (:195); `fail*(x; f: Fault)` (:183);
`FaultRenderer*` (:76-83), `renderer*(fn)` (:85), `problemJson*()` (:122), `faultText*()` (:138);
`newExchange*(req; scope; tags; deadline = never; lane = -1)` (:148).

`stratus/src/stratus/http/router.nim`: `routes*(): Router` (:250, prefix `""`); `group*(prefix: string): Router`
(:254, prefix normalised — `normalizePrefix("")` returns `""`, :117-125, so `group("")` is valid);
`before*`/`around*`/`onResponse*`/`render*(r; f: FaultRenderer)` (:260/:265/:270/:275 — `render` sets
`rendererSet = true`); `mount*(r; sub: Router)` (:283, uses `sub.prefix`); `mount*(r; prefix; sub)` (:289);
`get*(r; path; h)` (:303); `get*(r; path): RouteDef` (:335) with `.before`/`.around`/`.onResponse`/`.handle`
(:350/:354/:358/:362); `App.render` (:383), `App.mount*(sub: Router)` (:387), `App.mount*(prefix; sub)` (:391);
`flatten` (:419); `seal*(a: App): Result[Sealed, SealError]` (:573); `dispatch*(s: Sealed; x: Exchange)` (:736).

`stratus/src/stratus/http/middleware.nim`: `Middleware* = proc (next: Handler): Handler {.closure, noSideEffect.}`
(:12). A middleware-installed fault renderer must check `not x.rendererSet` first (`docs/http-reference.md:148`).

`stratus/src/stratus/http/inertia/config.nim`

```nim
type
  RootContext* = object      # :21  "pageJson is already script-safe"
    id*, entry*, title*, url*, pageJson*, nonce*: string
  RootRenderer* = proc (ctx: RootContext): string {.closure.}   # :30
  RootTemplate* = ref object
    render*: RootRenderer                                      # :32
proc rootTemplate*(render: RootRenderer): RootTemplate          # :103  "This is where a template engine lands"
proc defaultRoot*(): RootTemplate                               # :107  emits ctx.pageJson verbatim
proc withRoot*(ia: Inertia; root: RootTemplate): Inertia         # :169
proc escapeHtml*(s: string): string                             # :82
proc scriptSafe*(pageJson: string): string                      # :96   "<" -> "\u003c"
let kInertia* = localKey[Inertia]("inertia")                    # :78
```

`stratus/src/stratus/http/inertia/page.nim`: `shellHtml*(ia; x; p; body)` (:536, builds `RootContext`, applies
`scriptSafe`, calls `ia.root.render(ctx)`); `pageResponse*` (:545); `respondPage*(x; ia; p; status = 200)` (:558,
pure) and `respondPage*(x; p; status = 200)` (:568, reads `x.scope.local(kInertia)`).
`middleware.nim`: `inertiaMiddleware*(ia)` (:36), installs the fault bridge only when `not x.rendererSet`
(:64-65). `faults.nim`: `inertiaFaults*(ia)` (:18).

`stratus/src/stratus/http.nim` exports `types`, `exchange`, `inertiaAdapter`, `json`, `middleware`,
`requestid`, `router`; `http/inertia.nim` exports `request`, `props`, `config`, `faults`, `page`, `middleware`.
So `import stratus/http` gives you `RootContext`, `rootTemplate`, `withRoot`, `IntoResponse`, `group`, `mount`,
`Response`, `statusOf`/`titleOf`/`detailOf`.

**stratus has no static/asset serving at all**: no `serveStatic`, `mountDir`, `sendFile`, and no root/asset
directory in `Config` (`serve.nim:16-39`: port, bodyLimit, headMs, requestMs, idleMs, maxRequests, serverName,
checkTargets, compression, poolSize). The only file primitive is `stream*(r: sink Reader; …)`, used manually in
`stratus/examples/http-features/main.nim:91`. folio registering **one route per hashed asset** needs no
directory, no path parsing and no traversal surface.

vessel: `x.scope.bindLocal(k, v)` (`vessel/src/vessel.nim:254`), `x.scope.local(k)` (:262),
`localKey[T](name)` (:140). folio needs none of these: it holds no per-request state.

### 2.4 How to run things

All commands run from the folio root. `-p:src` is required; the example additionally needs
`-p:../loam/src` (loam is example-only and is not in `nimony.paths`). `NIMONY` overrides the binary in
`run-tests.sh`/`ci/*.sh`. Existing gates:

```sh
./run-tests.sh          # for t in tests/test_*.nim; do nimony c -r -p:src "$t"; done
./ci/check.sh           # check_layering.sh -> check_errors.sh -> check_depends.sh -> run-tests.sh
```

`ci/check_layering.sh` compiles a probe importing `folio` + `folio/parse` with `--depfile` and fails if the
depfile mentions `stratus|vessel|siphon|breeze|httpserver|folio/(stratus|build|assets)`.
`ci/check_errors.sh` requires a bad template to fail with `tests/views/bad.html(1, 2)`.
`ci/check_depends.sh` edits an `.html` without touching the `.nim`, recompiles, and requires the new content.
folio has **no** `ci/check_examples.sh` (anchor, helm and stratus have one).

---

## 3. Target design

### 3.1 The view DSL

#### 3.1.1 The three candidate shapes

**Shape A — today's value API plus an attribute vocabulary.** `el("nav", [text("x")]).withAttrs([cls("nav")])`.
Two calls and a bracket pair per element, and `withAttrs` chains right-to-left so an outer element's attributes
are written *after* its children. Verbose; reading order fights the nesting.

**Shape B — Lustre-shaped: `el(tag, attrs, kids...)` (CHOSEN).**

```nim
el("nav", [cls("nav"), data("current", v.current)],
   el("a", [href("/")], text("Inicio")),
   el("a", [href("/precios")], text("Precios")))
```

One call per element, attributes where you expect them, no brackets around children, and the **type check is the
parameter type**: `kids: varargs[Doc]` means a `User` in child position does not compile. This is Lustre's
`html.div(attrs, children)` / Rabbita's shape, and it needs no macro, no plugin and no new syntax.

**Shape C — one `template` per tag** (`h1(...)`, `p(...)`, `nav(...)`). Pleasant, but it is a ~40-line
vocabulary that must forward `varargs` out of a **template** (proven for procs, not for templates) and it cannot
carry attributes, so every real element still needs `el`. Keep it as optional phase-5 polish, never as the core.

#### 3.1.2 The exact core API

In `src/folio/doc.nim`: change `el`/`doc`, delete `Builder` and the emit API, add scalar overloads.

```nim
proc el*(tag: string; attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  ## The element. Attributes first (they may be `[]`), children last.
  result = Doc(kind: dkElement, tag: tag)
  for a in attrs: result.attrs.add a
  for k in kids: result.kids.add k

proc doc*(kids: varargs[Doc]): Doc =
  ## A fragment: the argument of a layout slot, the body of a page.
  result = Doc(kind: dkFragment)
  for k in kids: result.kids.add k

# The type check, moved from the plugin to the call site. No generic `$` fallback on
# purpose: a type with no `text` overload does not compile in a view.
proc text*(s: string): Doc = Doc(kind: dkText, text: s)   # already exists
proc text*(x: int): Doc = text($x)                       # int == int64: ONE overload
proc text*(x: float): Doc = text($x)
proc text*(x: bool): Doc = text($x)
proc text*(x: char): Doc = text($x)
```

Unchanged: `DocKind`, `Attr`, `Doc`, `empty`, `raw`, `url`, `css`, `jsonScript`, `attr(name, value: string)`,
`attr(name)` (bare), `attr(name; value: Doc)`, `attrRaw`, `withAttrs`, `renderTo`, `render`, `$`, `isEmpty`, `&`,
`isVoid`, and everything in `escape.nim`.

**There is exactly one `el`.** Do not keep the 2-argument `el(tag; kids: openArray[Doc])` next to the 3-argument
one: `el("br", [])` would match both (`[]` is an empty array of *either* element type) and become an ambiguity
error. The `[]` tax on attribute-less elements is the price of an unambiguous signature; Shape C's tag templates
are the optional way to pay it later.

#### 3.1.3 New module: the attribute vocabulary

`src/folio/attrs.nim` (new, ~60 lines, imports `./doc` only). The parser used to decide the escaping context from
the attribute name; **now the constructor does**.

```nim
## folio/attrs — the attribute vocabulary.
##
## `href` filters the scheme, `style` filters CSS, everything else escapes as
## text. `attr("href", v)` is a bug: it escapes as text and lets `javascript:`
## through. `ci/check_attrs.sh` greps for it.
import ./doc

# URL context — the exact set parse.nim used (UrlAttrs, parse.nim:79).
proc href*(v: string): Attr = attr("href", url(v))
proc src*(v: string): Attr = attr("src", url(v))
proc action*(v: string): Attr = attr("action", url(v))
proc formAction*(v: string): Attr = attr("formaction", url(v))
proc cite*(v: string): Attr = attr("cite", url(v))
proc poster*(v: string): Attr = attr("poster", url(v))

# CSS context.
proc style*(v: string): Attr = attr("style", css(v))

# Text context, spelled once because they are everywhere.
proc cls*(parts: openArray[string]): Attr =
  var joined = ""
  for i, p in parts:
    if i > 0: joined.add " "
    joined.add p
  result = attr("class", joined)

proc id*(v: string): Attr = attr("id", v)
proc data*(name, v: string): Attr = attr("data-" & name, v)
proc aria*(name, v: string): Attr = attr("aria-" & name, v)
```

Everything else (`charset`, `name`, `content`, `rel`, `type`, `lang`, `placeholder`, `hx-*`) uses
`attr(name, value: string)` — text escaping is the correct context for all of them. `type` is a keyword: write
`attr("type", "application/json")`; do not add a proc named `type`.

`src/folio.nim` becomes:

```nim
## folio — a page is a value; folio writes it.
##
## The core knows std only: no HTTP, no JSON, no files, no parser, no plugin.
import ./folio/doc
import ./folio/attrs

export doc
export attrs
```

#### 3.1.4 Phase 1 compile spike (do this before anything else)

Create `spikes/dsl_spike.nim` and run `nimony c -r -p:src spikes/dsl_spike.nim`. Each block is one fact and has
a fallback.

```nim
import std/[syncio, assertions]
import folio

# S1 — openArray[Attr] immediately before varargs[Doc], object element type.
proc el2(tag: string; attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  result = Doc(kind: dkElement, tag: tag)
  for a in attrs: result.attrs.add a
  for k in kids: result.kids.add k

# S2 — zero varargs + an empty attrs literal.
let a = el2("br", [])
# S3 — a seq fills the whole varargs slot.
var kids: seq[Doc] = @[text("x")]
let b = el2("p", [], kids)
# S4 — default value of a const object type.
const nothing = Doc(kind: dkEmpty)
proc layout(content: Doc = nothing): Doc = content
# S5 — named arguments with `=`, after a positional one.
proc two(x: int; y: Doc = nothing; z: Doc = nothing): Doc = y
let c = two(1, y = text("a"), z = text("b"))
# S6 — the scalar overloads (only `int`, never `int` + `int64`).
proc text(x: int): Doc = Doc(kind: dkText, text: $x)
proc text(x: float): Doc = Doc(kind: dkText, text: $x)
proc text(x: bool): Doc = Doc(kind: dkText, text: $x)
proc text(x: char): Doc = Doc(kind: dkText, text: $x)
# S7 — an if-expression as a call argument.
let d = el2("main", [], if kids.len > 0: text("a") else: text("b"))
# S8 — a varargs template forwarding to a varargs proc (Shape C).
template h1(kids: varargs[Doc]): Doc = el2("h1", [], kids)

echo render(a), " ", render(b), " ", render(c), " ", render(d), " ", render(h1(text("t")))
echo "spike: ok"
```

| Spike | Risk | Fallback if it fails |
|---|---|---|
| S1 | **Medium.** `openArray` before `varargs` is not in the compiler tests (only a fixed param before `varargs` is) | `proc el*(tag: string; attrs: openArray[Attr]; kids: openArray[Doc])` — brackets everywhere; the rest of the design is unchanged |
| S2 | Low (`echoSum()` and `empty([])` are both tested) | `el("br", [], [])` |
| S3 | Low (`total(@[1,2,3])` is tested) | `doc(kids)` + `el(tag, attrs, [kids])` |
| S4 | Low | `content: Doc = Doc(kind: dkEmpty)`, or make the slot required |
| S5 | Low (stratus uses `inertia(version = "1", …)`) | positional args |
| S6 | Low, but confirm `float`/`float64` behave like `int`/`int64` | declare only `int` and `float`; document that `int32`/`uint` need `$` at the call site |
| S7 | Low (`if` expressions exist, `language.md:2132`) | bind with `let` first — recommended anyway |
| S8 | **Medium** (proven for procs, not templates) | drop Shape C entirely; write `el("h1", [], …)` |

**If S1 fails, stop and re-plan the DSL** — do not silently fall back, because every example in §3.3 assumes it.
Re-check the ergonomics of §3.3 before writing the example.

### 3.2 Before / after for every example file

`examples/site/components/nav.html` → `proc nav`

```nim
proc nav*(v: Nav): Doc =
  el("nav", [cls("nav"), data("current", v.current)],
     el("a", [href("/")], text("Inicio")),
     el("a", [href("/precios")], text("Precios")),
     el("a", [href("/nosotros")], text("Nosotros")))
```

`examples/site/components/feature.html` → `proc feature`

```nim
proc feature*(v: Feature): Doc =
  el("article", [cls("feature")],
     el("h3", [], text(v.title)),
     el("p", [], text(v.body)))
```

`examples/site/components/price.html` → `proc price`. The template's
`class="price{% if v.featured %} price--featured{% end if %}"` becomes an ordinary Nim `if` — and it is *more*
honest, because the branch is a value, not markup:

```nim
proc price*(v: Price): Doc =
  let kind = if v.featured: "price price--featured" else: "price"
  el("article", [cls(kind)],
     el("h2", [], text(v.name)),
     el("p", [cls("amount")], text(v.amount)),
     el("p", [cls("note")], text(v.note)))
```

`examples/site/layouts/base.html` → `proc base` (a layout is a proc with `Doc` parameters; `content` is the
`{% slot content %}`)

```nim
proc base*(c: Chrome; content: Doc = empty): Doc =
  ## The skeleton.
  let main =
    if content.isEmpty:
      el("main", [cls("empty")],
         el("p", [], text("Esta página todavía no tiene contenido.")))
    else:
      content
  doc(
    raw("<!doctype html>"),
    el("html", [attr("lang", "es")],
       el("head", [],
          el("meta", [attr("charset", "utf-8")]),
          el("meta", [attr("name", "viewport"),
                      attr("content", "width=device-width, initial-scale=1")]),
          el("title", [], text(c.title)),
          el("meta", [attr("name", "description"),
                      attr("content", c.description)]),
          el("link", [attr("rel", "stylesheet"), href(c.css)])),
       el("body", [],
          main,
          el("footer", [], text("© " & $c.year & " Acme S.A.")))))
```

Notes that matter: the doctype is the only `raw` (author markup); `<meta>`/`<link>` are void, so `renderTo`
emits no closing tag; `+` never concatenates strings — `&` does; `$c.year` is an `int` and `text(int)` exists,
but here it is folded into one string so there is one text node.

`examples/site/layouts/marketing.html` → `proc marketing` (`{% extends base %}` plus two slots)

```nim
proc marketing*(c: Chrome; hero: Doc = empty; body: Doc = empty): Doc =
  ## `{% extends base %}` is a call. Two slots with defaults, exactly as the
  ## template had them.
  let h =
    if hero.isEmpty: el("header", [cls("hero")], el("h1", [], text(c.title)))
    else: hero
  let b =
    if body.isEmpty: el("p", [], text(c.description))
    else: body
  base(c, content = doc(nav(c.nav), h, el("main", [], b)))
```

`examples/site/pages/home.html` → `proc home`

```nim
proc home*(v: Home): Doc =
  let items = v.features          # a `let` before the loop: Nimony + refs
  var kids: seq[Doc] = @[]
  for f in items:
    kids.add(feature(f))
  marketing(v.chrome,
    hero = el("header", [cls("hero")],
              el("h1", [], text(v.chrome.title)),
              el("p", [], text(v.chrome.description)),
              el("a", [cls("cta"), href("/precios")], text("Ver precios"))),
    body = el("section", [cls("features")], kids))
```

`kids` is a `seq[Doc]`, and a `seq` fills the whole `varargs[Doc]` slot, so the loop result is passed without
brackets.

`examples/site/pages/pricing.html` → `proc pricing`

```nim
proc pricing*(v: Pricing): Doc =
  let items = v.prices
  var kids: seq[Doc] = @[]
  for p in items:
    kids.add(price(p))
  marketing(v.chrome,
    hero = el("header", [cls("hero")],
              el("h1", [], text("Precios")),
              el("p", [], text("Sin sorpresas."))),
    body = doc(el("section", [cls("prices")], kids),
               el("p", [cls("note")], text(v.note))))
```

`examples/site/pages/about.html` → `proc about`

```nim
proc about*(v: About): Doc =
  marketing(v.chrome,
    hero = el("header", [cls("hero")], el("h1", [], text("Nosotros"))),
    body = el("p", [], text(v.body)))
```

### 3.3 `Site`: the single source of truth

New `src/folio/site.nim` — values only (imports `./doc` and `./assets`; no HTTP, no directory creation):

```nim
## folio/site — the manifest: routes, assets, output directory.
##
## One value, two consumers: `writeSite` writes it, `siteRouter` mounts it.
## Nothing in it is a literal written twice.
import ./doc
import ./assets

type
  Sheet* = object
    path*: string   ## the route: "/", "/precios"
    doc*: Doc

  Site* = object
    sheets*: seq[Sheet]
    assets*: Assets
    outDir*: string  ## "dist"

proc newSite*(sheets: openArray[Sheet]; assets: Assets; outDir = "dist"): Site =
  result = Site(assets: assets, outDir: outDir)
  for s in sheets: result.sheets.add s
```

`Sheet` **moves here from `build.nim`** so `folio/stratus` no longer depends on `folio/build` (which does file
IO). `sheetFile`, `BuildError` and `BuildReport` stay in `build.nim`.

`src/folio/assets.nim`: `Asset` gains one field, because `assetsOf` already reads the file to hash it — the same
bytes must be the ones served and the ones written:

```nim
Asset* = object
  name*: string      ## "site.css"
  source*: string    ## where it was read from
  target*: string    ## "site-3f9a1c2b.css"
  content*: string   ## the bytes that were hashed: serve these, write these
```

`writeSite` then writes `a.content` instead of re-reading `a.source`: one read, one hash, one copy, and the hash
can never disagree with the bytes.

### 3.4 The two terminals and the `-d:folioStatic` switch

```nim
# src/folio/build.nim
proc writeSite*(s: Site): Result[BuildReport, BuildError]
  ## Writes s.sheets under s.outDir (route -> file, see sheetFile) and
  ## s.assets.items under s.outDir & s.assets.prefix.
```

```nim
# src/folio/stratus.nim
proc siteRouter*(s: Site): Router
  ## group("") with one GET per sheet + group(s.assets.prefix) with one GET
  ## per content-hashed asset. Mount it with `mount(sub)`, never `mount("/", …)`.
```

Both take the same value; neither takes a literal.

**The mode switch is user-side `when defined(folioStatic)`, not a folio template.** Why, definitively:

1. A folio template that expands to server code would make `folio` import `stratus/serve` and `loam/boot`.
   `loam` is **not** in `folio.nimony.paths` nor in `folio.nimble`, and `stratus/serve` pulls `std/httpserver` +
   `std/ioring` into a static build that must not link an HTTP server at all.
2. Imports inside a template body belong to the template's scope, not the call site's, so the template could not
   even name `run`/`defaultConfig` for the caller.
3. `when` branches are module scope in Nimony and `import` inside a `when` branch is standard practice in the
   stdlib (`lib/std/dirs.nim:18`, `lib/std/cpuinfo.nim:18`, `lib/std/encodings.nim:68`).

The cost is ~12 lines of `when` in the example. That is the right place for it: the *terminal* is the app's
decision, the *value* is folio's.

### 3.5 The single example file, end to end

`examples/site/site.nim` replaces `site.nim` + `build.nim` + `main.nim` + the 8 HTML files:

```nim
## The site: one file, two modes.
##
##   nimony c -r -d:folioStatic -p:src -p:../loam/src examples/site/site.nim  # -> dist/
##   nimony c -r -p:src -p:../loam/src examples/site/site.nim                 # -> :8080
##
## Everything above the `when` is shared: types, views, data, assets, Site.
## The `when` only picks the terminal.

import std/[syncio, result, assertions]
import folio
import folio/assets
import folio/site

type
  Nav* = object
    current*: string

  Feature* = object
    title*, body*: string

  Price* = object
    name*, amount*, note*: string
    featured*: bool

  Chrome* = object          ## what a layout needs; every page embeds one
    title*, description*, css*: string
    year*: int
    nav*: Nav

  Home* = object
    chrome*: Chrome
    features*: seq[Feature]

  Pricing* = object
    chrome*: Chrome
    prices*: seq[Price]
    note*: string

  About* = object
    chrome*: Chrome
    body*: string

# ------------------------------------------------------------- components --
# nav / feature / price exactly as in §3.2

# ----------------------------------------------------------------- layouts --
# base / marketing exactly as in §3.2

# ------------------------------------------------------------------ pages --
# home / pricing / about exactly as in §3.2

# ------------------------------------------------------------------- data --

proc homeData*(css: string): Home =
  Home(chrome: Chrome(title: "Hojas que se sirven rápido",
                      description: "Landing pages compiladas, sin runtime.",
                      css: css, year: 2026, nav: Nav(current: "home")),
       features: @[
         Feature(title: "Compilado", body: "El HTML se chequea contra el tipo."),
         Feature(title: "Estático", body: "writeSite escribe dist/ y listo.")])

proc pricingData*(css: string): Pricing =
  Pricing(chrome: Chrome(title: "Precios", description: "Tres planes, sin letra chica.",
                         css: css, year: 2026, nav: Nav(current: "precios")),
          prices: @[
            Price(name: "Solo", amount: "$0", note: "Una landing", featured: false),
            Price(name: "Pro", amount: "$12", note: "Todo el sitio", featured: true)],
          note: "Los precios no incluyen impuestos.")

proc aboutData*(css: string): About =
  About(chrome: Chrome(title: "Nosotros", description: "Gente y hojas.",
                       css: css, year: 2026, nav: Nav(current: "nosotros")),
        body: "Somos un estudio chico.")

# ------------------------------------------------------------------- site --

proc site*(): Site =
  ## One value: routes + assets + out dir. Both modes consume it, so
  ## "examples/site/assets", "site.css" and "dist" are written exactly once.
  let assets = case assetsOf("examples/site/assets", @["site.css"])
    of Ok(a): a
    of Err(e): raiseAssert("assets: " & $e)
  let css = assets.url("site.css")
  result = newSite(
    sheets = @[Sheet(path: "/", doc: home(homeData(css))),
               Sheet(path: "/precios", doc: pricing(pricingData(css))),
               Sheet(path: "/nosotros", doc: about(aboutData(css)))],
    assets = assets,
    outDir = "dist")

# ------------------------------------------------------------------ modes --

when defined(folioStatic):
  import folio/build
  let report = writeSite(site())
  case report
  of Ok(r): echo "wrote ", r.files.len, " files, ", r.bytes, " bytes"
  of Err(e): echo "build: ", $e
else:
  import std/logging
  import vessel
  import stratus/http
  import stratus/serve
  import folio/stratus
  import loam/boot

  let env = loadOrExit(@["examples/site/.env"])
  let port = env.getPort("PORT", 8080'u16).valueOrExit()
  let app = stratus(newGraph()).mount(siteRouter(site()))

  proc serve() {.passive, raises.} =
    info("folio site on ", port)
    run(app, defaultConfig(port))

  try:
    serve()
  except:
    echo "server failed"
```

The `App` is built at **module level** (stratus `AGENTS.md`: a local `App` inside a `{.passive, raises.}` proc
miscompiles the middleware seq to C in 0.6.5). `run` keeps the old `main.nim` shape. The server branch imports
`stratus/serve` and `loam/boot`; the static branch does not, so `-d:folioStatic` does not even need
`-p:../loam/src`.

### 3.6 The stratus adapter

All of it lives in `src/folio/stratus.nim` (28 → ~190 lines). Imports: `std/strutils`, `stratus/http`, `./doc`,
`./attrs`, `./site`, `./assets`.

#### 3.6.1 `x.respond(doc)` — unchanged, already correct

```nim
proc htmlResponse*(d: Doc; status = 200): Response =
  result = text(render(d), status)
  result.setHeader("Content-Type", "text/html; charset=utf-8")

proc intoResponse*(d: Doc): Response = htmlResponse(d)
```

`IntoResponse` (`types.nim:238`) is satisfied by `intoResponse` being visible, so `x.respond(doc)` resolves
through `respond[T: IntoResponse]` (`exchange.nim:180`). Nothing to change.

#### 3.6.2 The Inertia `RootTemplate`

```nim
proc shell*(ctx: RootContext; head: Doc = empty): Doc =
  ## The Inertia shell as a Doc. Same DOM contract as stratus's defaultRoot():
  ## the data-page JSON script, the mount div, the module entry.
  var pageAttrs: seq[Attr] = @[attr("data-page", ctx.id),
                               attr("type", "application/json")]
  var entryAttrs: seq[Attr] = @[attr("type", "module"), href(ctx.entry)]
  if ctx.nonce.len > 0:
    pageAttrs.add attr("nonce", ctx.nonce)
    entryAttrs.add attr("nonce", ctx.nonce)
  result = doc(
    raw("<!doctype html>"),
    el("html", [attr("lang", "en")],
       el("head", [],
          el("meta", [attr("charset", "utf-8")]),
          el("meta", [attr("name", "viewport"),
                      attr("content", "width=device-width, initial-scale=1")]),
          el("title", [], text(ctx.title)),
          head),
       el("body", [],
          el("script", pageAttrs, jsonScript(ctx.pageJson)),
          el("div", [attr("id", ctx.id)]),
          el("script", entryAttrs))))

proc inertiaRoot*(head: Doc = empty): RootTemplate =
  ## The bridge: a RootTemplate whose shell is a Doc. Use with withRoot().
  let extra = head
  result = rootTemplate(proc (ctx: RootContext): string {.closure.} =
    render(shell(ctx, extra)))

proc docRoot*(f: proc (ctx: RootContext): Doc {.closure.}): RootTemplate =
  ## A RootTemplate from any Doc renderer: the app owns the shell entirely.
  result = rootTemplate(proc (ctx: RootContext): string {.closure.} =
    render(f(ctx)))
```

Which context for which `RootContext` field — this is the whole point of the module:

| Field | Constructor | Why |
|---|---|---|
| `id` | `attr("data-page", ctx.id)`, `attr("id", ctx.id)` | text escaping — identical to `escapeHtml` (`config.nim:82`), which is what `defaultRoot` uses |
| `entry` | `href(ctx.entry)` | a URL: `escapeUrl` rejects `javascript:`/`data:` and percent-encodes; `defaultRoot` only HTML-escapes it. Strictly safer |
| `title` | `text(ctx.title)` | text escaping = `escapeHtml` |
| `pageJson` | `jsonScript(ctx.pageJson)` | `shellHtml` already ran `scriptSafe` (`page.nim:541`); `escapeJsonScript` only rewrites `<`, so applying it twice is idempotent. **Never `text(...)`** — that would HTML-escape the JSON and break the page |
| `nonce` | `attr("nonce", ctx.nonce)` | text escaping, on **both** scripts, exactly like `defaultRoot` |
| `url` | unused by default | `currentUrl(x, p.url)`; an app that wants a canonical link uses `el("link", [attr("rel", "canonical"), href(ctx.url)])` through `docRoot` |
| `head` param | spliced into `<head>` | `empty` renders nothing (`dkEmpty` → `discard`), so no `isEmpty` branch is needed |

#### 3.6.3 Mounting with `group()`

```nim
proc sheetHandler*(sheet: Sheet): Handler =
  ## A factory, not a loop closure: a fresh location per call, so each route
  ## keeps its own Doc. (Unchanged from today.)
  result = proc (x: Exchange) {.passive, closure.} =
    x.respond(sheet.doc)

proc siteRouter*(s: Site): Router =
  ## The whole site as one group. Never `mount("/", …)`: mount the group.
  result = group("")
  for sh in s.sheets:
    result = result.get(sh.path, sheetHandler(sh))
  if s.assets.count() > 0:
    var assets = group(s.assets.prefix)      # "/assets/" -> "/assets"
    for a in s.assets.items:
      assets = assets.get("/" & a.target, assetHandler(a))
    result = result.mount(assets)
```

Call site: `stratus(newGraph()).mount(siteRouter(site()))` — `App.mount(sub: Router)` (`router.nim:387`)
composes `sub.prefix` (empty = root). `group` normalises the prefix (`router.nim:254`, `normalizePrefix` at
:117), so `/assets/` + `/site-c183d620.css` → `/assets/site-c183d620.css`, byte-identical to
`assets.url("site.css")`. Duplicate sheet paths become a **startup** `reDuplicateRoute` from `seal()` — a check
the plugin never gave you.

Optional (recommended, phase 4): an HTML fault renderer so a site's 404 is not `application/problem+json`:

```nim
proc siteFaults*(page: Doc = empty): FaultRenderer =
  result = renderer(proc (x: Exchange; f: Fault): Response {.closure.} =
    let d = if page.isEmpty: defaultFaultPage(f) else: page
    htmlResponse(d, statusOf(f)))
```

`defaultFaultPage` uses `titleOf(f)` and — **only when `statusOf(f) < 500`** — `detailOf(f)`. Never `detailOf`
for `Internal`: stratus `AGENTS.md` is explicit that a trace must not reach a client. Mount it with
`group("").render(siteFaults())`; `Router.render` sets `rendererSet`, which is what stops the Inertia bridge from
overwriting it (`inertia/middleware.nim:64`).

#### 3.6.4 Serving the content-hashed assets

```nim
func contentTypeOf*(name: string): string =
  ## By extension, lowercased. Unknown is octet-stream — never text/html.
  result = "application/octet-stream"
  var dot = -1
  for i, c in name:
    if c == '.': dot = i
  if dot < 0: return
  let ext = toLowerAscii(name[dot + 1 .. ^1])
  case ext
  of "css": result = "text/css; charset=utf-8"
  of "js", "mjs": result = "text/javascript; charset=utf-8"
  of "json", "map": result = "application/json; charset=utf-8"
  of "svg": result = "image/svg+xml"
  of "png": result = "image/png"
  of "jpg", "jpeg": result = "image/jpeg"
  of "gif": result = "image/gif"
  of "webp": result = "image/webp"
  of "avif": result = "image/avif"
  of "ico": result = "image/x-icon"
  of "woff": result = "font/woff"
  of "woff2": result = "font/woff2"
  of "ttf": result = "font/ttf"
  of "otf": result = "font/otf"
  of "txt": result = "text/plain; charset=utf-8"
  of "html": result = "text/html; charset=utf-8"
  of "xml": result = "application/xml; charset=utf-8"
  of "wasm": result = "application/wasm"
  of "pdf": result = "application/pdf"
  of "mp4": result = "video/mp4"
  of "webm": result = "video/webm"
  else: discard

proc assetResponse*(a: Asset): Response =
  result = Response(status: 200, headers: newSeq[Header](), body: bkBytes, data: a.content)
  result.setHeader("Content-Type", contentTypeOf(a.target))
  result.setHeader("Cache-Control", "public, max-age=31536000, immutable")
  result.setHeader("X-Content-Type-Options", "nosniff")

proc assetHandler*(a: Asset): Handler =
  ## A factory like sheetHandler: each route owns its Asset.
  result = proc (x: Exchange) {.passive, closure.} =
    x.respond(assetResponse(a))
```

**Bytes in memory, not `stream(openReader(...))`.** Reasoning, verified in the sources:

- `assetsOf` already reads the file (`readFile`) to compute the hash, so the content is in hand; serving it is a
  copy, not a second open.
- The served bytes and the bytes `writeSite` writes are then provably the same value — no TOCTOU between hash
  and body.
- `stream(openReader(path), 200, ct)` works and does **not** leak (stratus reads to EOF in `serve.nim:116-124`
  and `Reader` has a `=destroy` that closes the core), but `openReader` goes through `submitOpen` + `suspend()`:
  an io_uring round trip per request for bytes that never change. Keep the streaming variant for assets too large
  to hold (a `serveFromDisk: bool` switch is a one-line addition).

**Cache headers.** `public, max-age=31536000, immutable` is safe *because* the filename carries the content hash:
a changed byte changes the URL, so a cached response can never be stale. No `ETag`/`Last-Modified` and no
conditional-request handling — with `immutable` they are dead weight. `nosniff` stops a browser from re-typing an
asset. **Ceiling:** the hash is 8 hex chars = 32 bits; for a site with a handful of assets a collision is ~1e-9,
but `immutable` makes a collision serve the *wrong* bytes forever. If folio ever hashes thousands of assets,
widen `digest[0 .. 7]` to 12-16 chars in `assetsOf` — that is the only place to change.

#### 3.6.5 Does anything require touching stratus? **No.** Verified item by item

| Need | Exists at | Change |
|---|---|---|
| `IntoResponse` + `respond[T: IntoResponse]` | `types.nim:238`, `exchange.nim:180` | none; folio's `intoResponse(d: Doc)` satisfies the concept |
| `RootContext`, `RootRenderer`, `RootTemplate`, `rootTemplate`, `withRoot` | `inertia/config.nim:21,30,32,103,169`; exported by `http.nim:16` → `inertia.nim:37` | none |
| `group`, `mount(sub)`, `get(path, handler)`, `render(FaultRenderer)`, `seal`, `dispatch` | `router.nim:254,283,303,275,573,736` | none |
| `Response` with a `bkBytes` body + `setHeader` | `types.nim:85,105,59` | none |
| `stream(r: sink Reader; status; contentType)` | `types.nim:116` | none (not used by default) |
| `statusOf` / `titleOf` / `detailOf` | `types.nim:200,211,222` | none |
| static/asset serving | does not exist | **not needed**: folio registers one route per hashed asset |
| request scope (`bindLocal`) | `vessel.nim:254` | not needed; folio holds no per-request state |
| `Config` root dir | absent (`serve.nim:16-39`) | not needed |

Two stratus behaviours to *respect*, not change: a group with `render(...)` sets `rendererSet`, which
deliberately blocks the Inertia fault bridge; and `mount("/", …)` must stay out of the example
(`stratus/AGENTS.md:17-20`).

---

## 4. Deletions and what replaces each capability

> **folio has no `.git`.** Commit first (Phase 0) or every line below is unrecoverable.

| Delete | Lines / files | Capability it provided | Replacement |
|---|---|---|---|
| `src/deps/folioview.nim` (+ the now-empty `src/deps/`) | 350 | compile-time template → proc, `dependsOn`, template error positions | nothing: a view **is** a `proc`; the compiler type-checks it |
| `src/folio/parse.nim` | 775 | context-inferred escaping (`Ctx`, `isUrlAttr`, `<style>`, `<script type="application/json">`); the `<script>`-with-expression **compile error**; whitespace control; `{# #}`; error positions | **escaping:** the typed constructors `text`/`url`/`css`/`jsonScript` and the attribute vocabulary — the context is chosen at the call site. **The `<script>` rule degrades from a compile error to a convention** (`docs/escaping.md` + `ci/check_attrs.sh`); say so honestly. **Whitespace control:** gone (§10). **Comments:** Nim comments. **Errors:** compiler errors |
| `src/folio.nim:11-18` `template view*` | 8 | `view name(Type, "file.html")` | `proc name*(v: Type): Doc` |
| `src/folio.nim:20-27` `template staticView*` | 8 | names the static terminal | nothing; `writeSite(site)` / `siteRouter(site)` name the mode, and the `Doc` is just `home(data)` |
| `src/folio/doc.nim:88-141` `Builder`, `newBuilder`, `open`, `close`, `attr`, `bareAttr`, `text`, `url`, `css`, `jsonScript`, `raw`, `doc`, `finish` | 54 | the imperative shape the plugin emitted | `el` / `doc` / `attr` / `withAttrs` — values, no stack |
| `src/folio/doc.nim:143-163` `emitText`, `emitUrl`, `emitCss`, `emitJson`, `part` | 21 | the plugin's type check and its scalar conversions | `varargs[Doc]` typing + the `text` overload set; `part` was only ever called by the plugin |
| `src/folio/stratus.nim:25-28` `mountSheets` | 4 | one route per sheet | `siteRouter(s: Site)` (also mounts assets) |
| `docs/template-reference.md` | 76 | the `{{ }}`/`{% %}` grammar | new `docs/views.md` |
| `tests/test_parse.nim`, `tests/test_view.nim`, `tests/views/{bad,base,feature,kitchen,landing,simple}.html` | 81 + 58 + 6 files | parser and plugin coverage | `tests/test_attrs.nim`, `tests/test_views.nim`, `tests/test_site.nim`, `tests/test_stratus.nim` |
| `ci/check_errors.sh` | 29 | "a template error points at the `.html`" | `ci/check_types.sh`: a non-`Doc` child must not compile |
| `ci/check_depends.sh` | 39 | `dependsOn` invalidation | **nothing** — and that is a gain: assets are read at *runtime*, so editing `site.css` no longer needs a recompile at all (the hash and the URL change on the next run) |
| `examples/site/build.nim`, `examples/site/main.nim` | 14 + 27 | the two terminals | the `when defined(folioStatic)` block |
| `examples/site/layouts/{base,marketing}.html`, `pages/{home,pricing,about}.html`, `components/{nav,feature,price}.html` | 8 files, 83 lines | the markup | the view procs in `examples/site/site.nim` |
| `spikes/spike_a.nim`, `spikes/spike_b.nim`, `spikes/demo.html`, `spikes/deps/minplugin.nim` | 4 files | plugin-mechanism spikes | the phase-1 DSL spike, deleted afterwards |
| `nimcache-attr/`, `nimcache-cold/`, `nimcache-ex1..4/`, `nimcache-t1..t6/` | dirs | old experiments | `rm -rf` (already gitignored) |

**Do not delete:** `escape.nim` (all five filters still used), `withAttrs` (still the way to add attributes to a
`Doc` you did not build), `renderTo`/`render`/`$`/`isEmpty`/`&`, `sheetFile`, `assetsOf`, `url`, `count`,
`htmlResponse`, `intoResponse`, `sheetHandler`, `tests/harness.nim`, `tests/test_escape.nim`,
`tests/assets/site.css`, `examples/site/assets/site.css`, `.env.example`, the root `deps/` dir (empty,
unreferenced).

Nothing outside folio imports folio (grepped the whole `nimony/` tree: only `folio/src/deps/folioview.nim`
imports `folio/parse`, and it is being deleted).

---

## 5. Tests

`./run-tests.sh` compiles `tests/test_*.nim` with `-p:src` from the repo root.

| File | Asserts |
|---|---|
| `tests/test_escape.nim` (**update**) | all existing checks, rewritten to `el(tag, attrs, kids…)`: `el("p", [], text("x")) == "<p>x</p>"`, `el("br", []) == "<br>"`, `el("a", [href("/y")], text("x")) == "<a href=\"/y\">x</a>"`, `el("input", [attr("disabled")]) == "<input disabled>"`, `doc(...)`, `empty & text("x")`, `text("a") & text("b")`. **New:** `render(text(42)) == "42"`, `render(text(true)) == "true"`, `render(text('x')) == "x"`, `render(text(1.5)) == "1.5"` — the replacement for `emitText`'s coverage |
| `tests/test_attrs.nim` (**new**) | `href("javascript:alert(1)")` → `href="#"`; `href("/a b")` → `href="/a%20b"`; `href("https://x.test/a?b=1")` unchanged; `src`, `action`, `formAction`, `cite`, `poster` all URL-filtered; `style("red; background:url(x)")` → `style="#"`; `style("red")` → `style="red"`; `cls(["a","b"])` → `class="a b"`; `cls([])` → `class=""`; `data("current","home")` → `data-current="home"`; `aria("label","x")` → `aria-label="x"`; `attr("title","<x>")` → `title="&lt;x&gt;"` (text context, and the trap `href` exists to avoid); `attr("disabled")` bare; `attrRaw` verbatim |
| `tests/test_views.nim` (**new**) | the port of `test_view.nim`, now over hand-written views: layout title/footer present; a component renders inside a loop **twice**; the slot **default** ships when `content.isEmpty`; `<x>` in text and in an attribute escapes; the conditional class yields `price--featured` only when `featured`; `marketing` with no `hero`/`body` renders both defaults; forward reference works (a page proc declared before the layout it calls) |
| `tests/test_site.nim` (**new**) | the port of `test_build.nim`: `sheetFile("/")`, `("/precios")`, `("/precios/")`, `("nosotros")`; `newSite(...)` field round-trip; `assetsOf` hashed URL prefix/suffix and `url("nope.css") == ""`; `writeSite(site)` writes 2 pages + 1 asset under `outDir`; `Asset.content` is written verbatim (assert the copied file equals the in-memory string, not a re-read) |
| `tests/test_stratus.nim` (**new**) | `intoResponse(doc)` → 200 + `text/html; charset=utf-8`; `x.respond(doc)` through the concept on a `newExchange` (`x.pending.data`); `siteRouter(site)` → `seal()` → the manifest contains `/`, `/precios`, `/nosotros` **and** `/assets/site-<hash>.css`; driving `sealed.dispatch(x)` on the asset path gives 200 + `Cache-Control: public, max-age=31536000, immutable` + `text/css; charset=utf-8`; `shell(RootContext(...))` keeps the Inertia contract (`data-page`, `type="application/json"`, `<div id="app">`, `type="module" src=…`), puts `nonce` on **both** scripts only when non-empty, escapes a hostile `title`/`id`/`nonce`, turns a `javascript:` `entry` into `#`, and keeps `pageJson` **unescaped except `<` → `\u003c`**; `inertiaRoot().render(ctx) == render(shell(ctx))`; `docRoot(f)` returns `render(f(ctx))`; optional `siteFaults` 404 body never contains the `Internal` detail |

`tests/test_stratus.nim` needs `vessel`, `stratus/http` and `{.feature: "assumeSync".}` — all already available
(`nimony.paths` has `../stratus/src`, `../vessel/src`, `../jot/src`, `../glyph/src`, and `tests/harness.nim`
already sets `assumeSync`). Drive handlers exactly like `stratus/tests/test_renderer_closure.nim`
(`newExchange(req, resolver(g), tags)` + `s.dispatch(x)`), and follow `stratus/tests/test_router_manifest.nim`
for sealing/inspecting a router.

---

## 6. CI

`ci/check_layering.sh` — the probe must stop importing `folio/parse`:

```sh
cat > "$tmp/probe.nim" <<'EOF'
import folio
let d = el("p", [attr("class", "x")], text("hi"))
discard render(d)
EOF
```

Keep the depfile grep unchanged (`stratus|vessel|siphon|breeze|httpserver|folio/(stratus|build|assets)`).
**Add a second probe** for the new value module — it may reach `folio/assets` but must not reach a framework:

```sh
cat > "$tmp/probe2.nim" <<'EOF'
import folio/site
let s = newSite([], Assets(items: @[], prefix: "/assets/"), "dist")
discard s.sheets.len
EOF
```

and grep it only for `stratus|vessel|siphon|breeze|httpserver`.

`ci/check_errors.sh` → **`ci/check_types.sh`** (the promise survives, the mechanism changes):

```sh
cat > "$tmp/probe.nim" <<'EOF'
import folio
type User = object
  name: string
let u = User(name: "x")
discard el("p", [], u)     # must NOT compile: no Doc overload
EOF
```

Assert a non-zero exit **and** that the output mentions `Doc` or a type mismatch. Same for a bad attribute
value (`el("p", [u], [])`).

`ci/check_depends.sh` → **delete**, and delete its line from `ci/check.sh`. There are no compile-time inputs
left.

`ci/check_attrs.sh` (**new**, cheap, replaces "the parser picks the context"): grep `src/` and `examples/` for
`attr("href"`, `attr("src"`, `attr("action"`, `attr("formaction"`, `attr("cite"`, `attr("poster"`,
`attr("style"` and fail with "use href()/src()/style() — attr() escapes as text".

`ci/check_examples.sh` (**new**, sibling shape):

```sh
#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
cd "$root"
loam="$root/../loam/src"

"$nimony" c -d:folioStatic -p:src -p:"$loam" -o:"$root/nimcache/check-site-static" examples/site/site.nim
"$nimony" c -p:src -p:"$loam" -o:"$root/nimcache/check-site-serve"  examples/site/site.nim
# the static mode is also a run: dist/ is gitignored
"$root/nimcache/check-site-static" >/dev/null
test -f dist/index.html && test -f dist/precios/index.html && test -f dist/nosotros/index.html
echo "examples: ok"
```

`ci/check.sh` becomes: `check_layering.sh`, `check_types.sh`, `check_attrs.sh`, `run-tests.sh`,
`check_examples.sh`.

---

## 7. Docs and `AGENTS.md`

| File | Action |
|---|---|
| `README.md` | rewrite the quick start (no `view`, no `.html`, no `staticView`), the surface table (add `el`/`doc`/attrs vocabulary, `Site`, `newSite`, `writeSite(site)`, `siteRouter`, `inertiaRoot`, `docRoot`), "Qué no hace" (no parser, no plugin, no `{% %}`), the two commands, the v0.2 status line |
| `docs/design.md` | rewrite theses 2/4/5: (2) "la plantilla se compila" → "la vista es un proc; no hay plantilla"; (4) inheritance → "un layout es un proc con parámetros `Doc`"; (5) "el escape es estático" → "el escape lo elige el constructor". Delete "Por qué un plugin y no un macro" and "El builder". Keep "Modelo de datos" (`Doc` es un valor). Add "Por qué `varargs[Doc]`" with the compiler-test evidence |
| `docs/escaping.md` | rewrite the table as *which constructor to use where*; keep the URL/CSS/JSON rules verbatim; **state the two regressions honestly**: `attr("href", v)` escapes as text (mitigated by `check_attrs.sh`) and a JS `<script>` with a `text()` child is no longer a compile error (convention + review) |
| `docs/adapters.md` | rewrite: `writeSite(site)`, `siteRouter(site)` + `group()`, asset serving (bytes, content types, `immutable`), `shell`/`inertiaRoot`/`docRoot` and the per-field context table, `siteFaults` |
| `docs/template-reference.md` | **delete** |
| `docs/views.md` | **new**: `el`/`doc`/`raw`/`text` overloads, the attribute vocabulary, layouts as procs with `Doc` params + `isEmpty` defaults, the `let`-before-`for` rule, `seq[Doc]` filling a `varargs` slot, and the "what you give up" list |
| `AGENTS.md` | see below |

`AGENTS.md` — lines that become false, and what they should say:

| Current line | Verdict | New text |
|---|---|---|
| "**Plugin, no macro.** La compilación de plantillas es un NIF plugin…" (:7-11) | **false** | "**No hay plugin ni parser.** Una vista es `proc name(v: T): Doc`. `src/deps/` y `src/folio/parse.nim` no existen; si alguien los reinstaura, es una decisión de arquitectura, no un refactor." |
| "**`Doc` es un valor, no un ref.**" (:12-14) | **true, keep** | keep, and add: "`kids: varargs[Doc]` y `attrs: openArray[Attr]`; `Doc` nunca es `ref`." |
| "**El contexto es del parser.**" (:15-17) | **false** | "**El contexto es del constructor.** `text`/`url`/`css`/`jsonScript` y el vocabulario de `folio/attrs` (`href`, `src`, `action`, `formAction`, `cite`, `poster`, `style`). `attr("href", v)` es un bug: `ci/check_attrs.sh` lo rechaza. Un contexto nuevo se agrega en `attrs.nim` **y** en `docs/escaping.md`." |
| "**El código generado es aburrido.**" (:18-19) | **false** | "**Los `for` llevan un `let` intermedio** (`let items = v.features; for f in items:`): Nimony no deja iterar una ubicación alcanzada por un `ref`, y ahora eso lo escribe la persona, no el generador." |
| "**Nombres prohibidos en Nimony**…" (:20-22) | **true, keep** | keep verbatim; add "`int`/`int64` y `float`/`float64`: un solo overload por familia" |
| "**Tests.** … `test_escape`, `test_parse`, `test_view`, `test_build`" (:23-25) | **false** | "`./run-tests.sh`; un archivo por área (`test_escape`, `test_attrs`, `test_views`, `test_site`, `test_stratus`). Los snippets de los docs tienen que estar en `examples/site/site.nim` o en un test." |
| "**Ejemplo.** `nimony c -r -p:src examples/site/build.nim`…" (:26-27) | **false** | "`nimony c -r -d:folioStatic -p:src -p:../loam/src examples/site/site.nim` escribe `dist/`; sin `-d:folioStatic` sirve. `dist/` es el golden." |
| — | **new** | "**Un solo `el`.** No agregues `el(tag, kids)` junto a `el(tag, attrs, kids)`: `el("br", [])` se vuelve ambiguo." |
| — | **new** | "**`Site` es el contrato.** Rutas, assets y `outDir` se declaran una vez en `newSite`; `writeSite` y `siteRouter` lo consumen. No dupliques un literal entre los dos modos." |
| — | **new** | "**Assets en runtime.** `assetsOf` lee y hashea al arrancar; `Asset.content` es la única fuente de bytes (se sirve y se escribe). No hay `dependsOn` que mantener." |
| — | **new** | "**Nada de `mount("/", …)`**; `siteRouter` devuelve un grupo y se monta con `mount(sub)`." |

---

## 8. Phases and verification commands

`NIMONY` overrides the binary. All commands run from the folio root. **Show the commands to the owner before
running them.**

### Phase 0 — make the deletions reversible (requires the owner's explicit approval)

```sh
git init && git add -A && git commit -m "folio v0.1: plugin + parser baseline"
```

Verify: `git status --porcelain` empty. **Do not start Phase 6 without this.** The owner drives git themselves:
never commit or push unless the current request says so.

### Phase 1 — the DSL spike

Write `spikes/dsl_spike.nim` (§3.1.4).

```sh
nimony c -r -p:src spikes/dsl_spike.nim
```

Exit 0 + `spike: ok` → proceed. Otherwise apply the §3.1.4 fallback for the failing block; **if S1 fails, stop
and re-plan** (fall back to `openArray[Doc]` kids and re-check the ergonomics of §3.2 before writing the
example).

### Phase 2 — core DSL

`src/folio/doc.nim` (new `el`/`doc`/`text` overloads; delete `Builder`, `emit*`, `part`), new
`src/folio/attrs.nim`, `src/folio.nim` (delete `view`/`staticView`, export `attrs`), update
`tests/test_escape.nim`, add `tests/test_attrs.nim`.

```sh
nimony c -r -p:src tests/test_escape.nim && nimony c -r -p:src tests/test_attrs.nim
```

Both must print `ok: N checks`. `tests/test_parse.nim` and `tests/test_view.nim` still compile at this point
(they only use the plugin), so this phase is independently green.

### Phase 3 — `Site`, assets, writer

New `src/folio/site.nim`; `src/folio/assets.nim` gains `content`; `src/folio/build.nim` → `writeSite(s: Site)`;
port `tests/test_build.nim` → `tests/test_site.nim`.

```sh
nimony c -r -p:src tests/test_site.nim
```

### Phase 4 — the stratus adapter

`src/folio/stratus.nim`: `assetResponse`/`assetHandler`/`contentTypeOf`/`siteRouter`/`shell`/`inertiaRoot`/
`docRoot` (+ optional `siteFaults`); add `tests/test_stratus.nim`.

```sh
nimony c -r -p:src tests/test_stratus.nim
```

This is the phase that can surprise you (closures over `Doc`, `seal()` at module scope, `dispatch` in a test).
If `newGraph()`/`seal()` misbehaves at module scope, follow `stratus/tests/test_router_manifest.nim` exactly.

### Phase 5 — the example

Rewrite `examples/site/site.nim` (§3.5), delete `build.nim`/`main.nim` and the 8 HTML files.

```sh
nimony c -r -d:folioStatic -p:src -p:../loam/src examples/site/site.nim
ls -R dist && head -c 400 dist/index.html
nimony c -p:src -p:../loam/src -o:nimcache/site examples/site/site.nim
cp examples/site/.env.example examples/site/.env && ./nimcache/site &
curl -si localhost:8080/ ; curl -si localhost:8080/assets/…
```

Diff the new `dist/index.html` against the old one by hand: the structure must be identical modulo whitespace
(the old templates were indented; the new output is one line). **That diff is the real acceptance test of the
whole migration.**

### Phase 6 — deletions

Everything in §4.

```sh
grep -rn "folioview\|parseTemplate\|staticView\|newBuilder\|emitText\|mountSheets" src tests examples ci docs || echo "clean"
```

### Phase 7 — CI, docs, `AGENTS.md`

```sh
./ci/check.sh && ./ci/check_examples.sh && ./run-tests.sh
```

All three must end `ok`. Update `README.md`, `docs/design.md`, `docs/escaping.md`, `docs/adapters.md`, new
`docs/views.md`, `AGENTS.md`.

---

## 9. Risks and mitigations

| # | Risk | Mitigation |
|---|---|---|
| R1 | `openArray[Attr]` before `varargs[Doc]` is untested in the compiler suite | Phase 1 spike; fallback `openArray[Doc]` kids |
| R2 | a `varargs` **template** forwarding to a `varargs` proc (Shape C) | optional; drop it if S8 fails |
| R3 | no `git` in folio | Phase 0, with the owner's approval |
| R4 | ambiguity if two `el` overloads exist | exactly one `el`; documented in `AGENTS.md` |
| R5 | `import` inside a `when` branch, or a module-level `let app` inside it | stdlib precedent + the existing `main.nim` shape; fallback: unconditional imports at the top (loses "the static build links no HTTP server") |
| R6 | `text` overloads: `int`/`int64` (and possibly `float`/`float64`) collide | one overload per family; spike S6 |
| R7 | memory cost of `Asset.content` | small for a site; `serveFromDisk` variant documented in §3.6.4 |
| R8 | 8-hex-char hash + `immutable` = a collision caches wrong bytes forever | widen the digest slice if the asset count ever grows |
| R9 | the JS-`<script>` compile error and the URL-context enforcement are gone | `ci/check_attrs.sh` + `docs/escaping.md` + review; accept it explicitly |
| R10 | stratus's `check_kernel_independence` / middleware purity are unaffected (folio only *imports* stratus) | nothing to run there; just do not edit stratus |

---

## 10. The honest ceiling — what this design gives up

1. **No designer-editable HTML.** Everything is Nim. A designer cannot open a file and see the page. This is the
   single biggest loss and it is structural, not fixable with sugar.
2. **No whitespace control.** The old parser dropped the indentation of a line containing only `{% %}`; now the
   output is one long line unless you insert `raw("\n")` nodes. Browsers do not care; `git diff dist/` does. A
   `pretty(d: Doc): string` renderer is a ~40-line pure function over the value tree and can be added later
   without touching anything else — that is the payoff of `Doc` being a value.
3. **Escaping context is now a human discipline.** `attr("href", v)` compiles and escapes as text. The parser
   used to make that mistake impossible. `check_attrs.sh` is a grep, not a type system.
4. **Two parser guarantees became conventions**: no expressions in a JS `<script>`, and no tags inside attribute
   values (the latter is now impossible anyway).
5. **More tokens per page.** A page that was 16 lines of HTML is ~20 lines of Nim with more punctuation. You buy
   jump-to-definition, rename, and a real type checker over the markup.
6. **`{% let %}` / `{% if %}` sugar is gone** — you write Nim, which is more verbose and infinitely more capable.
7. **Asset paths stay CWD-relative** (`assetsOf("examples/site/assets", …)`), because assets are read at runtime.
   The templates' CWD-relative paths are gone; the assets' are not.

**If designer-editable HTML comes back**, the cheapest path is *not* the plugin:

- **Source generator (recommended).** Keep `parse.nim` out of `src/` (move it to `tools/gen_views.nim`), reuse it
  verbatim, and emit **Nim view source** — `el("a", [href("/x")], text(v.title))` — into a committed `.nim` file.
  The runtime stays parser-free and plugin-free; `ci/check_generated.sh` fails when the `.html` and the generated
  `.nim` disagree. `Ctx`/`isUrlAttr`/`rawTag` map 1:1 onto `text`/`url`/`css`/`jsonScript` and the attribute
  vocabulary, so the generator is mostly a printer. `dependsOn` is replaced by "regenerate and commit".
- **Full compile-time templates** would mean reinstating `src/deps/folioview.nim` + `template view*`, but
  emitting the **new** value API instead of the `Builder` — the plugin would shrink to a printer, and
  `dependsOn`/`errorTree` would come back with it. That is a deliberate architecture decision, not a refactor;
  `AGENTS.md` should say so.

---

## 11. Critical files

- `src/folio/doc.nim` — `el`/`doc`/`text`; delete `Builder`, `emit*`, `part`
- `src/folio/attrs.nim` — new, the attribute vocabulary with escaping context
- `src/folio/site.nim` — new, `Sheet` + `Site` + `newSite`
- `src/folio/assets.nim` — `Asset.content`
- `src/folio/build.nim` — `writeSite(s: Site)`
- `src/folio/stratus.nim` — `siteRouter`, assets, `shell`/`inertiaRoot`/`docRoot`, `siteFaults`
- `src/folio.nim` — delete `view`/`staticView`, export `attrs`
- `examples/site/site.nim` — the whole one-file example
- `ci/check_layering.sh`, `ci/check_types.sh`, `ci/check_attrs.sh`, `ci/check_examples.sh`, `ci/check.sh`
- `AGENTS.md`, `README.md`, `docs/{design,escaping,adapters,views}.md`