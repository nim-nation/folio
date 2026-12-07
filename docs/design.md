# folio — diseño

`folio` nace de una restricción y una negativa: `stratus` no tiene motor de
plantillas (el shell es un proc), y no debe tenerlo. La costura ya existe
(`RootTemplate`), pero las landing pages no necesitan el shell: necesitan HTML
compilado y un contrato.

## La tesis

1. **Una página es un valor.** `Doc` es un objeto con cuatro formas: markup
   crudo, valor dinámico en un contexto, elemento y fragmento. Se compone con
   `&`, se renderiza en una pasada y no conoce HTTP.
2. **La plantilla se compila.** Un plugin NIF lee el `.html` en compilación,
   lo parsea y emite un `proc` concreto. En runtime no hay parser.
3. **El contexto es un tipo.** La vista ve un solo nombre, `v`. No hay
   variables del módulo, ni `with`, ni herencia de contexto.
4. **La herencia es subtipado.** `{% extends base %}` es una llamada a un proc
   importado; `Home = ref object of Base` es lo que el compilador chequea.
   `{% slot %}` es un parámetro `Doc`; `{% block %}` es el argumento.
5. **El escape es estático.** El parser sabe dónde está cada `{{ }}` y lo
   compila a una función distinta (texto, URL, CSS, JSON). Go adivina en
   runtime con una máquina de estados; acá la posición es un hecho de
   compilación.
6. **Explícito sobre mágico.** Componentes = procs importados. Archivos = un
   path literal. Assets = una lista declarada. Errores = valores.

## Por qué un plugin y no un macro

Nimony reemplazó los macros por plugins NIF. Además de ser el mecanismo real,
el plugin da tres cosas que el macro no:

- `dependsOn(path)`: editar el HTML invalida la caché del build.
- `errorTree(msg, at)`: el error apunta a `pages/home.html:12`, no al call
  site. Se logra internando el nombre en el mismo pool que el árbol generado
  (`nifcore.fallbackPool.filenames.getOrIncl`); `writePluginTree` lo
  re-interna por string al cruzar de pool.
- `needTypes`: disponible para inspeccionar los campos del tipo. v0.1 no lo
  necesita para los campos (el compilador los chequea); es el camino para un
  mensaje con "¿quisiste decir…?".

## Modelo de datos

`Doc` es un **valor**, no un `ref`. Nimony prohíbe iterar una ubicación
alcanzada por un `ref` (un alias podría mutarla durante el loop), y eso hacía
imposible renderizar un árbol de refs sin `uncheckedBorrow`. El valor también
resuelve el nil: `default(Doc)` es `dkEmpty`, así que no hay `nil Doc` en
ningún lado.

El costo es copia de seqs al cerrar un builder; para una página es ruido.
Si algún día importa, el camino es `ensureMove`/`sink`, no volver a refs.

## El builder

El código generado es imperativo y aburrido: un `var b = newBuilder()`,
`b.open`, `b.attr`, `b.close`, `result = b.finish()`. Los `for` se emiten con
un `let` intermedio porque el iterable puede ser un campo de un `ref`:

```nim
let it1 = v.features
for f in it1:
  ...
```

## Layouts

Un layout es una vista normal con agujeros:

```nim
proc marketing*(v: Marketing; hero: Doc = folio.empty): Doc
```

`{% extends marketing %}` verifica que el tipo de la página sea subtipo de
`Marketing` y pasa cada `{% block %}` como argumento. El layout se puede
renderizar solo (`marketing(Marketing(...))`) y testear sin página.

## Límites conscientes

- Sin runtime: no hay `parseFile` para contenido editable. Un CMS necesita un
  `folio/dynamic` aislado, con un segundo lenguaje de expresiones.
- `{% %}` no se permite en valores de atributo: la condición se resuelve en el
  tipo o se expresa con `data-*`.
- No se reindenta: cada archivo es lindo por separado; las costuras entre
  archivos quedan como quedan.
- Las líneas con sólo `{% %}` o `{# #}` no emiten su indentación ni su salto.