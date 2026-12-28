# orbit-shell — Rules

## Absolute perfection in all aspects

This is the top rule and it overrides convenience, speed, and "good enough".

- Every UI state must be pixel-verified, never eyeballed. Use the Quickshell screenshot harness and measure the rendered pixels against the layout geometry.
- Verify every state: compact idle, compact paused, compact playing, expanded idle, expanded paused, expanded playing, OSD, and every panel affected by the change.
- Check horizontal and vertical symmetry, centering, equal optical margins and padding, spacing above and below indicators (including the workspace glyph), alignment between sibling rows, and that no dead or reserved space remains.
- Fix any asymmetry found, then recapture and re-measure until both sides match at native resolution. Do not ship "close enough"; a 1px optical imbalance is a bug.
- After changes: reload, confirm the log has no new errors or binding loops, mirror live files into `~/orbit-shell`, commit, and push.

## Pixel-verified layout

- Centered anchors are not proof of optical centering. Measure the final rendered ink bounds: font bearings, border thickness, ring insets, and shadows can shift the visible center.
- Optical balance wins over box symmetry. Gaps and padding around each element (including the workspace indicator) must look equal in pixels, not just match layout integers.

## Full state matrix

- Every change is verified across compact idle, compact paused, compact playing, expanded idle, expanded paused, expanded playing, OSD, and affected panels.
- Compact paused must mirror compact idle exactly: no progress bar, no seek hit area, no reserved height or width.
- State transitions must settle cleanly: no clipping, no bottom slivers, no flicker, no leftover hover/OSD mask.

## Single source of geometry

- Pill widths, heights, radii, margins, offsets, caps, and timings live in one shared definition or are derived from shared properties; do not copy literals across branches where they can drift.
- When fixing one branch, check every twin branch that shares the same layout.

## Interaction boundaries

- Hover/click `Region` masks must match the visible pill bounds for every state; moving between compact, hover-expanded, OSD, and open panels must never trap or drop the pointer.
- The OSD stays integrated inside the dynamic island pill. Never reintroduce a standalone `Osd` module or let OSD fire over an open panel.

## Theme integrity

- Never hardcode accent colors in UI. New surfaces use the existing accent-derived tokens so presets and custom hex update everything together.
- Verify accent propagation across the full chain: island, kitty, fastfetch, logo, SDDM, and Hyprland border.

## Debugging discipline

- Never fix by guesswork. Reproduce the issue visibly first and capture raw evidence: screenshots, pixel measurements, fixture state, and log output.
- Turn the symptom into exact numbers before editing: the offending bounds, gaps, centers, colors, timings, or error lines. Locate the source of those numbers in the code and fix the cause, not the appearance.
- Change one variable at a time. Capture before and after under identical conditions, with the same fixture, cursor position, accent, and settle delay.
- After every fix, re-run the same capture and measurements to confirm the symptom is gone, then run the sibling states to confirm nothing else moved.
- Inspect the reload log for new errors, binding loops, or warnings after every change. A silent visual fix with a broken log is not fixed.
- Keep the evidence until the ticket is done. Never claim a state is correct without the capture or measurement that proves it.
- If a fix does not land, stop and re-diagnose from the raw evidence. No stacked patches.
