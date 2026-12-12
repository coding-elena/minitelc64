# MinitelC64

**Rediscover the world of Minitel on your Commodore 64.**

MinitelC64 brings the colourful world of Videotex to the C64. Explore online magazines, browse interactive services, discover retro communities and play games on Minitel servers that are still alive today — all from a native 6510 assembly terminal.

No original Minitel terminal or telephone line is needed: a compatible TCP modem connects your C64 to modern Internet-hosted services.

Current version: **0.2.5** · MIT licensed

## Features

- Colourful 40×25 Videotex display using the VIC-II 320×200 HIRES bitmap.
- G0 text, G1 mosaic graphics and G2 accented characters.
- Double-size text, flashing, reverse video and concealed text.
- Downloadable Minitel 2 graphics (DRCS), including support for several playable games.
- Built-in phonebook and custom server addresses.
- 9600 baud serial reception with RTS flow control and automatic carrier detection.
- Local help and connection diagnostics, with the last page preserved after disconnection.
- A single self-contained PRG, with no Breadbin dependency.

## Getting started

### What you need

- A Commodore 64 or the [VICE emulator](https://vice-emu.sourceforge.io/).
- A SwiftLink-compatible 6551 ACIA at `$DE00`.
- A Hayes-compatible TCP modem, configured for 9600 baud, 8N1 and RTS flow control.

VICE is the tested environment; compatibility with physical serial hardware still needs verification.

### Connecting with VICE

[wifitcpser](https://github.com/coding-elena/wifitcpser) provides a convenient software modem for VICE. For example, start it with:

```sh
python3 wifitcpser.py -v 25232 -s 9600 --ssid free
```

Configure VICE's SwiftLink ACIA at `$DE00` to use the IP232 connection to `127.0.0.1:25232` with matching serial settings. See the wifitcpser documentation for modem setup.

Load `minitelc64.prg` and type `RUN`. Choose a service from the phonebook and the terminal takes care of dialing and switching to the graphical display.

## Explore the network

| Option | Service | Address |
|---|---|---|
| 1 | MiniPavi | `go.minipavi.fr:516` |
| 2 | PAVI 3617 | `pavi.3617.fr:3617` |
| 3 | RetroCampus | `bbs.retrocampus.com:1651` |
| 4 | GlassTTY / Telstar | `glasstty.com:6502` |
| 5 | Custom | User-supplied address |

Try MiniPavi for interactive services and games, PAVI 3617 for another entry into the Minitel network, RetroCampus for retro online services, or GlassTTY for a taste of British Viewdata through Telstar's Minitel compatibility layer.

Choose option 5 to enter any `host:port` address (up to 63 characters). Use INST/DEL to edit, RETURN to connect and RUN/STOP to cancel. Press Q in the phonebook to quit.

Service availability may change.

### Play Minitel games

Visit MiniPavi and explore MiniJeux. OutRun, Pac-Man, Solitaire and Invaders have been visually tested with MinitelC64. Downloadable graphics let these games display custom artwork beyond the standard mosaic character set. Poker and Blackjack have also passed user regression testing.

### Explore Telstar and TeeFax

Telstar automatically recognises MinitelC64 and enables its Minitel-compatible output. Use digits, `*` and `#` to navigate; no manual activation is needed. Press CTRL+P to return from a gateway service that supports DLE.

TeeFax offers Teletext pages and interactive quizzes. Its coloured Fastext buttons can be accessed using uppercase letters:

| Fastext | C64 key | ASCII |
|---|---|---|
| Red | SHIFT+U | `$55` |
| Green | SHIFT+I | `$49` |
| Yellow | SHIFT+O | `$4F` |
| Blue | SHIFT+P | `$50` |

Red-key navigation has been tested on MATRIX quiz page 205. Other documented TeeFax commands include `H` (hold subpage), `.` (next subpage), `T` (clock / Fastext labels) and `Y` (guide / index). See [vd-view help](https://viewdata.microwavepizza.co.uk/Home/Help).

Native British Viewdata is not yet supported, so some gateway pages may have broken graphics, colours or alignment even when navigation works. Some Telstar-converted pages also exhibit mosaic corruption.

## Keyboard controls


| C64 key | Minitel function | Hex bytes |
|---|---|---|
| RETURN | ENVOI (submit) | 13 41 |
| F1 | SOMMAIRE (menu) | 13 46 |
| F2 / UP | RETOUR (previous) | 13 42 |
| F3 | GUIDE (help) | 13 44 |
| F4 / DOWN | SUITE (next) | 13 48 |
| F5 | REPETITION | 13 43 |
| F6 | ANNULATION | 13 45 |
| F7 | CONNEXION/FIN | 13 49 |
| INST/DEL | CORRECTION | 13 47 |
| F8 (SHIFT+F7) | Local help/status | Local |
| CTRL+P | DLE (return from Telstar gateway) | 10 |
| CTRL+R | Reveal/hide concealed text | Local |
| RUN/STOP | Local disconnect / return to phonebook | Local |

Ordinary input is converted from PETSCII to ASCII; unshifted letters are lowercase and shifted letters uppercase. Remote echo is used. CTRL+P sends a single raw DLE byte (`$10`) on all services, without a SEP prefix.

## Help and connection status

Press F8 for the keyboard reference, server address, elapsed session time and serial diagnostics. Incoming pages continue to render in the background. Press any key to return to the page.

The small indicator in the top-right corner is green when connected, grey when offline and red on receive overflow. When a remote service disconnects, the last page remains visible. Press RUN/STOP to return to the phonebook.

## Build from source

Install the [cc65 toolchain](https://cc65.github.io/), Python 3 and GNU Make 4.3 or newer.

```sh
make clean
make
```

The resulting program is `build/minitelc64.prg`. Fonts are embedded at build time; Python is not needed to run the terminal.

For developers, the default relaxed G0 background behaviour can be disabled with `make clean && make ASFLAGS="-D RELAXED_G0_BG=0"`.

## Project status

MinitelC64 is under active development and targets 40-column Minitel Videotex (CEPT 2), with a subset of Minitel 2 DRCS extensions. It is not a complete Minitel emulator.

Current limitations include incomplete serial attributes and double-size handling, partial CSI and PRO support, no visible cursor, fixed serial settings and no persistent phonebook. Native British Viewdata and 80-column modes are future possibilities.

- [Technical notes](TECHNICAL.md) — protocol support, renderer, carrier detection and limitations.
- [Development roadmap](ROADMAP.md) — completed tests and planned improvements.
- [Changelog](CHANGELOG.md) — release history.

## Credits and references


- MinitelC64 uses independently designed 5×7 alphanumeric glyphs in 8×8 cells and custom connecting line glyphs. G1 mosaics are generated algorithmically; G2 accents are generated from G0.
- Some remaining punctuation is derived from [DejaVu Sans Mono](https://dejavu-fonts.github.io/), based on Bitstream Vera. The applicable copyright and permission notices are retained in `FONT-LICENSE.txt`; keep that file when redistributing the font assets or PRG.
- [OricTel](https://github.com/benedictemarty/orictel) is a technical reference for Videotex decoding and terminal font design. Its glyph tables were not copied into MinitelC64.
- [MiniPavi](https://www.minipavi.fr/) provides a useful live service for compatibility testing.


- [STUM 1B](https://jbellue.github.io/stum1b/) — Videotex terminal specification.
- [STUM 2](https://wiki.labomedia.org/images/a/ad/STUM2.pdf) — Minitel 2 extensions.

## License


Original MinitelC64 source code, build scripts and documentation are licensed under the [MIT License](LICENSE). Third-party font material in `g0.bin` and derived glyphs in generated `g2.bin` and the compiled PRG remain subject to the applicable notices in [FONT-LICENSE.txt](FONT-LICENSE.txt). When redistributing the project or compiled PRG, include both license files.


## Join the adventure

Have a favourite Minitel service, a real C64 serial setup or a page that does not render correctly? Compatibility reports, screenshots and protocol traces are welcome. There is still plenty to discover on the other side of the modem.
