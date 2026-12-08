# folio — sitio de ejemplo

Un sitio de tres páginas, dos layouts y tres componentes, en **un solo
archivo** (`site.nim`): todo lo compartido va antes del `when`, y el `when`
sólo elige el terminal.

Desde la raíz del paquete (`folio/`):

```sh
# generar dist/ (no necesita -p:../loam/src: no importa stratus)
nimony c -r -d:folioStatic -p:src examples/site/site.nim

# servir en :8080
cp examples/site/.env.example examples/site/.env   # PORT=8080
nimony c -r -p:src -p:../loam/src examples/site/site.nim
```

Rutas: `/`, `/precios`, `/nosotros`, más el asset hasheado bajo `/assets/`.

`site.nim` es el contrato: tipos, vistas, datos de demo y `site()` (el valor
`Site`). Las rutas viven en tres constantes (`pHome`, `pPricing`,
`pAbout`): el nav (`routes()`) y el `Site` leen las mismas, así que cada
path se escribe una vez. Con `-d:folioStatic` llama a `writeSite(site())`;
sin el define importa stratus/loam y sirve `siteRouter(site())`. Nota: importa sólo
`stratus` de `stratus/http` (`from stratus/http import stratus`) para que
`text`/`empty` de Response no colisionen con los de folio en las vistas —
ver `docs/adapters.md`.