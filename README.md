# Debloat my eMMC

An opinionated, topgrade-style debloating sweep for Debian Bookworm
phones (including PureOS Crimson). With no arguments, `debloat` purges
regenerable caches (Firefox ESR, GNOME Web, GNOME Maps, GNOME Software,
thumbnails, pip, masked Tracker miners, and DejaDup local metadata).
See
[`USAGE.md`](https://github.com/claui/debloat/blob/main/USAGE.md) for
modules, flags, and the `~/.config/debloat.json` config model.

## Installation

### Installing manually

Clone this repository to any directory you like.
Alternatively, build and install the Debian package.

### Building the Debian package

From the project root:

```shell
debuild -us -uc -b
```

## Usage

See [`USAGE.md`](https://github.com/claui/debloat/blob/main/USAGE.md) for details.

## Contributing to Debloat my eMMC

See [`CONTRIBUTING.md`](https://github.com/claui/debloat/blob/main/CONTRIBUTING.md).

## License

Copyright (c) 2026 Claudia Pellegrino

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
For a copy of the License, see [LICENSE](LICENSE).
