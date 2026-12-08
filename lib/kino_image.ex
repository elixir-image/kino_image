defmodule KinoImage do
  @moduledoc """
  Livebook smart cells for the [Image](https://hexdocs.pm/image)
  library.

  Adding `:kino_image` to a notebook's dependencies registers its smart
  cells when the application starts; there is nothing to call.

  * `KinoImage.TransformCell` — the **Image: transform** cell. Pick a
    source image, add operations, adjust their parameters and preview
    the result. The cell writes the equivalent `Image` pipeline into
    the notebook, so converting it to a plain Elixir cell leaves
    working source behind.

  To render an image in a notebook without a smart cell, use
  `Image.Kino.show/2` from `image` itself.

  ### Application start order

  The `:kino_image` application registers the cells with
  `Kino.SmartCell.register/1` when it starts, so `:kino` must be
  started first. It is a dependency of this application, so OTP starts
  it first; nothing needs configuring. The application starts no
  processes of its own.

  """
end
