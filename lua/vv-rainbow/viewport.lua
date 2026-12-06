-- 输入是已经解析的不可变语法树；本模块不启动 parser，也不写 buffer
local M = {}

---仅计算与 [first, last) 行相交的括号。范围查询也会返回包住视口的外层 @container，
---因此从深处开始绘制不需要从第 1 行重放；辅助 predicate capture 不参与嵌套
---@param tree TSTree
---@param query vim.treesitter.Query
---@param buf integer
---@param first integer
---@param last integer
---@return table[] marks { start_row, start_col, end_row, end_col, depth }
function M.collect(tree, query, buf, first, last)
  local containers = {}
  for _, match in query:iter_matches(tree:root(), buf, first, last) do
    local container, delimiters
    for id, nodes in pairs(match) do
      local name = query.captures[id]
      if name == 'container' then container = nodes[1] end
      if name == 'delimiter' then delimiters = nodes end
    end
    if container and delimiters then
      local _, _, left, _, _, right = container:range(true)
      containers[#containers + 1] = { left, right, delimiters }
    end
  end

  -- 同一起点时外层先入栈；同一范围的不同 match 共享深度
  table.sort(containers, function(a, b)
    return a[1] < b[1] or (a[1] == b[1] and a[2] > b[2])
  end)
  local ends, marks = {}, {}
  local prev_left, prev_right
  for _, item in ipairs(containers) do
    if item[1] ~= prev_left or item[2] ~= prev_right then
      while #ends > 0 and ends[#ends] <= item[1] do ends[#ends] = nil end
      ends[#ends + 1] = item[2]
      prev_left, prev_right = item[1], item[2]
    end
    for _, node in ipairs(item[3]) do
      local sr, sc, er, ec = node:range()
      if sr < last and (er > first or (er == first and ec > 0))
          and (er > sr or ec > sc) then
        marks[#marks + 1] = { sr, sc, er, ec, #ends }
      end
    end
  end
  return marks
end

return M
