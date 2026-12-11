# Changelog

## [v0.1.1] — 2026-12-11

### Changed

* The cell's source ends with the variable it binds instead of `Image.Kino.show/2`, so the result is shown at its own size rather than scaled to 200 pixels high.

* A file source whose first operation is **Thumbnail** is opened by `Image.thumbnail!/3`, so libvips shrinks the image as it loads it.

## [v0.1.0] — 2026-12-11

### Highlights

* **Image: transform** — the Livebook smart cell that was `Image.SmartCell.Transform` in Image 0.74 and 0.75, now `KinoImage.TransformCell`. It composes an `Image` pipeline from a form and writes it into the notebook. Requires Image 1.0.

See the [README](https://hexdocs.pm/kino_image/readme.html) for usage.
