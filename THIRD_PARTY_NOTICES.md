# Third-party notices

## Project Trellis package database

[`boards/c256-v0/selected-package-pins.csv`](boards/c256-v0/selected-package-pins.csv)
is a 50-row snapshot derived from the `LFE5U-85F` `CABGA381` I/O database in
the Project Trellis 1.4 source release (archive SHA-256
`46fe9d98676953e0cccf1d6332755d217a0861e420f1a12dabfda74d81ccc147`).
Project Trellis designates its database files to the public domain under
CC0-1.0:

<https://github.com/YosysHQ/prjtrellis/blob/1.4/database/COPYING>

The C256 signal-to-ball assignment in `boards/c256-v0/board.toml` is original
to this repository. Project Trellis supplies package facts, not the board
architecture or its domain partition.

## Historical ULX3S physical constraints

Commit `b311ea3` contained `constraints/ulx3s_v20_c256.lpf`, which derived
package sites and board pin identities from
`emard/ulx3s/doc/constraints/ulx3s_v20.lpf` at commit
`6a92cec6b177191c5b0f80e260013a1f8ec147dd`:

<https://github.com/emard/ulx3s/blob/6a92cec6b177191c5b0f80e260013a1f8ec147dd/doc/constraints/ulx3s_v20.lpf>

That superseded artifact selected and renamed the sites needed by the C256
50-bit interface and added project-specific lane grouping, pull/drive policy,
clock constraint, and audit. It is absent from the current tree, which uses an
independent custom-board assignment. The upstream ULX3S license notice remains
here because the derived file remains reachable in Git history.

> Copyright (c) 2016-2018 EMARD
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this hardware, software, and associated documentation files (the
> "Product"), to deal in the Product without restriction, including without
> limitation the rights to use, copy, modify, merge, publish, distribute,
> sublicense, and/or sell copies of the Product, and to permit persons to whom
> the Product is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in
> all copies or substantial portions of the Product.
>
> The logotypes "EMARD", "RADIONA" and "FER" shall remain unmodified, visible,
> and in the original location, shape and size on the top PCB silkscreen layer.
>
> THE PRODUCT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE PRODUCT OR THE USE OR OTHER DEALINGS IN THE
> PRODUCT.

The logo condition concerns upstream PCB artwork. C256 incorporates no ULX3S
logo or PCB artwork.
