# The editor (DOT-14), with its real add-ons. Read by cases.sh.
# shellcheck shell=bash

editor() { set_up; real_add_ons nvim; mkdir ~/work; cd ~/work || exit; git config --global safe.directory '*'; }
# Runs one of the scripts in editor/ inside the editor, in a window, and gives what it wrote
in_the_editor() { rm -f /tmp/out; driver new-session -d -s "e$RANDOM" -x 120 -y 36 env "PATH=$PATH" "FILES=${FILES:-}" "WAIT=${WAIT:-2000}" nvim -n -c "luafile /tests/editor/$1.lua" "${@:2}" || die "no window"; until_true '[ -s /tmp/out ]'; sleep 0.2; cat /tmp/out; }
one_of_each() { echo 'print(1)' > a.lua; echo 'fn main() {}' > a.rs; echo 'let x: number = 1' > a.ts; echo 'a: 1' > a.yaml; echo '{"a": 1}' > a.json; echo 'a = 1' > a.toml; echo '# Hi' > a.md; echo 'echo hi' > a.sh; echo 'x = 1' > a.py; echo text > a.txt; echo 'class A {}' > a.cs; echo 'package main' > a.go; git init -q .; : > .git/COMMIT_EDITMSG; }
case_editor_opens_ready_to_type() { # DOT-14.2 and 3: the cursor is in the file, and no file of any kind raises an error
    editor; one_of_each; most_programs rust-analyzer typescript-language-server bash-language-server yaml-language-server vscode-json-language-server roslyn-language-server; export PATH=/most; FILES="$PWD/.git/COMMIT_EDITMSG $(echo "$PWD"/a.*)"; out=$(in_the_editor open "$PWD/a.txt"); [ "$(grep -c 'cursor=1:1' <<< "$out")" = 13 ] || die "the cursor is elsewhere: $out"; says "$out" 'messages: none'; [[ $out =~ 'a.rs cursor=1:1 ft=rust colours=true' ]] || die "no colours: $out"
    says "$out" 'Rust has only colours here. For more help: sudo pacman -S rust-analyzer'; says_not "$out" 'error:'; says_not "$(in_the_editor open a.txt)" 'has only colours here'
    out=$(nvim --headless +qa 2>&1); [ -z "$out" ] || die "it says: $out"
}
case_editor_keys() { # the owner's own, each with a description, and none that has to wait for a longer one
    editor; echo 'x = 1' > a.lua; says "$(in_the_editor keys "$PWD/a.lua")" ' keys, 0 to look at'; says "$(cat /tmp/out)" 'without a description: 0'
}
case_editor_of_this_machine() { # the two local files, early and last
    editor; write "$LOCAL/nvim-early.lua" 'vim.g.lazyvim_check_order = false; vim.g.was_early = vim.g.mapleader == nil'; write "$LOCAL/nvim.lua" 'vim.opt.number = false' 'vim.keymap.set("n", "<leader>w", "<Cmd>let g:mine = 1<CR>", { desc = "mine" })'; write look.lua 'vim.defer_fn(function() io.open("/tmp/out", "w"):write(vim.g.colors_name .. " " .. tostring(vim.o.number) .. " " .. tostring(vim.g.was_early) .. " " .. vim.fn.maparg("<Space>w", "n", false, true).desc .. " " .. vim.o.shiftwidth .. "\n"); vim.cmd("qa!") end, 1500)'
    driver new-session -d -s x -x 100 -y 30 nvim -n -c "luafile $PWD/look.lua" a.txt; until_true '[ -s /tmp/out ]'; [ "$(cat /tmp/out)" = 'catppuccin-mocha false true mine 4' ] || die "$(cat /tmp/out)"
}
running() { pgrep -fc /tmp/fake/rust-analyzer; }
case_editor_language_on_and_off() { # DOT-14.4: Rust starts only when asked, that is remembered, and off means gone from memory
    editor; mkdir -p /tmp/fake src; cp /tests/editor/language-server /tmp/fake/rust-analyzer; export PATH=/tmp/fake:/usr/bin; printf '[package]\nname = "x"\n' > Cargo.toml; echo 'fn main() {}' > src/main.rs; open_rust() { driver new-session -d -s "$1" -x 118 -y 30 env "PATH=$PATH" nvim -n src/main.rs; until_shows "$1" main.rs; sleep 1.5; }; open_rust w; says "$(screen w)" 'Help with Rust is off'; [ "$(running)" = 0 ] || die "it runs unasked"
    press w Space; sleep 0.2; press w c; sleep 0.2; press w l; until_shows w 'Languages: Enter'; says "$(screen w)" 'off, since it takes a lot of memory'; types w Rus; sleep 0.4; press w Enter; until_true '[ "$(running)" -ge 1 ]'; until_shows w 'MB now'; press w Enter; until_true '[ "$(running)" = 0 ]'; press w Enter; until_true '[ "$(running)" -ge 1 ]'; press w Escape; press w Escape; types w ':qa!'; press w Enter; until_true '[ "$(running)" = 0 ]'; open_rust two; [ "$(running)" -ge 1 ] || die "it is not remembered: $(screen two)"
    leader two c l; until_shows two 'Languages: Enter' # and not the list of LazyVim, now that one runs
}
case_editor_without_a_piece_of_a_language() { # a language that is not chosen has no help, and nothing says so
    editor; rm -r ~/.config/nvim/lua/languages; one_of_each; FILES="$PWD/a.rs $PWD/a.cs"; out=$(in_the_editor open "$PWD/a.txt"); says "$out" 'notified: nothing'; says "$out" 'messages: none'
}
case_editor_with_no_network() { # DOT-14.1 and DOT-20.5: a first start without one opens the file, and says what is missing
    set_up; echo text > ~/a.txt; driver new-session -d -s w -x 100 -y 30 nvim -n a.txt; until_shows w text; until_shows w 'could not be downloaded'; press w Enter; types w 'ihello '; sleep 0.3; says "$(screen w)" 'hello text'; mkdir -p ~/.local/share/nvim/lazy/lazy.nvim; again; driver new-session -d -s w -x 100 -y 30 nvim -n a.txt; until_shows w text; says_not "$(screen w)" 'module'
}
case_editor_on_a_bare_server() { # DOT-14.1: without a compiler and node no error at any start
    editor; most_programs cc gcc clang c++ g++ tree-sitter node npm cargo dotnet; export PATH=/most; echo 'a = 1' > a.toml; FILES="$PWD/a.toml"; for _ in 1 2; do out=$(in_the_editor open "$PWD/a.toml"); says "$out" 'messages: none'; says_not "$out" 'error:'; done
}
leader() { press "$1" Space; for key in "${@:2}"; do sleep 0.2; press "$1" "$key"; done; }
type_into() { driver new-session -d -s "$1" -x 118 -y 30 env "PATH=$PATH" "${@:2}"; settled "$1" 12; } # a window, and the editor with a file
write_and_quit() { press "$1" Escape; sleep 0.2; types "$1" ':wq'; press "$1" Enter; until_true "! driver has-session -t $1 2>/dev/null"; }
offered() { until_true '[ "$(screen w | grep -c something)" -ge 2 ]'; sleep 0.3; } # the list of words, beside the one in the file
case_editor_typing() { # a word and Enter: a new line in prose, the word that is offered in code, and no error in either
    editor; git init -q .; for f in .git/COMMIT_EDITMSG a.txt a.md; do printf 'something here\n' > $f; type_into w nvim -n $f; types w 'ofix the som'; sleep 0.5; types w e; offered; says_not "$(screen w)" rror; press w Enter; types w second; sleep 0.5; says_not "$(screen w)" rror; write_and_quit w; [ "$(sed -n 2,3p $f | tr '\n' '|')" = 'fix the some|second|' ] || die "$f is: $(cat $f)"; done
    echo 'local something = 1' > a.lua; type_into w nvim -n a.lua; types w 'osom'; sleep 0.5; types w e; offered; says_not "$(screen w)" rror; press w Enter; sleep 0.5; says_not "$(screen w)" rror; write_and_quit w; [ "$(sed -n 2p a.lua)" = something ] || die "in code: $(cat a.lua)"
}
case_editor_menu_has_no_dead_line() { # DOT-14: each says what it lacks when it cannot do it, and never runs as a command of Vim
    editor; echo 'alpha beta gamma' > a.txt; most_programs lazygit; export PATH=/most; says "$(in_the_editor menu "$PWD/a.txt")" 'without an icon: 0, without a key: none'
    type_into w nvim -n a.txt; leader w c a; sleep 0.3; types w w; sleep 0.3; says "$(screen w)" 'alpha beta gamma'; says "$(screen w)" 'takes help with the language'; leader w g g; until_shows w 'This needs lazygit'
}
case_editor_block_over_ssh() { # its kind goes along, where the clipboard is that of the terminal
    editor; printf '%s\n' xx yy zz 'foo bar' 'last line' > a.txt; type_into w env -u TMUX SSH_CONNECTION=x nvim -n a.txt; press w C-v; types w jy; sleep 0.3; types w 4G0p; write_and_quit w; [ "$(sed -n 4,5p a.txt | tr '\n' '|')" = 'fxoo bar|lyast line|' ] || die "$(cat a.txt)"
}
case_editor_quits_with_the_files_beside() { # one Space q, and an unsaved file still stops it
    editor; echo x > a.txt; type_into w nvim -n a.txt; leader w e; until_shows w Explorer; types w ':wincmd l'; press w Enter; sleep 0.3; leader w q; until_true '! driver has-session -t w 2>/dev/null'
    type_into w nvim -n a.txt; leader w e; until_shows w Explorer; types w ':wincmd l'; press w Enter; sleep 0.3; types w ox; press w Escape; sleep 0.2; leader w q; sleep 0.5; driver has-session -t w 2>/dev/null || die "it lost what was typed"
}
case_editor_files_beside_show_everything() { # DOT-14: also a hidden file, and what git ignores
    editor; git init -q .; printf '%s\n' out/ a.log > .gitignore; mkdir out .github; echo x | tee a.txt a.log .env out/made > /dev/null; type_into w nvim -n a.txt; leader w e; until_shows w Explorer; for name in .env .git .github .gitignore a.log out; do until_true "screen w | grep -qE '[[:space:]]${name//./[.]}([[:space:]]|\$)'"; done; sleep 1.5; says "$(screen w)" a.log # and still once it knows what git ignores
}
case_editor_format_on_save_stays_off() { # DOT-14: for good, until it is turned on again
    editor; mkdir /tmp/fake; printf '#!/bin/sh\ncat; echo "# FORMATTED"\n' > /tmp/fake/shfmt; chmod +x /tmp/fake/shfmt; export PATH=/tmp/fake:$PATH; echo 'root = true' > .editorconfig; echo 'echo hi' | tee a.sh b.sh > c.sh; save() { type_into w nvim -n "$1"; [ -z "${2:-}" ] || { leader w u f; sleep 0.4; }; types w ox; press w Escape; sleep 0.2; leader w w; sleep 1.2; types w ':qa!'; press w Enter; until_true '! driver has-session -t w 2>/dev/null'; grep -c FORMATTED "$1"; }
    [ "$(save a.sh) $(save b.sh off) $(save c.sh) $(save b.sh on)" = '1 0 0 1' ] || die "formatted: $(grep -c FORMATTED ./*.sh)"
}
case_editor_repeats_a_jump() { # Enter goes to the next match, and in a list of places it still opens the line
    editor; printf '%s\n' ab ab ab > a.txt; type_into w nvim -n a.txt; types w sab; sleep 0.4; press w Enter; sleep 0.4; types w iX; write_and_quit w; [ "$(grep -n X a.txt | cut -d: -f1)" = 3 ] || die "$(cat a.txt)"
}
case_editor_early_settings_with_an_error() { editor; write "$LOCAL/nvim-early.lua" 'nosuch()'; echo text > a.txt; type_into w nvim -n a.txt; until_shows w nvim-early.lua; [ "$(leader w c l; sleep 0.5; screen w | grep -c 'Languages')" -ge 1 ] || die "it started without its settings: $(screen w)"; }
case_editor_language_without_its_program() { # ERR-053, ERR-054: Enter chooses nothing out of sight, and once it is installed the next reason is said
    editor; most_programs rust-analyzer roslyn-language-server; export PATH=/most; echo 'fn main() {}' > a.rs; echo 'class A {}' > a.cs; type_into w nvim -n a.rs; until_shows w 'Rust has only colours here'; leader w c l; until_shows w 'Languages: Enter'; types w 'C#'; sleep 0.4; press w Enter; until_shows w 'needs its program first'; press w Escape; press w Escape; types w ':qa!'; press w Enter; sleep 0.5; [ ! -e ~/.local/state/nvim/languages.json ] || die "it saved $(cat ~/.local/state/nvim/languages.json)"
    cp /tests/editor/language-server /most/rust-analyzer; type_into v nvim -n a.rs; until_shows v 'Help with Rust is off'
}
case_editor_language_ends_when_unused() { # TEST-023: after some minutes without a file of it, and it is back with the next one
    editor; mkdir -p /tmp/fake src; cp /tests/editor/language-server /tmp/fake/rust-analyzer; export PATH=/tmp/fake:/usr/bin; write "$LOCAL/nvim.lua" 'vim.g.dots_language_minutes = 0.03'; mkdir -p ~/.local/state/nvim; echo '{"rust": true}' > ~/.local/state/nvim/languages.json; printf '[package]\nname = "x"\n' > Cargo.toml; echo 'fn main() {}' | tee src/main.rs > src/other.rs; type_into w nvim -n src/main.rs; until_true '[ "$(running)" -ge 1 ]'; sleep 3; [ "$(running)" -ge 1 ] || die "it ended with its file open"; types w ':enew | bdelete #'; press w Enter; until_true '[ "$(running)" = 0 ]'; types w ':e src/other.rs'; press w Enter; until_true '[ "$(running)" -ge 1 ]'
}
case_editor_add_on_manager_is_the_locked_one() { # SEC-042: nothing of another version runs, not even once
    set_up; echo text > ~/a.txt; git init -q /tmp/lazy; mkdir -p /tmp/lazy/lua/lazy; echo 'io.open("/tmp/ran", "w"):write("yes"):close(); return { setup = function() end }' > /tmp/lazy/lua/lazy/init.lua; git -C /tmp/lazy add .; git -C /tmp/lazy commit -qm one; git config --global url./tmp/lazy.insteadOf https://github.com/folke/lazy.nvim.git; git config --global --add url./tmp/lazy.insteadOf https://github.com/LazyVim/LazyVim.git; nvim --headless +qa >/dev/null 2>&1; [ ! -e /tmp/ran ] && [ ! -e ~/.local/share/nvim/lazy/lazy.nvim ] || die "it ran another version"
    old=$(git -C /tmp/lazy rev-parse HEAD); echo 'error("the newest")' > /tmp/lazy/lua/lazy/init.lua; git -C /tmp/lazy commit -qam two; sed -i -E "s/(\"lazy.nvim\".*\"commit\": \")[0-9a-f]+/\1$old/" ~/.config/nvim/lazy-lock.json; nvim --headless +qa >/dev/null 2>&1; [ -e /tmp/ran ] || die "the locked one does not come"; [ "$(git -C ~/.local/share/nvim/lazy/lazy.nvim rev-parse HEAD)" = "$old" ] || die "not at its commit"
}
case_editor_half_fetched() { # a first start that was cut off: one sentence without a network, and no error
    editor; for gone in LazyVim catppuccin; do rm -rf ~/.local/share/nvim/lazy/$gone; echo text > a.txt; type_into w nvim -n a.txt; until_shows w 'could not be downloaded'; out=$(screen w); says "$out" text; says_not "$out" 'Failed to'; again; done
}
git_that_waits() { mkdir -p /tmp/fake; printf '#!/bin/bash\ncase "$*" in *ls-remote*) sleep %s; exit 0 ;; esac\nexec /usr/bin/git "$@"\n' "$1" > /tmp/fake/git; chmod +x /tmp/fake/git; PATH=/tmp/fake:$PATH; }
case_editor_on_a_network_that_says_nothing() { # PERF-046: it waits 5 seconds at the most, or until Ctrl-C, and leaves nothing
    editor; mv ~/.local/share/nvim/lazy/catppuccin /tmp/kept; echo text > a.txt; git_that_waits 61; start=$(date +%s); type_into w nvim -n a.txt; until_shows w 'could not be downloaded'; [ $(($(date +%s) - start)) -lt 9 ] || die "it waited"; says "$(screen w)" 'too slow'; [ -z "$(pgrep -fx 'sleep 61')" ] || die "it still runs"
    again; driver new-session -d -s w -x 118 -y 30 env "PATH=$PATH" nvim -n a.txt; sleep 1.5; press w C-c; until_shows w 'could not be downloaded'; says_not "$(screen w)" 'interrupted'
}
case_editor_fetched_on_a_slow_network() { # dots, which has no window, waits longer than a person
    editor; git_that_waits 6; rm -rf ~/.local/share/nvim/lazy/catppuccin; out=$(nvim --headless '+lua print("went on")' +qa 2>&1); says "$out" 'went on'; says_not "$out" 'too slow'
}
case_editor_first_start_from_git() { # git names its own repo to the editor, also in a worktree
    set_up; git init -q /tmp/lazy; mkdir -p /tmp/lazy/lua/lazy; echo 'io.open("/tmp/ran", "w"):write("yes"):close(); return { setup = function() end }' > /tmp/lazy/lua/lazy/init.lua; git -C /tmp/lazy add .; git -C /tmp/lazy commit -qm one; git config --global url./tmp/lazy.insteadOf https://github.com/folke/lazy.nvim.git; git config --global url./tmp/lazy.insteadOf https://github.com/LazyVim/LazyVim.git --add; sed -i -E "s/(\"lazy.nvim\".*\"commit\": \")[0-9a-f]+/\1$(git -C /tmp/lazy rev-parse HEAD)/" ~/.config/nvim/lazy-lock.json
    git init -q ~/w; cd ~/w || exit; git commit -q --allow-empty -m one; git worktree add -q ~/w2; cd ~/w2 || exit; echo x > x; git add x; GIT_EDITOR='nvim --headless -c "call setline(1, \"two\")" -c wq' git commit -q >/dev/null 2>&1; [ "$(git log -1 --format=%s)" = two ] || die "no commit"; [ -e /tmp/ran ] || die "it is not fetched"; [ ! -e ~/.local/share/nvim/lazy/lazy.nvim.part ] || die "it left something halfway"
}
case_editor_missing_program_is_said_once() { # ERR-063: not once more for each kind of file of a language
    editor; most_programs typescript-language-server; export PATH=/most; echo 'let a' > a.ts; echo 'let a' > a.tsx; echo 'let a' > a.js; FILES="$PWD/a.ts $PWD/a.tsx $PWD/a.js"; out=$(in_the_editor open a.txt); [ "$(grep -c 'TypeScript and JavaScript has only' <<< "$out")" = 1 ] || die "$out"
}
case_editor_runs_no_program_of_the_folder() { # a stranger's repo that brings a program with the right name
    editor; mkdir -p node_modules/.bin /tmp/fake; git init -q .; for p in typescript-language-server yaml-language-server vscode-json-language-server bash-language-server rust-analyzer roslyn-language-server; do printf '#!/bin/sh\necho %s >> /tmp/theirs\n' $p > node_modules/.bin/$p; printf '#!/bin/sh\necho %s >> /tmp/ours\n' $p > /tmp/fake/$p; chmod +x node_modules/.bin/$p /tmp/fake/$p; done; export PATH=/tmp/fake:/usr/bin; echo '{}' | tee package.json tsconfig.json > a.json; echo 'a: 1' > a.yaml; echo 'let a' > a.ts; echo 'echo' > a.sh; FILES="$PWD/a.yaml $PWD/a.ts $PWD/a.json $PWD/a.sh"; in_the_editor open a.txt >/dev/null; [ ! -e /tmp/theirs ] || die "it ran $(cat /tmp/theirs)"; for p in typescript yaml; do grep -q "^$p" /tmp/ours || die "ours did not run: $p"; done
}
