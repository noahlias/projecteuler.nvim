set runtimepath^=/Users/alias/.local/share/nvim/lazy/plenary.nvim

lua << EOF
local plugin_root = vim.fn.expand("~/.local/share/nvim/lazy/projecteuler.nvim")
vim.opt.runtimepath:prepend(plugin_root)
package.path = table.concat({
  plugin_root .. "/lua/?.lua",
  plugin_root .. "/lua/?/init.lua",
  package.path,
}, ";")
EOF
