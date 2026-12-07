## Spike A driver. Editing demo.html must rebuild this without touching the .nim.

import std/[syncio, assertions]

type Demo = object
  title: string
  subtitle: string

template demo(path: static string) {.plugin: "deps/minplugin".}

demo("spikes/demo.html")

let d = Demo(title: "Hola", subtitle: "Mundo")
let html = demoPage(d)
echo html
if html != "<h1>Hola</h1>\n<p>Mundo</p>\n":
  raiseAssert("unexpected: " & html)
echo "spike_a: ok"