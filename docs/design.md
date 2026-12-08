# folio — diseño

`folio` nace de una restricción y una negativa: `stratus` no tiene motor de
plantillas (el shell es un proc), y no debe tenerlo. La costura ya existe
(`RootTemplate`), pero las landing pages no necesitan el shell: necesitan HTML
compilado y un contrato.

## La tesis

1. **Una página es un valor.** `Doc` es un objeto con formas: markup crudo,
   valor dinámico en un contexto, elemento y fragmento. Se compone con `&`,
   se renderiza en una pasada y no conoce HTTP.
2. **La vista es un proc; no hay plantilla.** Una vista es
   `proc nombre(v: Tipo): Doc`. En runtime no hay parser ni evaluación: el
   programa construye el `Doc` con código Nim común, chequeado por el
   compilador.
3. **El contexto es un tipo.** La vista ve un solo nombre, `v`. Los hijos son
   `varargs[Doc]`: un valor de otro tipo en posición de hijo no compila.
   No hay variables del módulo, ni `with`, ni herencia de contexto.
4. **Un layout es un proc con parámetros `Doc`.** Cada página incrusta el
   valor de chrome que el layout necesita (`Chrome`) y pasa los pedazos como
   argumentos `hero = ...`, `body = ...`, `content = ...`. El default de un
   slot es `empty`; `isEmpty` decide si se usa el default (y `hasContent`
   responde la otra pregunta: un `doc(seqVacia)` no rinde nada aunque no
   sea `empty`). No hay subtipado de tipos de página ni bloques con nombre:
   hay argumentos.
5. **El escape lo elige el constructor.** `text` escapa HTML, `url` filtra
   esquemas, `css` filtra valores CSS, `jsonScript` escapa para
   `<script type="application/json">`. El vocabulario de `folio/attrs`
   (`href`, `src`, `style`, …) fija el contexto en el nombre del atributo.
   La posición ya no es un hecho de compilación derivado de un archivo: es
   el constructor que escribiste (ver `docs/escaping.md` para lo que esto
   cede).
6. **Explícito sobre mágico.** Componentes = procs importados. Assets = una
   lista declarada, leída al arrancar. Errores = valores (`Result`).

## Por qué `varargs[Doc]`

La forma `el(tag, attrs, kids...)` pone el chequeo en el tipo del parámetro:
`kids: varargs[Doc]` significa que sólo un `Doc` (o algo que se convierte en
`Doc`) puede ser hijo. Lo que no compila, no rinde.

Evidencia en Nimony 0.6.5 (tests del compilador, `tests/nimony/calls/`):

- `tvarargs.nim`: un parámetro fijo antes de `varargs` y cero argumentos son
  legales.
- `tvarargs_openarray.nim`: una `seq`/`array` del tipo del elemento llena
  todo el slot `varargs` (así los loops pasan `kids` sin corchetes), un
  `varargs` se reenvía a un `openArray`, y `[]` llena el slot vacío.

`openArray[Attr]` inmediatamente antes de `varargs[Doc]` no estaba cubierto
por esos tests: quedó cubierto por la suite de folio (`test_escape`,
`test_views` ejercitan elementos sin hijos, hijos por `seq`, defaults y
referencias hacia adelante en cada corrida de CI). Las rutinas se pueden
usar antes de su declaración (`doc/language.md`, "Forward declarations"),
así que no hay orden de declaración: una página puede aparecer antes que el
layout que llama. Los tipos sí deben preceder a su uso.

Hay exactamente un `el`. Un segundo `el(tag, kids)` haría ambiguo
`el("br", [])`. Los helpers de `folio/elements` no son una segunda forma de
construir elementos: son `el` con el primer argumento ya escrito, y por eso
heredan el mismo chequeo y el mismo render. La única excepción es de firma:
los void no declaran `kids`, así que un hijo en un void es error de
compilación y no texto descartado en silencio.

## Modelo de datos

`Doc` es un **valor**, no un `ref`. Nimony prohíbe iterar una ubicación
alcanzada por un `ref` (un alias podría mutarla durante el loop), y renderizar
un árbol de refs obligaba a `uncheckedBorrow`. El valor también resuelve el
nil: `default(Doc)` es `dkEmpty`, así que no hay `nil Doc` en ningún lado;
`empty` es ese default con nombre y hace de identidad de `&` y de sentinel
de "slot sin rellenar".

El costo es copia de `seq`s al componer; para una página es ruido. Si algún
día importa, el camino es `ensureMove`/`sink`, no volver a refs.

## Layouts

Un layout es una vista normal con agujeros `Doc`:

```nim
proc marketing*(c: Chrome; hero: Doc = empty; body: Doc = empty): Doc
```

Llamarlo sin `hero` ni `body` rinde los defaults del propio layout; el layout
se puede renderizar solo y testear sin página. La firma de arriba es la del
ejemplo (`examples/site/site.nim`); la política de defaults vive adentro del
proc, con `isEmpty`.

## Límites conscientes

- **Sin HTML editable.** Todo es Nim: quien diseña no abre un archivo y ve la
  página. Es la pérdida más grande y es estructural, no falta de azúcar.
- **Sin control de whitespace.** La salida es una sola línea salvo que
  insertes `raw("\n")`. Al navegador no le importa; a `git diff dist/` sí.
  Un pretty-printer sobre el valor `Doc` es agregable sin tocar nada más.
- **El contexto de escape es disciplina humana.** `attr("href", v)` compila y
  escapa como texto. `ci/check_attrs.sh` es un grep, no un sistema de tipos.
- **Dos garantías viejas bajaron a convención:** nada de expresiones en un
  `<script>` JS (los datos van en `data-*` o JSON), y nada de tags dentro de
  valores de atributo (esto último ahora es imposible por construcción).
- **Paths de assets relativos al CWD** (`assetsOf("examples/site/assets",
  ...)`), porque se leen en runtime al arrancar. A cambio, editar el CSS no
  requiere recompilar: el hash y la URL cambian en la próxima corrida.
- **Más tokens por página.** Una página de 16 líneas de HTML son ~20 de Nim
  con más puntuación. A cambio: jump-to-definition, rename y un chequeo de
  tipos real sobre el markup.