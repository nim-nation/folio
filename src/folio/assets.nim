## folio/assets — declared assets, content-hashed, no directory scanning.
##
## The set is explicit: `assetsOf("assets", ["site.css"])` reads, hashes and
## returns the URLs. The same value feeds the views and the static writer, so
## a page and its dist/ copy can never disagree.

import std/[syncio, strutils, result]
import std/crypto/sha2

type
  AssetError* = object
    path*: string
    detail*: string

  Asset* = object
    name*: string     ## the logical name: "site.css"
    source*: string   ## where it was read from
    target*: string   ## the hashed file name: "site-3f9a1c2b.css"
    content*: string  ## the bytes that were hashed: serve these, write these

  Assets* = object
    items*: seq[Asset]
    prefix*: string   ## "/assets/"

func `$`*(e: AssetError): string =
  result = e.detail & ": " & e.path

# ----------------------------------------------------------- the public URL --

func assetPrefix*(p: string): string =
  ## The one normal form of a prefix: leading slash, trailing slash, no
  ## repeated slashes. `""`, "/", "assets" and "/assets" all mean "/assets/",
  ## so a prefix can never make `url`, `writeSite` and `siteRouter` disagree.
  result = "/"
  var prevSlash = true
  for c in p:
    if c == '/':
      if not prevSlash:
        result.add c
        prevSlash = true
    else:
      result.add c
      prevSlash = false
  if not prevSlash:
    result.add '/'

func assetUrl*(a: Assets; it: Asset): string =
  ## The one public path of an asset. The writer and the router both consume
  ## it, so a page cannot link to a path the other terminal disagrees with.
  result = assetPrefix(a.prefix) & it.target

func splitExt(name: string): (string, string) =
  var dot = -1
  for i, c in name:
    if c == '.': dot = i
  if dot > 0:
    result = (name[0 ..< dot], name[dot .. ^1])
  else:
    result = (name, "")

proc assetsOf*(dir: string; names: openArray[string];
               prefix = "/assets/"): Result[Assets, AssetError] =
  ## Reads every declared asset, hashes its content and computes its URL.
  ## A missing file is a value, not a crash.
  var a = Assets(items: @[], prefix: assetPrefix(prefix))
  for name in names:
    let source = dir & "/" & name
    var content = ""
    try:
      content = readFile(source)
    except:
      return err(AssetError(path: source, detail: "cannot read asset"))
    let (base, ext) = splitExt(name)
    let digest = toHex(sha256(content))
    let hash = digest[0 .. 7]
    a.items.add Asset(name: name, source: source,
                      target: base & "-" & hash & ext, content: content)
  result = ok(a)

proc url*(a: Assets; name: string): string =
  ## The public URL of a declared asset. Names are validated by `assetsOf`;
  ## an unknown name is a programming error and yields an empty URL.
  for it in a.items:
    if it.name == name:
      return assetUrl(a, it)
  result = ""

proc count*(a: Assets): int =
  result = a.items.len