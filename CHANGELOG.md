# Changelog

## Changes in v0.2.5

- Support CTRL+P (raw DLE `$10`) for all services, including custom addresses.
- Remove the experimental label from RetroCampus following successful user testing.
- Document verified Telstar passive Minitel detection.
- Document TeeFax Fastext keyboard commands and user-verified red-key navigation; native British Viewdata rendering remains unsupported.

## Changes in v0.2.4

- Add GlassTTY / Telstar to the phonebook as option 4; custom addresses move to option 5.
- Send SEP `$13 $53` once after successful CONNECT and HIRES initialization for all services, including custom addresses. F7 remains Connexion/Fin (`13 49`).
- Telstar automatic activation verified by the user; regression testing of the connection notification on other services remains pending.

## Changes in v0.2.3

- Explicit US positioning to rows 1–24 and RS invalidate the saved row 0 context. Repositioning within row 0 preserves the original context; LF restores it and FF discards it as before. VT and CSI handling are unchanged.
- Existing cursor position enquiry (ESC `$61`) verified by source inspection: replies with `$1F`, `$40 + row`, `$41 + col` (internal column 0–39). For example, row 5, column 10 (one-based) replies `1F 45 4A`.
- Serial attribute propagation, underline, mosaic geometry, modem and page clearing are unchanged.

## Changes in v0.2.2

- Default relaxed G0 background rendering: an explicitly pending background is used for printable text before a space validates the serial attribute. This compatibility extension targets the upper card numbers in Poker and Blackjack.
- The override is applied to the rendered color before inverse and size rendering; the logical zone background, delimiter metadata and pending state remain unchanged. CAN and G1 are excluded. Subsequent logical zone propagation can replace an overridden cell color; full logical cell ownership remains a TODO.
- Strict latent-background handling can be selected at assembly time with `make clean && make ASFLAGS="-D RELAXED_G0_BG=0"`. The default build uses `RELAXED_G0_BG=1`. This switch does not imply full STUM 1B compliance of the rest of the renderer.
- No extra RAM or runtime configuration is required. Existing page clearing, carrier handling and DRCS decoding are unchanged.

Validation at release: source review only. Subsequent user testing on v0.2.3 passed Poker and Blackjack regressions; automated trace replay remains pending.

## Changes in v0.2.1

- Ignore double-height/double-size commands on rows 0 and 1; guard rendering at the top boundary.
- Initialize erased and scrolled-in cells as black G1 zone delimiters.
- Resolve ordinary G0 text background and concealment from the preceding cell; retain pending attributes until a delimiter.
- Recompute normal-size zone suffixes after G0/G1 writes, stopping at the next delimiter.
- Clear stale pending background when a G1 background command takes effect.
- Add assembly comments explaining zone metadata and size restrictions.

Regression targets: MiniPavi BATAILLE NAVALE, Poker and Blackjack, plus existing DRCS games. Source changes are not runtime validated.

## Changes in v0.2.0

- Add downloadable G'1 DRCS graphics for Minitel 2 games, with a 768-byte glyph cache and 8×10 to 8×8 conversion.
- Visually verify OutRun, Pac-Man and Solitaire.
- Automatically select DCD or DSR for carrier detection, resolving remote disconnection under the tested VICE IP232 configuration.
- Improve F8 diagnostics and display elapsed connection time in MM:SS.
- Optimize FF and CSI 2 J page clearing while preserving row 0 and DRCS definitions.
- Accept both `$16` and `$19` as SS2 selectors.
- Make CAN erasure respect active drawing attributes while preserving the cursor; full double-size ownership remains incomplete.

## Changes in v0.1.2-dev

- Extend STUM 1B handling with NUL filtering, G0 DEL, SI/SO resets and SS2 filtering.
- Preserve row 0 during page clearing and maintain its drawing context.
- Add basic CSI relative cursor movement, cursor position replies, masking and scrolling status replies.
- Introduce limited G0 background and concealment propagation and protect pending attributes during CAN.

Development snapshot; compilation and runtime validation were pending at this stage.

## Changes in v0.1.1

- Reset drawing attributes on RS (home), fixing RetroCampus Televideo character-set handling.
- Share attribute reset logic with FF and US while preserving local reveal mode across remote clears.
- Fix custom address length handling and ASCII transmission after ATDT.
- Disable VIC-II display during HIRES clearing, without blanking the F8 text screen during hidden bitmap updates.

MiniPavi rendering, keyboard navigation and remote disconnection had been confirmed on earlier revisions.

## Changes in v0.1.0

- Initial development prototype: standalone native 6510 assembly terminal with KERNAL phonebook, Hayes modem dialing and 320×200 HIRES rendering.
- Add SwiftLink-style 6551 support at `$DE00`, fixed 9600 baud 8N1, NMI reception and RTS flow control.
- Implement basic G0/G1 rendering, colors, cursor positioning, repetition and page clearing.
- Subsequent v0.1.0 development revisions add Minitel function-key mappings, G2 accents, double-size text, flashing, concealment, scrolling, custom font improvements and F8 connection diagnostics.
- Improve carrier-loss handling and retain the last page after remote disconnection.

The initial prototype was unassembled and untested; later revisions progressively improved compatibility.
