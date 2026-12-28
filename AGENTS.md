# orbit-shell — Rules

## Absolute perfection in all aspects

This is the top rule and it overrides convenience, speed, and "good enough".

- Every UI state must be pixel-verified, never eyeballed. Use the Quickshell screenshot harness and measure the rendered pixels against the layout geometry.
- Verify every state: compact idle, compact paused, compact playing, expanded idle, expanded paused, expanded playing, OSD, and every panel affected by the change.
- Check horizontal and vertical symmetry, centering, equal optical margins and padding, spacing above and below indicators (including the workspace glyph), alignment between sibling rows, and that no dead or reserved space remains.
- Fix any asymmetry found, then recapture and re-measure until both sides match at native resolution. Do not ship "close enough"; a 1px optical imbalance is a bug.
- After changes: reload, confirm the log has no new errors or binding loops, mirror live files into `~/orbit-shell`, commit, and push.
