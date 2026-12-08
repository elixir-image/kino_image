# KinoImage

[Livebook](https://livebook.dev) smart cells for the [Image](https://hexdocs.pm/image) library. The **Image: transform** cell composes an image pipeline from a form, previews the result, and writes the equivalent Elixir into the notebook, so converting it to a plain Elixir cell leaves working code behind.

## Features

* **Image: transform** — pick a source image, from a file or a variable already bound to an image, add operations and adjust their parameters with a live preview.

* **Readable source** — the cell's source is an ordinary `Image` pipeline ending in `Image.Kino.show/2`.

* **A catalogue in Elixir** — the operations offered, and each parameter's type, range and default, are described in `KinoImage.Operations`; the JavaScript client renders whatever it is handed.

## Supported Elixir and OTP versions

KinoImage supports **Elixir 1.17** and later on **OTP 26** and later.

On OTP 26, also add the [json_polyfill](https://hex.pm/packages/json_polyfill) package, `{:json_polyfill, "~> 0.2 or ~> 1.0"}`, as Image requires there. OTP 27 and later need no extra dependency.

## Installation

Add `:kino_image` to a notebook's setup cell:

```elixir
Mix.install([
  {:kino_image, "~> 0.1"}
])
```

The cells are registered when the application starts. Choose **+ Smart** in a notebook and pick **Image: transform**.

## Quick start

With an image bound to a variable:

```elixir
image = Image.open!("photo.jpg")
```

add an **Image: transform** cell, choose `image` as the source and add a **Thumbnail** and a **Blur**. The cell's source becomes:

```elixir
transformed =
  image |> Image.thumbnail!(400, crop: :none, fit: :contain) |> Image.blur!(sigma: 1.5)

Image.Kino.show(transformed)
```

Every parameter is written out, defaults included, so the generated call says exactly what it does.

## Documentation

* **[KinoImage](https://hexdocs.pm/kino_image/KinoImage.html)** — what the package registers and its application start order.

* **[KinoImage.TransformCell](https://hexdocs.pm/kino_image/KinoImage.TransformCell.html)** — the transform cell.

* **[KinoImage.Operations](https://hexdocs.pm/kino_image/KinoImage.Operations.html)** — the operation catalogue.

The full documentation is on [HexDocs](https://hexdocs.pm/kino_image).

## License

KinoImage is released under the Apache 2.0 license; see [LICENSE.md](https://github.com/elixir-image/kino_image/blob/v0.1.0/LICENSE.md).
