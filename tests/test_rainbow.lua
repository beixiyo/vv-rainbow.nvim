local H = dofile(vim.env.VV_TEST_REPO .. '/tests/helpers.lua')
local T, child = H.new_set()

T['同 buffer 两窗从不同深度开始显示；编辑、关闭与重开后屏幕颜色跟随实际树'] = function()
  child.lua_func(function()
    local api = vim.api
    vim.o.termguicolors = true
    vim.o.scrolloff = 0
    local text = { 'local a = {' }
    for i = 1, 120 do text[#text + 1] = '  {1},' end
    text[#text + 1] = '}'
    api.nvim_buf_set_lines(0, 0, -1, false, text)
    local buf = api.nvim_get_current_buf()
    vim.treesitter.start(buf, 'lua')
    local parser = assert(vim.treesitter.get_parser(buf, 'lua'))
    parser:parse(true)
    local function attr(win, line, col)
      local pos = vim.fn.screenpos(win, line, col)
      assert(pos.row > 0, '待测字符必须可见')
      return vim.fn.screenattr(pos.row, pos.col)
    end
    local first = api.nvim_get_current_win()
    vim.cmd('belowright vsplit')
    local deep = api.nvim_get_current_win()
    api.nvim_win_set_cursor(deep, { 100, 0 })
    vim.cmd('normal! zt')
    vim.cmd('redraw!')
    local plain = attr(deep, 100, 3)
    local rainbow = require('vv-rainbow')
    rainbow.setup()
    vim.cmd('redraw!')
    local inner = attr(deep, 100, 3)
    assert(inner ~= plain, '视口中间的括号应覆盖基础语法色')
    assert(inner == attr(first, 2, 3) and inner ~= attr(first, 1, 11), '跨视口深度一致且区分内外层')
    assert(inner == attr(deep, 100, 5), '开闭括号同色')
    api.nvim_buf_set_lines(buf, 0, 1, false, { 'local a = {{' })
    api.nvim_buf_set_lines(buf, -2, -1, false, { '}}' })
    parser:parse(true)
    vim.cmd('redraw!')
    local changed = attr(deep, 100, 3)
    assert(changed ~= inner and changed == attr(first, 2, 3), '上方编辑必须使两个窗口的旧深度失效')
    rainbow.disable(); rainbow.disable()
    vim.cmd('redraw!')
    assert(attr(deep, 100, 3) == plain, '禁用后应当恢复基础语法色')
    rainbow.enable(); rainbow.enable()
    vim.cmd('redraw!')
    assert(attr(deep, 100, 3) == changed, '重启后颜色不变')
    assert(#api.nvim_buf_get_extmarks(buf, api.nvim_get_namespaces()['vv-rainbow'], 0, -1, {}) == 0,
      '不能把已绘制行的标记永久留在 buffer')
  end)
end

T['TSX 的跨行类型参数参与嵌套，但标签、比较号、字符串不参与'] = function()
  child.lua_func(function()
    local lines = { 'const a = <div>{fn<Map<', '  string, Foo<number>', '>>(x < 3, "(hi)")}</div>' }
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    local parser = assert(vim.treesitter.get_parser(0, 'tsx'))
    local tree = assert(parser:parse()[1])
    local q = assert(vim.treesitter.query.get('tsx', 'rainbow-parens'))
    local collect = require('vv-rainbow.viewport').collect
    local function depths(first, last)
      local out = {}
      for _, m in ipairs(collect(tree, q, 0, first, last)) do out[m[1] .. ':' .. m[2]] = m[5] end
      return out
    end
    local mid = depths(1, 2)
    assert(mid['1:13'] == 3 and mid['1:20'] == 3, '单行视口也要计入 Map 和 fn 两层外部泛型')
    local all = depths(0, 3)
    assert(not all['0:10'] and not all['2:5'] and not all['2:11'], '标签、比较、字符串中的标点不得着色')
    assert(all['1:13'] == mid['1:13'] and all['2:0'] == 2 and all['2:1'] == 1, '跨行闭括号深度正确')
  end)
end

T['宿主没有括号规则也会绘制已解析的注入语言'] = function()
  child.lua_func(function()
    local api = vim.api
    vim.o.termguicolors = true
    api.nvim_buf_set_lines(0, 0, -1, false, { '```lua', 'return {{1}}', '```' })
    vim.treesitter.start(0, 'markdown')
    local parser = assert(vim.treesitter.get_parser(0, 'markdown'))
    parser:parse(true)
    assert(parser:children().lua, '必须真实注入 Lua')
    vim.cmd('redraw!')
    local pos = vim.fn.screenpos(0, 2, 8)
    local function outer() return vim.fn.screenattr(pos.row, pos.col) end
    local before = outer()
    require('vv-rainbow').setup({ queries = { markdown = false } })
    vim.cmd('redraw!')
    assert(outer() ~= before and outer() ~= vim.fn.screenattr(pos.row, pos.col + 1), '嵌套的注入语言括号应区分着色')
  end)
end

return T
