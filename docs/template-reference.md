# folio — referencia de plantilla

## Interpolación

```
{{ v.title }}
{{ fmt(v.price) }}
{{ v.content }}        # si es un Doc, se inserta; si es string, se escapa
{{ raw(json) }}        # confesión explícita: no escapa
```

`{{ }}` acepta `string`, `Doc` y escalares (`int`, `float`, `bool`, `char`).
Cualquier otro tipo no compila: no hay `$` implícito.

## Control

```
{% if v.a %}...{% elif v.b %}...{% else %}...{% end if %}
{% for f in v.features %}...{% end for %}
{% let total = v.a + v.b %}
```

El cierre nombra lo que cierra (`end if`, `end for`, `end slot`, `end block`).
`{% end %}` a secas también vale y cierra el bloque más interno.

Una línea que contiene sólo un `{% %}` (o un `{# #}`) no deja su indentación
ni su salto en la salida.

## Herencia

```
{% extends marketing %}   # un símbolo importado, no un path
{% block here %}          # rellena un slot del padre
{% slot there %}          # declara un agujero para sus hijos
```

- `{% extends %}` sólo en el nivel superior, y el archivo sólo puede contener
  `{% block %}`.
- Un archivo sin `extends` declara agujeros con `{% slot %}`; se convierten en
  parámetros `Doc = folio.empty`.
- `{% block %}` sin `extends` no existe: usá `{% slot %}`.

## Componentes

Un tag cuya primera letra es mayúscula es un componente: un proc importado
cuyo nombre es el tag con la primera letra en minúscula.

```html
<Feature title="{{ f.title }}" body="{{ f.body }}" />
<Card>…hijos…</Card>
```

Desugars a:

```nim
feature(Feature(title: f.title, body: f.body))
card(Card(...), content = <hijos>)
```

Reglas de atributos:

- sin `{{ }}` y sin valor: `true` (`{% block %}` no; `disabled` sí)
- un solo `{{ expr }}`: pasa la expresión tal cual, con su tipo
- texto y expresiones mezclados: un `string`, con `folio.part(...)`

El constructor lo chequea el compilador: un campo que no existe es error.

## HTML

Tags anidados y cerrados. Los void (`br`, `img`, `meta`, …) no se cierran.
`<script>` y `<style>` son texto crudo: adentro no hay tags.

## Comentarios

```
{# esto no llega al HTML #}
```