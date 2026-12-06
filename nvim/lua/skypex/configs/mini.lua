local utils = require("skypex.utils")

local icons = require("mini.icons")
icons.setup({})
icons.mock_nvim_web_devicons()

-- Better Around/Inside textobjects
--
-- Examples:
--  - va)  - Visually select Around )paren
--  - yinq - Yank Inside Next 'quote
--  - ci'  - Change Inside 'quote
require("mini.ai").setup({ n_lines = 500 })

-- Use mini.comment to support commenting in injected languages with tree-sitter
require("mini.comment").setup()

-- Auto pairs
require("mini.pairs").setup()

-- Splits and joins
require("mini.splitjoin").setup({
	mappings = {
		toggle = "<leader>wt",
	},
	detect = {
		brackets = {
			"%b()",
			"%b[]",
			"%b{}",
			"%b<>",
		},
		separator = ",",
		exclude_regions = {
			"%b()",
			"%b[]",
			"%b{}",
			"%b<>",
			'%b""',
			"%b''",
		},
	},
})

-- Surround
require("mini.surround").setup({
	custom_surroundings = {
		["{"] = { output = { left = "{ ", right = " }" } },
		["}"] = { output = { left = "{ ", right = " }" } },
		["["] = { output = { left = "[", right = "]" } },
		["]"] = { output = { left = "[", right = "]" } },
		["("] = { output = { left = "(", right = ")" } },
		[")"] = { output = { left = "(", right = ")" } },
		["<"] = { output = { left = "<", right = ">" } },
		[">"] = { output = { left = "<", right = ">" } },
	},
	mappings = {
		add = "s",
		delete = "ds",
		replace = "cs",
		find = "",
		find_left = "",
		highlight = "",
		update_n_lines = "",
	},
})

-- Pick
local pick = require("mini.pick")
local extra = require("mini.extra")

pick.setup({
	mappings = {
		move_down = "<c-j>",
		move_up = "<c-k>",
		quickfix = {
			char = "<c-q>",
			func = function()
				local keys = "<c-a><m-cr>"
				keys = vim.api.nvim_replace_termcodes(keys, true, false, true)
				vim.api.nvim_feedkeys(keys, "n", false)
			end,
		},
		choose_in_split = "",
		choose_in_tabpage = "",
		choose_in_vsplit = "",
	},

	window = {
		prompt_prefix = " ",
		-- see :help nvim_open_win()
		config = function()
			local height_factor = 0.4
			local width_factor = 0.6
			local vertical_alignment = 0.5
			local horizontal_alignment = 0.5

			local height = math.floor(height_factor * vim.o.lines)
			local width = math.floor(width_factor * vim.o.columns)

			return {
				anchor = "NW",
				height = height,
				width = width,
				row = math.floor(vertical_alignment * (vim.o.lines - height)),
				col = math.floor(horizontal_alignment * (vim.o.columns - width)),
			}
		end,
	},
})

local function default_show(opts)
	return function(buf, items, query)
		pick.default_show(buf, items, query, opts)
	end
end

local map = utils.map

map("n", "<leader>sf", function()
	pick.builtin.cli({
		command = {
			"fd",
			"--hidden",
			"--no-ignore",
			"--type=file",
			"--exclude=.git",
			"--exclude=.jj",
			"--exclude=.direnv",
			"--exclude=.devenv",
			"--exclude=.vscode",
			"--exclude=.idea",
			"--exclude=node_modules",
			"--exclude=/dist/**",
			"--exclude=*.meta",
			"--exclude=/target/**",
			"--exclude=/result/**",
			"--exclude=/vendor/**",
			"--exclude=.crypt/artifacts/telemetry/**",
			"--exclude=.gradle/**",
		},
	}, {
		source = {
			show = default_show({
				show_icons = true,
			}),
		},
	})
end, "search files")

map("n", "<leader>sg", function()
	pick.builtin.grep_live({
		tool = "rg",
		globs = {
			"*",
			"!.git",
			"!.jj",
			"!.direnv",
			"!.devenv",
			"!.vscode",
			"!.idea",
			"!node_modules",
			"!dist",
			"!*.meta",
			"!**/assets/**",
			"!**/locales/**",
			"!**/*.map",
			"!target/**",
			"!result/**",
			"!vendor/**",
			"!.crypt/artifacts/telemetry/**",
			"!.gradle/**",
		},
	})
end, "grep files")

map("n", "<leader>/", function()
	extra.pickers.buf_lines({ scope = "current" })
end, "search lines")

map("n", "<leader>sh", pick.builtin.help, "search help")
map("n", "<leader>sk", extra.pickers.keymaps, "search keymaps")
map("n", "<leader>sc", extra.pickers.colorschemes, "search colorschemes")
map("n", "<leader>sd", extra.pickers.diagnostic, "search diagnostics")
map("n", "<leader>sr", pick.builtin.resume, "resume search")
map("n", "<leader>sb", pick.builtin.buffers, "search buffers")

-- discourage use of gcc over gcl
map("n", "gcc", '<cmd>echo "use gcl to comment out a line"<cr>')
