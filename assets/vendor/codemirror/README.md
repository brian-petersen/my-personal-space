# Vendored CodeMirror 5

These files come from [CodeMirror 5.65.16](https://codemirror.net/5/) (MIT
licensed, see `LICENSE`). They are vendored instead of installed through npm
because this project builds assets with esbuild and has no Node/npm step.

Only the pieces needed by the musings editor are included:

- `lib/` — editor core and base styles
- `mode/xml/`, `mode/markdown/`, `mode/meta.js` — markdown highlighting
- `keymap/vim.js` — vim keybindings
- `addon/edit/continuelist.js`, `addon/selection/active-line.js` — list
  continuation and cursor line highlighting
- `addon/dialog/`, `addon/search/`, `addon/edit/matchbrackets.js` — vim
  dependencies (ex commands, search, bracket matching)
- `theme/neo.css` — light editor theme

When upgrading CodeMirror, download the matching files from
`https://cdn.jsdelivr.net/npm/codemirror@<version>/<path>` and keep the license
file in sync.
