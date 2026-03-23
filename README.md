# Projecteuler.nvim

A small Project Euler plugin for Neovim.

It gives me a problem picker, a side-by-side problem view, and a stats page
based on the Project Euler progress screen.


![picker](assets/picker.png)

![stats](assets/stats.png)


## Note

This plugin is inspired by
[`mmisono/ProjectEuler.vim`](https://github.com/mmisono/ProjectEuler.vim).

It is not a port of that plugin. The old Vimscript project was the starting
idea. This one is a separate local Lua plugin built around my own Neovim setup.

## What It Does

- Browse the Project Euler archive with `fzf-lua`
- Open a problem in a right-hand split
- Cache archive and problem pages locally
- Read solved and unsolved state from the authenticated progress page
- Show a compact stats view, including a simple progress heatmap

## Requirements

- Neovim with `lazy.nvim`
- `curl`
- `fzf-lua` for the main picker

Without a Project Euler account and cookie, the plugin still opens public
problems, but solved and unsolved progress will not be available.

## Quick Install

Install it with `lazy.nvim` like a normal plugin:

```lua
{
  "noahlias/projecteuler.nvim",
  dependencies = { "ibhagwan/fzf-lua" },
  cmd = {
    "ProjectEuler",
    "ProjectEulerProblem",
    "ProjectEulerRefresh",
    "ProjectEulerStats",
    "ProjectEulerOpenBrowser",
    "ProjectEulerCookie",
    "ProjectEulerCookieFromClipboard",
    "ProjectEulerCookieClear",
  },
  keys = {
    { "<leader>pe", function() require("projecteuler").open_picker() end, desc = "Project Euler" },
    { "<leader>ps", function() require("projecteuler").open_stats() end, desc = "Project Euler Stats" },
  },
  opts = {
    picker = "fzf-lua",
  },
  config = function(_, opts)
    require("projecteuler").setup(type(opts) == "table" and opts or {})
  end,
}
```


## Options Example

The plugin only has a small config surface. Here is a practical example:

```lua
{
  "noahlias/projecteuler.nvim",
  dependencies = { "ibhagwan/fzf-lua" },
  opts = {
    picker = "fzf-lua",
    archive_ttl = 60 * 60 * 24,
    problem_ttl = 60 * 60 * 24 * 30,
    progress_ttl = 60 * 10,
    cache_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "projecteuler.nvim"),
    progress_url = "https://projecteuler.net/progress",
    problem_url = function(id)
      return ("https://projecteuler.net/problem=%d"):format(id)
    end,
    browser_cmd = nil,
  },
}
```

If you want a custom browser command:

```lua
opts = {
  browser_cmd = "open %URL%",
}
```

## Commands

- `:ProjectEuler`
- `:ProjectEulerProblem {id}`
- `:ProjectEulerRefresh`
- `:ProjectEulerStats`
- `:ProjectEulerOpenBrowser [id]`
- `:ProjectEulerCookie`
- `:ProjectEulerCookieFromClipboard`
- `:ProjectEulerCookieClear`

## Keymaps

- `<leader>pe` opens the picker
- `<leader>ps` opens the stats view

Inside a problem buffer:

- `go` opens the current problem in the browser
- `gr` refreshes the current problem
- `q` closes the split

## Cookie Setup

1. Sign in to Project Euler in your browser.
2. Copy the raw cookie string for `projecteuler.net`, or copy the full
   `Cookie:` header value.
3. Run `:ProjectEulerCookie` and paste it. If the cookie is already in the `+`
   register, use `:ProjectEulerCookieFromClipboard`.
4. Open `:ProjectEulerStats` to confirm that solved and unsolved state is being
   read correctly.

The saved session is stored at
`stdpath("data")/projecteuler.nvim/session.json`.

## Note About Sign In

This plugin does not log in with username and password.

Project Euler uses a CAPTCHA on the sign-in page, so the plugin expects a cookie
copied from a browser session that is already signed in.

## Tests

Tests live in this plugin directory under `tests/`.

```sh
nvim --headless -u ~/.local/share/nvim/lazy/projecteuler.nvim/tests/minimal_init.vim \
  -c "PlenaryBustedDirectory ~/.local/share/nvim/lazy/projecteuler.nvim/tests/plenary/projecteuler { minimal_init = '~/.local/share/nvim/lazy/projecteuler.nvim/tests/minimal_init.vim', sequential = true }" \
  -c qa
```

## License

[MIT](./LICENSE)
