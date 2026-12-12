# Technical notes

## Architecture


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

## Protocol support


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

## Carrier detection

After remote disconnection, the last page remains visible and the timer stops. RUN/STOP returns to the phonebook. The selected hardware carrier signal is primary; a framed NO CARRIER response after F7 remains a fallback. After modem initialization and before ATDT, the terminal samples ACIA status, then samples again after CONNECT. It selects DCD ($20) if that bit changed from 1 to 0, otherwise DSR ($40) if that bit changed from 1 to 0. If neither changes, it defaults to DCD. The selection is fixed until the next successful dial. This accommodates the observed VICE C64 status transition $50 (idle) to $10 (connected) and back to $50 (disconnected). Real hardware compatibility remains to be tested.

## Page clearing and CAN


FF and CSI 2 J share a direct page erase routine that preserves row 0 and DRCS. FF resets drawing attributes and homes the cursor; CSI 2 J preserves cursor and active attributes. CSI operations are ignored in row 0. Full initialization remains separate. VIC-II display is disabled during page erase.

### CAN attribute-aware erasure

CAN (`$18`) now draws spaces using the active G0/G1 (including selected DRCS), colors, inverse, flashing, concealment and size. The cursor is restored and wrapping/scrolling is suppressed. Cell zone metadata is updated, while pending zone attributes are preserved and propagation outside the erased range is suppressed. Double-width rendering is clipped at the right edge; double-height rendering is confined to the addressed row (full double-size ownership remains incomplete). The local status indicator in row 0 is reserved. CSI erasure is unchanged.

## DRCS

The DRCS decoder supports the definition format observed in the OutRun trace: `ESC ) SP C` / `ESC ) c` designation, `US #` definition sequences, 14 six-bit groups per glyph and sequential character downloads. Original 8×10 glyphs are converted to 8×8 using rows 0, 1, 3, 4, 5, 6, 8 and 9. The 768-byte glyph cache survives page clears and is reset on a new connection. Rendering uses the existing direct HIRES renderer.

## References

- [STUM 1B](https://jbellue.github.io/stum1b/)
- [STUM 2](https://wiki.labomedia.org/images/a/ad/STUM2.pdf)
