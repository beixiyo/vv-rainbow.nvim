# vv-rainbow.nvim

Viewport-only, nesting-aware delimiter colors for Neovim 0.12+. [中文](README.zh-CN.md)

Requires [`vv-utils.nvim`](https://github.com/beixiyo/vv-utils.nvim), an installed parser, and **active native Tree-sitter highlighting** for the buffer.

```lua
require('vv-rainbow').setup({
  -- Override defaults if you also want rainbow colors on HTML or JSX tags:
  queries = {
    html = 'rainbow-delimiters',
    tsx = 'rainbow-delimiters',
  },
})
```

| Option | Default | Behavior |
| --- | --- | --- |
| `groups` | `{ 'VVRainbowYellow', 'VVRainbowViolet', 'VVRainbowBlue' }` | Nonempty list of highlight groups cycling by nesting depth. Can be overridden by your colorscheme or pointed to existing `RainbowDelimiter*` groups. |
| `priority` | `115` | Ephemeral extmark priority. |
| `queries` | See defaults below | Maps parser language names to `queries/<lang>/<name>.scm` filenames. `false` disables that language only, not injected languages such as `<script>` / `<style>`. |
| `condition` | `false` | Optional `function(buf) -> boolean` checked before redraw; keep it cheap and avoid IO. |

Default `queries`:
- `[''] = 'rainbow-delimiters'` — fallback for all other languages
- `lua = 'rainbow-blocks'` — also color `if/function ... end` blocks
- `tsx` / `javascript = 'rainbow-parens'` — brackets and generics only; skip JSX tags
- `html` / `htmldjango` / `xml` / `vue` / `svelte` / `astro` / `templ = false` — skip HTML-family tags

`setup(opts?)`, `get_config()`, `enable()`, `disable()`, `toggle()`; Ex commands `:VVRainbowEnable`, `:VVRainbowDisable`, `:VVRainbowToggle`. Re-running `setup` replaces the configuration and starts a fresh provider.

## Comparison with `rainbow-delimiters.nvim`

This plugin bundles the upstream 80-language `queries/` set with an independent rendering engine: an `nvim_set_decoration_provider` that queries 32-line blocks intersecting the current redraw, emits ephemeral extmarks only, and reuses the syntax trees already held by native Tree-sitter highlighting.

### Advantages

- **Smooth on large files and transient buffers**: Never walks the full buffer, keeps no persistent per-delimiter extmarks, and does not subscribe to `CursorMoved`. Cost scales with the visible viewport rather than file size—especially noticeable when scrolling large files or switching diff/preview scratch buffers.
- **No duplicate parsers or per-buffer hooks**: Reuses trees from `vim.treesitter.highlighter.active` (including parsed injected languages). Regions without a valid tree or matching query are skipped until the next redraw.
- **Accurate depth anywhere in the file**: Range queries include enclosing containers, so jumping deep into a file or viewing different depths in split windows stays accurate without falling back to cursor-local highlighting.
- **Minimal lifecycle**: Each live tree keeps a bounded block cache invalidated on tree or text revisions; `disable()` unregisters the provider and releases all state.

### Trade-offs (when upstream is a better fit)

- **Stricter requirements**: Needs Neovim 0.12+ and `vv-utils.nvim`
- **Requires active native Tree-sitter highlighting**: Does not start parsers on its own. File size, base syntax highlighting, and LSP policies belong to your editor configuration.
- **Smaller feature surface**: No `global` / `local` strategy switching, `blacklist` / `whitelist`, or per-buffer `toggle(bufnr)`—only global enable/disable plus `condition(buf)`.
- **Different default highlight group names**: Uses `VVRainbowYellow` / `VVRainbowViolet` / `VVRainbowBlue` by default instead of theme-provided `RainbowDelimiter*` groups (pass them via `groups` if desired).

## Tests

Run isolated tests with `sh tests/run.sh` (requires an existing TSX parser and runtime queries; see `tests/env.sh`).

## License & Credits

- The independent viewport renderer and Lua code in this repository are licensed under the [MIT License](LICENSE).
- `queries/` redistributes the 80-language Tree-sitter query set from [HiPhish/rainbow-delimiters.nvim](https://github.com/HiPhish/rainbow-delimiters.nvim/tree/aab6caaffd79b8def22ec4320a5344f7c42f58d2/queries) (revision `aab6caaffd79b8def22ec4320a5344f7c42f58d2`, by Alejandro “HiPhish” Sanchez and contributors) under the upstream [Apache License 2.0](queries/LICENSE). The two `rainbow-parens.scm` symlinks under `javascript` and `typescript` are stored as identical regular files for portability; no upstream Lua code or startup scripts are included.
