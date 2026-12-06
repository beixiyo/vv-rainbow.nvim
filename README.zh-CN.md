# vv-rainbow.nvim

按视口绘制的嵌套括号着色插件。需要 Neovim 0.12+、[vv-utils.nvim](https://github.com/beixiyo/vv-utils.nvim) 和已启用的原生 Tree-sitter 高亮。[English](README.md)

```lua
require('vv-rainbow').setup({
  -- 如需开启 HTML 或 JSX 标签彩虹色，可按 parser 语言名覆盖默认规则：
  queries = {
    html = 'rainbow-delimiters',
    tsx = 'rainbow-delimiters',
  },
})
```

- `groups`：按嵌套深度循环的高亮组列表，默认 `VVRainbowYellow` / `VVRainbowViolet` / `VVRainbowBlue`，主题可直接覆盖，也可指回主题自带的 `RainbowDelimiter*`
- `priority`：临时 extmark 优先级，默认 `115`
- `queries`：按 **parser 语言名**指定 `queries/<语言>/<名字>.scm` 文件名；设为 `false` 仅关闭该语言本身，不影响 `<script>` / `<style>` 等注入语言。默认规则：
  - `[''] = 'rainbow-delimiters'`：其余语言通用回退
  - `lua = 'rainbow-blocks'`：同时给 `if/function ... end` 等代码块上色
  - `tsx` / `javascript = 'rainbow-parens'`：只着色括号与泛型，排除 JSX 标签
  - `html` / `htmldjango` / `xml` / `vue` / `svelte` / `astro` / `templ = false`：排除 HTML 家族标签
- `condition`：默认 `false`；也可传 `function(buf) -> boolean` 在重绘前过滤 buffer（避免 IO 或耗时计算）

`setup(opts?)` 启用插件；`get_config()` 返回配置副本。`enable()` / `disable()` / `toggle()` 对应 `:VVRainbowEnable` / `:VVRainbowDisable` / `:VVRainbowToggle`

## 与 `rainbow-delimiters.nvim` 的区别与取舍

本插件只复用上游 80 种语言的 `queries/` 规则，渲染引擎独立实现：通过 `nvim_set_decoration_provider` 对当前重绘范围按 32 行分块查树，只发出本帧的临时 extmark（`ephemeral = true`），并直接复用原生 Tree-sitter 高亮已持有的语法树

### 优势

- **大文件与高频切换更流畅**：不遍历整份文件，不在 buffer 上维护全量持久 extmark，也不监听 `CursorMoved`。大文件滚动、diff / 预览窗口频繁新建 scratch buffer 时，开销只取决于当前可见区域
- **不额外启动 parser**：复用 `vim.treesitter.highlighter.active` 中的现有语法树，不安装每 buffer 的 parser 回调；解析中或无有效语法树时自动跳过，待原生高亮下一次重绘时补上
- **无需在性能与全局层级之间二选一**：范围查询会把包住当前块的祖先容器一并计入深度，滚动到文件深处或分屏查看不同位置时层级依然准确，不必为了性能退回「仅高亮光标所在子树」
- **状态简单**：每棵树仅保留有限槽位的块缓存，文本或语法树变更即失效；`disable()` 注销 provider 即可完全释放

### 取舍与局限（适合继续用原仓库的场景）

- **环境要求更高**：需要 Neovim 0.12+ 与 `vv-utils.nvim`
- **强依赖原生 Tree-sitter 高亮**：不会自行启动 parser；若某 buffer 未开启原生 Tree-sitter 高亮，不会着色。大文件是否开启基础高亮由上层配置决定
- **功能面更克制**：不提供 `global` / `local` 策略切换、`blacklist` / `whitelist` 或按单个 buffer 独立 `toggle(bufnr)`，仅提供全局开关与 `condition(buf)` 过滤
- **高亮组名不默认复用主题预设**：默认使用 `VVRainbowYellow` / `VVRainbowViolet` / `VVRainbowBlue`；若想沿用主题为上游预配的颜色，需手动在 `groups` 中指定

## 测试

`sh tests/run.sh` 运行隔离测试，外部 parser 和查询依赖见 `tests/env.sh`

## 许可与致谢

- 本仓库的 Lua 代码采用 [MIT License](LICENSE)
- `queries/` 目录包含 80 种语言的 Tree-sitter 查询规则，取自 [HiPhish/rainbow-delimiters.nvim](https://github.com/HiPhish/rainbow-delimiters.nvim/tree/aab6caaffd79b8def22ec4320a5344f7c42f58d2/queries)（rev `aab6caaffd79b8def22ec4320a5344f7c42f58d2`，作者 Alejandro “HiPhish” Sanchez 及贡献者），沿用原 [Apache License 2.0](queries/LICENSE)（其中 `javascript` 与 `typescript` 下的 `rainbow-parens.scm` 软链接为跨平台兼容性展开为内容相同的普通文件；不包含上游 Lua 代码）
