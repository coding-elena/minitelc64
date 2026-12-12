# MinitelC64

A native Videotex terminal for the Commodore 64, written in 6510 assembly using ca65. Browse Minitel services through a Hayes-compatible TCP modem and a SwiftLink-style 6551 ACIA.

## Features

- Native KERNAL text-mode phonebook and local help.
- 320×200 VIC-II hires display with 40×25 character cells and per-cell colors.
- G0 terminal font, contiguous/separated G1 mosaics and G2 accented glyphs.
- Reverse video, repeat, double-size text, flashing, concealment and scrolling.
- Downloadable G'1 graphics (DRCS) for Minitel 2 games, including OutRun.
- NMI-driven serial reception, RTS flow control and automatic DCD/DSR carrier detection.
- Top-right colored connection indicator; last page retained after remote disconnect.
- Single self-contained PRG; no Breadbin dependency or persistent configuration.

## Requirements and build

Install the [cc65 toolchain](https://cc65.github.io/) (ca65 and ld65), Python 3 and GNU Make (4.3 or newer). A C64 or VICE with a SwiftLink-compatible ACIA at `$DE00` and a compatible modem is required for online use.

```sh
make clean
make
```

Load `build/minitelc64.prg` and type `RUN`. Font assets are embedded in the PRG; Python is only needed at build time. All generated files (`main.o`, `font.bin`, `g2.bin` and `minitelc64.prg`) are placed in `build/`. The source asset `g0.bin` remains in the project root. `make clean` removes the entire `build/` directory. The repository ignores `/build/`, `/tests/`, `*.zip` and `*.log`; local test assets are not tracked by default.

## Connecting

The phonebook opens in text mode. Select a service or enter a custom `host:port` using option 5. Press Q to quit. Custom addresses are converted from PETSCII to ASCII, accept up to 63 characters, and cannot be submitted empty. Use INST/DEL to edit and RUN/STOP to cancel.

| Option | Service | Address |
|---|---|---|
| 1 | MiniPavi | `go.minipavi.fr:516` |
| 2 | PAVI 3617 | `pavi.3617.fr:3617` |
| 3 | RetroCampus | `bbs.retrocampus.com:1651` |
| 4 | GlassTTY / Telstar | `glasstty.com:6502` |
| 5 | Custom | User-supplied address |

Service availability may change. RetroCampus has been tested successfully. Telstar provides server-side Minitel conversion; native British Viewdata is not supported. Automatic Minitel detection using the connection notification has been verified on Telstar.

Serial defaults: `$DE00`, 9600 baud, 8N1, RTS flow control and automatic DCD/DSR detection. Before dialing, the terminal sends `AT`, `ATZ`, `ATE0`, `ATV1`, `ATQ0`, `AT&C1`, then `ATDT<host>:<port>`. It waits for modem responses and switches to hires after CONNECT. After HIRES initialization, it sends the Minitel connection notification (`13 53`) once for every successful connection, including custom addresses. No `AT&W` or disk configuration is used.

For emulation, [wifitcpser](https://github.com/coding-elena/wifitcpser) can provide a Hayes-compatible TCP modem through VICE IP232. Configure VICE's SwiftLink ACIA at `$DE00` to connect to the modem's IP232 listener, with matching serial settings.

## Keyboard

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

### GlassTTY / Telstar and TeeFax

Telstar automatically enables its CEPT 2 (Minitel) translation layer when it receives the connection notification (`13 53`). Navigate using digits, `*` and `#`; manual F7 activation is no longer required. Use CTRL+P (raw DLE `$10`) to return from a Telstar gateway service where supported.

TeeFax, accessible through the Telstar gateway, supports Fastext navigation using ordinary uppercase ASCII characters. On the C64, hold SHIFT while typing the corresponding letter.

| Fastext key | ASCII | Hex byte |
|---|---|---|
| Red | U | `$55` |
| Green | I | `$49` |
| Yellow | O | `$4F` |
| Blue | P | `$50` |

Send a single character without ESC, SEP or RETURN. Other documented TeeFax commands are `H` (hold subpage), `.` (advance subpage), `T` (toggle clock / Fastext labels) and `Y` (guide / index). See the [vd-view client help](https://viewdata.microwavepizza.co.uk/Home/Help).

Fastext navigation has been successfully tested by the user on TeeFax/MATRIX quiz page 205 using `U` (red). No additional keyboard implementation or Fastext link parser is required; the remote service resolves the page links. The other commands have not been individually verified.

Rendering remains limited: some Telstar-translated graphics contain incorrect character-set resets, and TeeFax gateway pages may use native British Viewdata/Teletext encoding rather than CEPT 2. Such pages can display incorrect mosaics, colors and alignment even when navigation works. Native British Viewdata decoding is not yet implemented.

## Connection status and help

The last cell of row 0 is reserved for a colored status indicator: green online, grey offline, red on RX overflow. The remaining cells are available to the service. Remote content underneath the indicator is not retained.

F8 switches to the native lowercase/uppercase text screen and displays the keyboard legend, server address, serial settings, raw DCD and DSR states (1 = asserted), selected carrier source (SRC), elapsed session time (MM:SS) and RX diagnostics (hexadecimal). Reception and rendering continue into the hidden bitmap. Press any key to restore the current page; the dismissal key is not sent to the server.

After remote disconnection, the last page remains visible and the timer stops. RUN/STOP returns to the phonebook. The selected hardware carrier signal is primary; a framed NO CARRIER response after F7 remains a fallback. After modem initialization and before ATDT, the terminal samples ACIA status, then samples again after CONNECT. It selects DCD ($20) if that bit changed from 1 to 0, otherwise DSR ($40) if that bit changed from 1 to 0. If neither changes, it defaults to DCD. The selection is fixed until the next successful dial. This accommodates the observed VICE C64 status transition $50 (idle) to $10 (connected) and back to $50 (disconnected). Real hardware compatibility remains to be tested.

## Implementation

| Address | Purpose |
|---|---|
| `$0400` | KERNAL text screen |
| `$4000` | HIRES color matrix |
| `$4400` | Background attribute shadow |
| `$4800` | Original color shadow |
| `$4C00` | Flash/conceal flags |
| `$6000` | HIRES bitmap |

The parser handles G0/G1/G2, cursor positioning, repeat, CAN, size and visibility attributes, and selected PRO2 scrolling commands. Scrolling moves rows 1–24 and their attribute buffers together; row 0 remains fixed. Flashing uses KERNAL jiffies and color changes, without raster interrupts.

`main.s` contains the terminal, `c64.cfg` the linker layout, and `genfont.py` generates G1 and G2 assets from the included G0 bitmap font.

## Font credits and references

- MinitelC64 uses independently designed 5×7 alphanumeric glyphs in 8×8 cells and custom connecting line glyphs. G1 mosaics are generated algorithmically; G2 accents are generated from G0.
- Some remaining punctuation is derived from [DejaVu Sans Mono](https://dejavu-fonts.github.io/), based on Bitstream Vera. The applicable copyright and permission notices are retained in `FONT-LICENSE.txt`; keep that file when redistributing the font assets or PRG.
- [OricTel](https://github.com/benedictemarty/orictel) is a technical reference for Videotex decoding and terminal font design. Its glyph tables were not copied into MinitelC64.
- [MiniPavi](https://www.minipavi.fr/) provides a useful live service for compatibility testing.

## Supported functionality

MinitelC64 v0.2.5 targets 40-column Videotex (STUM 1B) with a subset of Minitel 2 DRCS extensions.

| Feature | Support |
|---|---|
| G0 text and G1 mosaics | Standard text, colors, contiguous and separated mosaics |
| G2 supplementary characters | Common accented characters and symbols; partial repertoire; SS2 accepts `$19` and alternate `$16` |
| Display attributes | Reverse video, double size, flashing and concealment; partial semantics |
| Page operations | FF, RS, US, REP, CAN and scrolling; CAN has limitations |
| Zone attributes | Normal-size G0/G1 background and concealment propagation |
| CSI | Relative cursor movement (A/B/C/D); CSI 2 J page erase |
| Protocol commands | Selected PRO2 scrolling commands and status replies, cursor position request |
| Full-screen masking | Supported using the local reveal state |
| G'1 DRCS | Download, designation, sequential definitions and cached rendering |
| Serial connection | SwiftLink-style ACIA, 9600 baud, 8N1, RTS and automatic DCD/DSR |

### Minitel 2 games

OutRun, available through MiniPavi's MiniJeux service, has been visually verified in gameplay at the displayed 9600 baud setting. The car, road, scenery and score display render correctly, without the stray C characters seen before DRCS support. Pac-Man and Solitaire have also been visually verified by the user. Invaders has also been visually verified by the user; additional DRCS requirements have not yet been audited.

The DRCS decoder supports the definition format observed in the OutRun trace: `ESC ) SP C` / `ESC ) c` designation, `US #` definition sequences, 14 six-bit groups per glyph and sequential character downloads. Original 8×10 glyphs are converted to 8×8 using rows 0, 1, 3, 4, 5, 6, 8 and 9. The 768-byte glyph cache survives page clears and is reset on a new connection. Rendering uses the existing direct HIRES renderer.

## Limitations

- Not a complete STUM 1B or STUM 2 implementation.
- DRCS supports only the implemented G'1 definition format; downloadable G'0, other definition formats and retroactive redraw after glyph redefinition are unsupported.
- Vertical DRCS conversion loses two pixel rows per glyph.
- Normal-size G0/G1 zone propagation uses explicit delimiters, including erased cells. Scaled-cell ownership, CAN propagation and full serial attribute semantics remain incomplete.
- CAN, double-size ownership, G0 underline and reverse-video flashing are incomplete.
- CSI absolute positioning, partial erase (0 J / 1 J), insertion and deletion are not implemented. CSI 2 J clears rows 1–24 without moving the cursor.
- Terminal identification, remote keyboard modes and extended PRO commands are incomplete or missing.
- Full-screen masking shares the local reveal state; flashing uses 60 KERNAL jiffies per phase without independent PAL/NTSC calibration.
- Visible cursor and blinking are not implemented. Logical cursor positioning is supported.
- The local connection indicator reserves the last cell of row 0; underlying remote content is not retained.
- Serial settings are fixed; no persistent phonebook or configuration, 80-column mode, ISO 6429 terminal mode or British Viewdata support.
- Sustained 9600 baud reception, RTS flow control and game input responsiveness have passed user testing. Physical hardware compatibility remains unverified.

## TODO / Roadmap

### v0.2.5 — Validation and remaining compatibility work

22 of 35 checklist items complete, based on user-reported validation and existing implementation status. Automated replay and physical hardware validation remain pending.

#### Build and performance

- [x] Clean ca65/ld65 build
- [x] Branch range validation
- [x] Linker map and memory validation
- [x] Sustained 9600 baud reception
- [x] RTS flow control
- [x] Game input responsiveness

#### Games and DRCS

- [x] G'1 DRCS subset for OutRun
- [x] OutRun visual verification
- [x] Pac-Man visual verification
- [x] Solitaire visual verification
- [x] Invaders visual verification
- [ ] Identify additional DRCS requirements

#### Regression infrastructure

- [x] MiniPavi regression tests
- [x] RetroCampus regression tests
- [x] Poker and Blackjack regression tests
- [ ] Create Python protocol replay server
- [ ] Create sanitized binary protocol fixtures
- [ ] Capture reference screenshots

#### Serial attributes

- [x] Background zone inheritance implemented
- [x] Delimiter propagation implemented
- [x] Relaxed G0 background implemented
- [x] CAN semantics implemented
- [ ] CAN regression tests
- [ ] Independent concealment propagation
- [ ] G0 underline support

#### Terminal protocol

- [x] FF and CSI 2 J implemented
- [x] US absolute positioning implemented
- [x] Cursor position enquiry implemented
- [x] Row 0 context lifecycle implemented
- [ ] Row 0 context regression tests
- [ ] Complete partial CSI erase
- [ ] Complete CSI absolute positioning
- [ ] Audit terminal identification
- [ ] Audit keyboard modes
- [ ] Verify flashing accuracy

### Later renderer development

- [ ] Logical screen buffer and dirty-row rendering.
- [ ] Complete zone delimiters, G0 underline and double-size ownership.
- [ ] Logical scrolling and CSI insertion/deletion.
- [ ] Downloadable G'0 and redraw on DRCS redefinition.
- [ ] Complete G2 repertoire, non-destructive status overlay, configurable ACIA and extended PRO commands.

### Future

- [ ] Visible cursor and blinking.
- [ ] British Viewdata, 80-column mode and ISO 6429 terminal mode.
- [ ] Optional persistent phonebook and configuration.

## Technical specifications

- [STUM 1B](https://jbellue.github.io/stum1b/) — standard Videotex terminal behavior.
- [STUM 2](https://wiki.labomedia.org/images/a/ad/STUM2.pdf) — Minitel 2 extensions, including DRCS.


### Page clearing

FF and CSI 2 J share a direct page erase routine that preserves row 0 and DRCS. FF resets drawing attributes and homes the cursor; CSI 2 J preserves cursor and active attributes. CSI operations are ignored in row 0. Full initialization remains separate. VIC-II display is disabled during page erase.

### CAN attribute-aware erasure

CAN (`$18`) now draws spaces using the active G0/G1 (including selected DRCS), colors, inverse, flashing, concealment and size. The cursor is restored and wrapping/scrolling is suppressed. Cell zone metadata is updated, while pending zone attributes are preserved and propagation outside the erased range is suppressed. Double-width rendering is clipped at the right edge; double-height rendering is confined to the addressed row (full double-size ownership remains incomplete). The local status indicator in row 0 is reserved. CSI erasure is unchanged.

## Changes in v0.2.1

- Ignore double-height/double-size commands on rows 0 and 1; guard rendering at the top boundary.
- Initialize erased and scrolled-in cells as black G1 zone delimiters.
- Resolve ordinary G0 text background and concealment from the preceding cell; retain pending attributes until a delimiter.
- Recompute normal-size zone suffixes after G0/G1 writes, stopping at the next delimiter.
- Clear stale pending background when a G1 background command takes effect.
- Add assembly comments explaining zone metadata and size restrictions.

Regression targets: MiniPavi BATAILLE NAVALE, Poker and Blackjack, plus existing DRCS games. Source changes are not runtime validated.

## Changes in v0.2.2

- Default relaxed G0 background rendering: an explicitly pending background is used for printable text before a space validates the serial attribute. This compatibility extension targets the upper card numbers in Poker and Blackjack.
- The override is applied to the rendered color before inverse and size rendering; the logical zone background, delimiter metadata and pending state remain unchanged. CAN and G1 are excluded. Subsequent logical zone propagation can replace an overridden cell color; full logical cell ownership remains a TODO.
- Strict latent-background handling can be selected at assembly time with `make clean && make ASFLAGS="-D RELAXED_G0_BG=0"`. The default build uses `RELAXED_G0_BG=1`. This switch does not imply full STUM 1B compliance of the rest of the renderer.
- No extra RAM or runtime configuration is required. Existing page clearing, carrier handling and DRCS decoding are unchanged.

Validation at release: source review only. Subsequent user testing on v0.2.3 passed Poker and Blackjack regressions; automated trace replay remains pending.

## License

Original MinitelC64 source code, build scripts and documentation are licensed under the [MIT License](LICENSE). Third-party font material in `g0.bin` and derived glyphs in generated `g2.bin` and the compiled PRG remain subject to the applicable notices in [FONT-LICENSE.txt](FONT-LICENSE.txt). When redistributing the project or compiled PRG, include both license files.

## Changes in v0.2.3

- Explicit US positioning to rows 1–24 and RS invalidate the saved row 0 context. Repositioning within row 0 preserves the original context; LF restores it and FF discards it as before. VT and CSI handling are unchanged.
- Existing cursor position enquiry (ESC `$61`) verified by source inspection: replies with `$1F`, `$40 + row`, `$41 + col` (internal column 0–39). For example, row 5, column 10 (one-based) replies `1F 45 4A`.
- Serial attribute propagation, underline, mosaic geometry, modem and page clearing are unchanged.

## Changes in v0.2.4

- Add GlassTTY / Telstar to the phonebook as option 4; custom addresses move to option 5.
- Send SEP `$13 $53` once after successful CONNECT and HIRES initialization for all services, including custom addresses. F7 remains Connexion/Fin (`13 49`).
- Telstar automatic activation verified by the user; regression testing of the connection notification on other services remains pending.

## Changes in v0.2.5

- Support CTRL+P (raw DLE `$10`) for all services, including custom addresses.
- Remove the experimental label from RetroCampus following successful user testing.
- Keep the F8 help page unchanged.
- Document verified Telstar passive Minitel detection.
- Document TeeFax Fastext keyboard commands and user-verified red-key navigation; native British Viewdata rendering remains unsupported.
