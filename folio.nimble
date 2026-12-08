# Package: folio
# A page is a value; folio writes it. Typed Nim views (proc T -> Doc),
# contextual escaping by constructor, one Site value for disk and HTTP.
version       = "0.3.0"
author        = "nim-nation"
description   = "Typed Nim views for Nimony: a page is a Doc value, escaping by constructor, Site for static writer and stratus router"
license       = "MIT"
srcDir        = "src"

# The core is a leaf: std only. `folio/site` is a value module (it may
# reach `folio/assets`, never a framework); `folio/stratus`, `folio/build`
# and `folio/assets` are adapters that live in the same package, exactly
# like pulse's. `ci/check_layering.sh` proves the core never reaches stratus.
requires "nim >= 0.6.5"
requires "https://github.com/nim-nation/stratus#v0.5.2"