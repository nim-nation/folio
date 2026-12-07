# folio — sitio de ejemplo

Un sitio de tres páginas, dos layouts y tres componentes. El servidor y el
generador comparten la misma lista de hojas (`site.nim`).

Desde la raíz del paquete (`folio/`):

```sh
# generar dist/
nimony c -r -p:src examples/site/build.nim

# servir
cp examples/site/.env.example examples/site/.env   # PORT=8080
nimony c -o:bin/site -p:src -p:../loam/src examples/site/main.nim
./bin/site
```

Rutas: `/`, `/precios`, `/nosotros`.

`site.nim` es el contrato: los tipos, las declaraciones `view`, los datos y
`site(css)`. `main.nim` sólo monta las rutas; `build.nim` sólo escribe.