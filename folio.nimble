# Package: folio
# A page is a value; folio writes it. Typed Nim views (proc T -> Doc),
# contextual escaping by constructor, one Site value for disk and HTTP.
version       = "0.4.1"
author        = "nim-nation"
description   = "Typed Nim views for Nimony: a page is a Doc value, escaping by constructor, Site for static writer and stratus router"
license       = "MIT"
srcDir        = "src"

# The core is a leaf: std only. `folio/site` is a value module (it may
# reach exactly `stratus/assets`, never the HTTP kernel); `folio/stratus`
# and `folio/build` are adapters that live in the same package, exactly like
# pulse's. `ci/check_layering.sh` proves the core never reaches the HTTP
# layer and that `folio/site` reaches exactly `stratus/assets`.
requires "nim >= 0.6.5"
requires "https://github.com/nim-nation/stratus#v0.6.0"