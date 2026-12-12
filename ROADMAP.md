# Development roadmap


### v0.2.1 — Zone propagation and size restrictions

- Correct double-height and double-size handling on rows 0 and 1.
- Initialize erased and scrolled-in cells as black G1 delimiters.
- Implement inherited G0 attributes and recompute zone suffixes after writes.

### v0.2.2 — G0 background compatibility

- Introduce relaxed G0 background rendering for Poker and Blackjack card numbers.
- Retain strict latent-background handling as a build-time option (`RELAXED_G0_BG=0`).

### v0.2.3 — Status row and cursor enquiry

- Correct saved row 0 context invalidation on US and RS.
- Verify existing ESC `$61` cursor position enquiry by source inspection.
- Poker and Blackjack regressions passed in subsequent user testing.

### v0.2.4 — Telstar and connection initialization

- Add GlassTTY / Telstar to the phonebook.
- Send SEP `$13 $53` after CONNECT and HIRES initialization for all services.
- Telstar automatic activation verified by the user; other connection-notification regressions remain pending.

### v0.2.5 — Keyboard, service compatibility and validation

- Support CTRL+P (raw DLE `$10`) for all services.
- Remove the RetroCampus experimental label following successful user testing.
- Document verified Telstar passive Minitel detection and TeeFax Fastext navigation; native British Viewdata rendering remains unsupported.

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

