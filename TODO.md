# TODO

Work tracking for `kino_image`. Design documents live under [plans/](plans/).

## Open

* [ ] **Exercise the client in a notebook** — `lib/assets/main.js` has never run in Livebook; add the cell to a notebook, try every operation and parameter type, and fix what breaks. Design in [plans/transform-cell.md](plans/transform-cell.md).

* [ ] **Bring the cell up to date with Image 1.0** — check every catalogue entry against Image 1.0's options and ranges, and add operations that are missing.

## Blocked

* [ ] **Depend on Image from hex** — replace the `path: "../image"` dependency with `{:image, "~> 1.0"}` and drop the CI step that clones `image`. Blocked on image 1.0 being published.
