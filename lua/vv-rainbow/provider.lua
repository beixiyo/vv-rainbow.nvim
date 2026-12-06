local api = vim.api
local collect = require('vv-rainbow.viewport').collect
local M = {}

-- 邻近滚动共用一块；即使遍历整本书也只保留每棵活树最近命中的有限槽位
local BLOCK_LINES, CACHE_SLOTS = 32, 8

local function before(ar, ac, br, bc)
  return ar < br or (ar == br and ac < bc)
end

---注册本次 enable 独占的查询、视口缓存及绘制回调。注销 provider 即可释放全部状态
function M.start(ns, config)
  local queries = {}
  local cache = setmetatable({}, { __mode = 'k' })
  local views = {}

  local function query_for(lang)
    if queries[lang] == nil then
      local name = config.queries[lang]
      if name == nil then name = config.queries[''] end
      local ok, query = true, nil
      if name then ok, query = pcall(vim.treesitter.query.get, lang, name) end
      queries[lang] = ok and query or false
      if not ok then
        vim.schedule(function()
          vim.notify(('vv-rainbow: invalid %s query for %s: %s'):format(name, lang, query), vim.log.levels.WARN)
        end)
      end
    end
    return queries[lang]
  end

  local function visible_trees(lt, first, last, out)
    local query = query_for(lt:lang())
    if query and lt:is_valid(true, { first, last }) then
      for _, tree in pairs(lt:trees()) do
        local low, _, high = tree:root():range()
        if low < last and high >= first then
          out[#out + 1] = { tree = tree, query = query, first = low, last = high + 1 }
        end
      end
    end
    for _, child in pairs(lt:children()) do visible_trees(child, first, last, out) end
  end

  local function block_marks(entry, view, block)
    local slots = cache[entry.tree]
    if not slots or slots.tick ~= view.tick then
      slots = { tick = view.tick }
      cache[entry.tree] = slots
    end
    local slot = block % CACHE_SLOTS
    local page = slots[slot]
    if not page or page.block ~= block then
      page = { block = block, marks = collect(entry.tree, entry.query, view.buf,
        block * BLOCK_LINES, math.min((block + 1) * BLOCK_LINES, view.lines)) }
      slots[slot] = page
    end
    return page.marks
  end

  api.nvim_set_decoration_provider(ns, {
    on_start = function() views = {} end,
    on_win = function(_, win, buf, first, bot)
      local active = vim.treesitter.highlighter.active[buf]
      if not active or (config.condition and not config.condition(buf)) then return false end
      local lines = api.nvim_buf_line_count(buf)
      local trees = {}
      visible_trees(active.tree, first, math.min(lines, bot + 1), trees)
      if #trees == 0 then return false end
      views[win] = { buf = buf, tick = api.nvim_buf_get_changedtick(buf), lines = lines, trees = trees }
    end,
    on_range = function(_, win, buf, sr, sc, er, ec)
      local view = views[win]
      if not view or view.buf ~= buf then return end
      local last = math.min(view.lines, er + (ec > 0 and 1 or 0))
      for _, entry in ipairs(view.trees) do
        local start, stop = math.max(sr, entry.first), math.min(last, entry.last)
        if start < stop then
          for block = math.floor(start / BLOCK_LINES), math.floor((stop - 1) / BLOCK_LINES) do
            for _, mark in ipairs(block_marks(entry, view, block)) do
              local r, c, e, k = mark[1], mark[2], mark[3], mark[4]
              -- 多行 delimiter 既可能跨重绘边界，也可能跨缓存块，只发射交集
              if before(r, c, sr, sc) then r, c = sr, sc end
              if before(er, ec, e, k) then e, k = er, ec end
              if r < block * BLOCK_LINES then r, c = block * BLOCK_LINES, 0 end
              if e >= (block + 1) * BLOCK_LINES then e, k = (block + 1) * BLOCK_LINES, 0 end
              if before(r, c, e, k) then
                api.nvim_buf_set_extmark(buf, ns, r, c, {
                  end_row = e, end_col = k, ephemeral = true, priority = config.priority,
                  hl_group = config.groups[(mark[5] - 1) % #config.groups + 1],
                })
              end
            end
          end
        end
      end
    end,
    on_end = function() views = {} end,
  })
end

return M
