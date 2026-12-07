# Package: folio
# A page is a value; folio writes it. Compile-time templates with a typed
# contract, contextual escaping, and a static site writer.
version       = "0.1.0"
author        = "nim-nation"
description   = "Compile-time HTML templates for Nimony: typed views, contextual escaping, static pages"
license       = "MIT"
srcDir        = "src"

# The core is a leaf: std only. `folio/stratus`, `folio/build` and
# `folio/assets` are adapters that live in the same package, exactly like
# pulse's. `ci/check_layering.sh` proves the core never reaches stratus.
requires "nim >= 0.6.5"