# TODO

Work tracking for `kino_image`. Design documents live under [plans/](plans/).

## Open

* [ ] **Bring the cell up to date with Image 1.0** — check every catalogue entry against Image 1.0's options and ranges, and add operations that are missing.

## Done

* [x] **Preview at the image's own size** — the source ends with the bound variable, not `Image.Kino.show/2`; a leading Thumbnail on a file opens with `Image.thumbnail!/3`. 2026-12-11, unreleased.

* [x] **Exercise the client in a notebook** — run in Livebook 0.19.12; a variable source with no variable chosen now takes the first image variable in scope. 2026-12-11, v0.1.0.

* [x] **Depend on Image from hex** — `{:image, "~> 1.0"}`, and CI no longer clones `image`. 2026-12-09, v0.1.0.
