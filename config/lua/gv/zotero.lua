-- Cite from Zotero (<leader>lC in .tex files, Alt+c in insert mode).
-- Picks items from your Zotero library (via the zotero-cite helper, which reads a copy of
-- ~/Zotero/zotero.sqlite), inserts \cite{key} at the cursor and appends the BibTeX entry
-- to the project's .bib file (the first *.bib next to this file or one folder up;
-- references.bib is created if there is none).
local M = {}

local function find_bib()
  local dir = vim.fn.expand("%:p:h")
  for _, d in ipairs({ dir, vim.fn.fnamemodify(dir, ":h") }) do
    local found = vim.fn.glob(d .. "/*.bib", false, true)
    if #found > 0 then return found[1] end
  end
  return dir .. "/references.bib"
end

function M.cite(insert_mode, at_pos)
  if vim.fn.executable("zotero-cite") == 0 then
    vim.notify("zotero-cite is not installed (GaussianTeX install.sh puts it in ~/.local/bin)", vim.log.levels.WARN)
    return
  end
  local out = vim.fn.system({ "zotero-cite", "list" })
  if vim.v.shell_error ~= 0 then
    vim.notify(vim.trim(out), vim.log.levels.WARN)
    return
  end
  local ok, list = pcall(vim.json.decode, out)
  if not ok or #list == 0 then
    vim.notify("No items in your Zotero library", vim.log.levels.INFO)
    return
  end
  local win, pos = vim.api.nvim_get_current_win(), at_pos or vim.api.nvim_win_get_cursor(0)
  vim.ui.select(list, {
    prompt = "Cite from Zotero",
    format_item = function(it) return it.label end,
  }, function(choice)
    if not choice then return end
    vim.api.nvim_set_current_win(win)
    vim.api.nvim_win_set_cursor(win, pos)
    local bib = find_bib()
    local msg = vim.fn.system({ "zotero-cite", "add", bib, choice.key })
    -- inside an existing \cite{...}? add the key to it; otherwise insert a new \cite{}
    local line = vim.api.nvim_get_current_line()
    local col = pos[2]
    local before = line:sub(1, col)
    local text
    if before:match("\\cite%a*%{[^}]*$") then
      text = (before:match("[{,]%s*$") and "" or ",") .. choice.key
    else
      text = "\\cite{" .. choice.key .. "}"
    end
    local at = insert_mode and col or math.min(col + 1, #line)
    local new = line:sub(1, at) .. text .. line:sub(at + 1)
    vim.api.nvim_set_current_line(new)
    if insert_mode and at + #text >= #new then
      vim.cmd("startinsert!")
    else
      vim.api.nvim_win_set_cursor(win, { pos[1], insert_mode and at + #text or at + #text - 1 })
      if insert_mode then vim.cmd("startinsert") end
    end
    vim.notify(vim.trim(msg), vim.log.levels.INFO)
  end)
end

return M
