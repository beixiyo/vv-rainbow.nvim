local api = vim.api
local M = {}

---@class VVRainbowConfig
---@field groups string[] 嵌套层级循环使用的高亮组（从外到内）
---@field priority integer extmark 优先级
---@field queries table<string,string|false> 按 parser 语言选择查询，空串键为回退，false 禁用该语言
---@field condition false|fun(buf:integer):boolean buffer 准入策略；false 表示不附加过滤
---@class (partial) VVRainbowOpts: VVRainbowConfig

---@type VVRainbowConfig
local defaults = {
  ---@default ['VVRainbowYellow', 'VVRainbowViolet', 'VVRainbowBlue']
  groups = { 'VVRainbowYellow', 'VVRainbowViolet', 'VVRainbowBlue' },
  ---@default 115
  priority = 115,
  ---@default { [''] = 'rainbow-delimiters', lua = 'rainbow-blocks', tsx = 'rainbow-parens', javascript = 'rainbow-parens', html = false, htmldjango = false, xml = false, vue = false, svelte = false, astro = false, templ = false }
  queries = {
    [''] = 'rainbow-delimiters',
    lua = 'rainbow-blocks',
    tsx = 'rainbow-parens',
    javascript = 'rainbow-parens',
    html = false,
    htmldjango = false,
    xml = false,
    vue = false,
    svelte = false,
    astro = false,
    templ = false,
  },
  ---@default false
  condition = false,
}
local config = vim.deepcopy(defaults)
local ns = api.nvim_create_namespace('vv-rainbow')
local enabled = false

---启用按视口绘制，不启动解析器，也不修改用户 buffer
function M.enable()
  if enabled then return end
  require('vv-rainbow.provider').start(ns, config)
  enabled = true
  api.nvim__redraw({ valid = false })
end

---撤下 provider 并丢弃查询与块缓存；临时标记在重绘时消失
function M.disable()
  if not enabled then return end
  api.nvim_set_decoration_provider(ns, {})
  enabled = false
  api.nvim__redraw({ valid = false })
end

---切换彩虹括号的显示
function M.toggle()
  if enabled then M.disable() else M.enable() end
end

---读取当前配置快照
---@return VVRainbowConfig
function M.get_config() return vim.deepcopy(config) end

---配置并启用着色；可以安全地再次调用以应用新配置
---@param opts? VVRainbowOpts
function M.setup(opts)
  local next_config = vim.tbl_deep_extend('force', vim.deepcopy(defaults), opts or {})
  assert(vim.islist(next_config.groups) and #next_config.groups > 0, 'vv-rainbow: groups must be a nonempty list')
  for _, group in ipairs(next_config.groups) do
    assert(type(group) == 'string' and group ~= '', 'vv-rainbow: invalid highlight group')
  end
  vim.validate('priority', next_config.priority, 'number')
  assert(next_config.priority >= 0 and next_config.priority % 1 == 0, 'vv-rainbow: invalid priority')
  assert(next_config.condition == false or type(next_config.condition) == 'function', 'vv-rainbow: invalid condition')
  for _, name in pairs(next_config.queries) do
    assert(name == false or (type(name) == 'string' and name ~= ''), 'vv-rainbow: invalid query name')
  end

  M.disable()
  config = next_config
  require('vv-utils.hl').register('VVRainbowHighlights', {
    VVRainbowYellow = { fg = '#FFD700' }, VVRainbowViolet = { fg = '#DA70D6' }, VVRainbowBlue = { fg = '#179FFF' },
  })
  for _, action in ipairs({ 'Enable', 'Disable', 'Toggle' }) do
    api.nvim_create_user_command('VVRainbow' .. action, M[action:lower()], { desc = action .. ' viewport bracket colors' })
  end
  M.enable()
end

return M
