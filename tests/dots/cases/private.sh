# The private check (DOT-04): what it stops, and where. Read by cases.sh.
# shellcheck shell=bash

have_gitleaks() { command -v gitleaks >/dev/null || skip "gitleaks is not installed"; }
# What a line gives, as staged in a repo of its own
found_in() { printf '%b\n' "$1" > /tmp/one/file; git -C /tmp/one add file; (cd /tmp/one && /new/tools/private-check staged 2>&1); }
# The rows here are allowed for this repo by a comment, which is taken off before they are tried
rows() { sed 's/ *# gitleaks:allow$//'; }
some() { head -c 400 /dev/urandom | base64 -w 0 | tr -dc 'a-zA-Z0-9' | head -c "$1"; }
case_private_check_stops() { # each kind that the story names, and that no value is printed
    have_gitleaks; git init -q /tmp/one; git config --global diff.external false; key="-----BEGIN OPENSSH PRIV""ATE KEY-----"; body=$(head -c 300 /dev/urandom | base64 -w 70)
    while IFS='=' read -r kind line; do
        out=$(found_in "$line") && { echo "it passes: $line"; bad=yes; continue; }; says "$out" "$kind"; for word in hunter2 192.168.7 10.1.2 someone; do says_not "$out" "$word"; done
    done < <(rows <<'ROWS'
private network=server = 192.168.7.9 # gitleaks:allow
private network=ip="10.1.2.3:8080" # gitleaks:allow
private network=100.101.102.103 # gitleaks:allow
private network=route 10.0.0.0 192.168.7.50 # gitleaks:allow
private network=addr fd12:3456:789a::1 # gitleaks:allow
private network=ListenStream=192.168.7.9:2222 # gitleaks:allow
login name with its machine=alias nas="ssh someone@box" # gitleaks:allow
login name with its machine=startup_command = "ssh -p 22 someone@box.lan" # gitleaks:allow
login name with its machine=virt-viewer --connect qemu+ssh://someone@box/system # gitleaks:allow
login name with its machine=rsync -a ~/x someone@box:/y # gitleaks:allow
login name with its machine=ssh nas.lan -l someone # gitleaks:allow
login name with its machine=ProxyJump someone@box.lan # gitleaks:allow
login name with its machine=Host nas\n    HostName nas.lan\n    Port 22\n    User someone # gitleaks:allow
login name with its machine=REMOTE="someone@box:/srv" # gitleaks:allow
login name with its machine=set -g @remote "someone@box" # gitleaks:allow
login name with its machine=NAS=someone@box.lan # gitleaks:allow
login name with its machine=git clone someone@box.lan:x.git # gitleaks:allow
login name with its machine=ssh -i ~/.ssh/id_ed25519_homelab -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -t someone@box # gitleaks:allow
password or secret=export DB_PASSWORD=hunter2x # gitleaks:allow
password or secret=win11_pass: "hunter2x" # gitleaks:allow
password or secret=api_key = 'hunter2x' # gitleaks:allow
password or secret=SMTP_PASS=hunter2x # gitleaks:allow
password or secret=  - token: hunter2x # gitleaks:allow
password or secret={ "client_secret": "hunter2x" } # gitleaks:allow
password or secret="dbPassword": "hunter2x" # gitleaks:allow
password or secret=clientSecret = "hunter2x" # gitleaks:allow
password or secret=PGPASSWORD=hunter2x # gitleaks:allow
password or secret=MYSQL_PWD=hunter2x # gitleaks:allow
password or secret=password hunter2x # gitleaks:allow
password or secret=set -g @weather-api-key 'hunter2x' # gitleaks:allow
password or secret=set -gx API_TOKEN hunter2x # gitleaks:allow
password or secret=vim.g["api_key"] = "hunter2x" # gitleaks:allow
password or secret=<password>hunter2x</password> # gitleaks:allow
password or secret=curl --password hunter2x # gitleaks:allow
password or secret=sshpass -p hunter2x ssh x # gitleaks:allow
password or secret=password = "#hunter2x" # gitleaks:allow
password or secret=password = "(hunter2x" # gitleaks:allow
password or secret=password = "true hunter2x" # gitleaks:allow
password or secret=wifi_password=trueNorth2024 # gitleaks:allow
password or secret=password: |\n  hunter2x # gitleaks:allow
login name with its machine=    User someone # gitleaks:allow
password or secret=DB_PASSWORD="Summer2(x)4!" # gitleaks:allow
password or secret=POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-hunter2x} # gitleaks:allow
password or secret=imappassword = hunter2x # gitleaks:allow
password given to a program=alias db="mysql -u root -phunter2x" # gitleaks:allow
password given to a program=machine nas.lan login x password hunter2xx # gitleaks:allow
password with its login name=user = "bob:hunter2x" # gitleaks:allow
password with its login name=curl -u bob:hunter2x https://x # gitleaks:allow
password with its login name=poll box user bob password hunter2x # gitleaks:allow
password with its login name=access-tokens = github.com=hunter2x # gitleaks:allow
password in an address=url = "https://me:hunter2x@host/x" # gitleaks:allow
password in an address=redis://:hunter2x@db:6379 # gitleaks:allow
ROWS
)
    [ -z "${bad-}" ] || die "some pass"
    printf '%s\n%s\n-----END OPENSSH PRIV%s KEY-----\n' "$key" "$body" ATE > /tmp/one/file; git -C /tmp/one add file; (cd /tmp/one && /new/tools/private-check staged) >/dev/null && die "a private key passes"
    for line in "token = \"ghp_$(some 36)\"" "PrivateKey = $(head -c 32 /dev/urandom | base64)" "tailscale up --authkey tskey-auth-$(some 20)" "x https://discord.com/api/webhooks/123456789012345678/$(some 68)" "curl https://api.telegram.org/bot123456789:$(some 35)/x"; do found_in "$line" >/dev/null && die "a token passes: $line"; done; true # gitleaks:allow
}
case_private_check_lets_through() { # what only looks like one, and a line that is allowed on purpose
    have_gitleaks; git init -q /tmp/one
    while IFS= read -r line; do out=$(found_in "$line") || { echo "'$line' is stopped: $out"; bad=yes; }; done <<'ROWS'
bind = "127.0.0.1"
listen 0.0.0.0
version = "10.1.2"
electron_version = "10.2.3.4"
192.168.0.0/16
fc00::/7
subnet = 192.168.122.0/24
git clone ssh://git@github.com/x/y
git clone git@github.com:x/y.git
git clone ssh://aur@aur.archlinux.org/yay.git
ssh user@host
ssh-copy-id user@your-server-ip
ssh-add -l
someone <someone@example.com>
npx pkg@latest
Run ssh and then npm install typescript@latest
ssh into the box, then systemctl restart app@1.service
systemctl start unit@instance.service
User guide
export DB_PASSWORD=$DB_PASSWORD
password="$(secret-tool lookup a b)"
password="${1:-}"
password=
read -rs password
SSH_ASKPASS=/usr/bin/ksshaskpass
SSH_ASKPASS_REQUIRE=prefer
token_count = 5
update the doc in the same pass: the list of screens
- password: kept in local settings
- pass: the tests pass
pass: true
local token = vim.fn.getenv("X")
local token = vim.env.GITHUB_TOKEN
token = os.environ["TOKEN"]
api_key_name = "OPENAI_API_KEY",
password=args.password
client.connect(host, password=password)
token = lexer.next()
--password-store=gnome-libsecret
password_file=secrets.txt
token_type = bearer
token_url = "https://example.com/oauth/token"
if [ "$password" = "" ]; then
set -g @plugin 'tmux-plugins/tpm'
set -g status-keys vi
set -g @popup-key 'M-Enter'
id-token: write
mysql -u root -p"$PW" x
token="${API_TOKEN:-$GITHUB_TOKEN}"
: "${API_TOKEN:?missing}"
LoadCredential=token:%h/.config/x/token
local token = ev.data.token
set -l token (commandline -ct)
set imap_pass = "`pass show mail`"
export SNYK_TOKEN="your-token-here"
vim.keymap.set("n", "gs", function() return "g@l" end, { expr = true })
ensure_installed = { "rust_analyzer@nightly" }
image: postgres@sha256:0a1b2c3d4e5f
git clone https://x-access-token:${GITHUB_TOKEN}@github.com/o/r
colour = "#a1b2c3"
"lazy.nvim": { "branch": "main", "commit": "306a05526ada86a7b30af95c5cc81ffba93fef97" }
alias nas="ssh me@box.lan" # gitleaks:allow
ROWS
    [ -z "${bad-}" ] || die "some are stopped"
}
case_private_check_of_commits() { # a detail that came and went, one in a merge, only added lines, and the owner's git settings
    have_gitleaks; git init -q /tmp/one; cd /tmp/one || exit; git config diff.noprefix true; git config color.ui always; git config diff.external false; git config log.showSignature true; at() { git rev-parse HEAD; }; keep() { git add -A; git commit -qm "$1"; }
    echo 'old = 192.168.7.7' > a; echo x > b; keep one; base=$(at); echo 'new = 1' >> a; keep two; /new/tools/private-check range "$base..HEAD" || die "a line that was there already is found" # gitleaks:allow
    echo 'x = 192.168.7.8' > c; keep three; git rm -q c; keep four; out=$(/new/tools/private-check range "$base..HEAD") && die "one that came and went passes"; says "$out" 'c, line 1' # gitleaks:allow
    git checkout -q -b side "$base"; echo y > d; keep side; git checkout -q -b clean "$base"; echo z > e; keep clean; git merge -q --no-commit side >/dev/null 2>&1; echo 'y = 192.168.7.9' > f; keep merge; out=$(/new/tools/private-check range "$base..HEAD") && die "one in a merge passes"; says "$out" 'f, line 1' # gitleaks:allow
    git checkout -q -b eight "$base"; for b in s1 s2 s3; do git checkout -q -b $b eight; echo $b > $b; keep $b; done; git checkout -q eight; git merge -q --no-commit s1 s2 s3 >/dev/null 2>&1; echo 'z = 192.168.7.9' > g; keep merge; out=$(/new/tools/private-check range "$base..HEAD") && die "one in a merge of four passes"; says "$out" 'g, line 1' # gitleaks:allow
    for how in attribute zero; do git checkout -qfB m1 "$base"; if [ $how = attribute ]; then echo '*.x -diff' > .gitattributes; printf 'a\nb\n' > q.x; else printf 'a\nb\n\0\n' > q.x; fi; keep q; from=$(at); git checkout -qB m2; sed -i s/b/c/ q.x; keep c; git checkout -q m1; sed -i s/b/d/ q.x; keep d; git merge -q m2 >/dev/null 2>&1; echo 'y = 192.168.7.9' >> q.x; keep merge; out=$(/new/tools/private-check range "$from..HEAD") && die "one in a merge passes, $how"; says "$out" 'q.x, line'; done # gitleaks:allow
    /new/tools/private-check range 'nothing..HEAD' 2>/dev/null; [ $? = 2 ] || die "a range that is not there passes"; /new/tools/private-check range "$base..$base" || die "no commits is something"
}
case_private_check_of_every_file() { # with the line and the name, and what is allowed as a whole line
    have_gitleaks; git init -q /tmp/one; cd /tmp/one || exit; write 'a b' x 'y = 10.9.8.7' z 'y = 10.9.8.6'; write c.json '  "a": "10.2.3.4",'; write 'nas 10.9.8.5' ''; write tools/private-check.allowed '# why' '"a": "10.2.3.4",'; git add . # gitleaks:allow
    for mode in all staged; do out=$(/new/tools/private-check $mode) && die "it passes in $mode"; [ "$(grep -v '^ ' <<< "$out")" = $'a b, line 2\na b, line 4\nthe name of nas 10.9.8.5' ] || die "in $mode: $out"; done # gitleaks:allow
    mkdir sub; cd sub || exit; /new/tools/private-check staged >/dev/null && die "it passes in a subfolder"; true
}
case_private_check_of_odd_files() { # nothing in the repo or in the owner's settings turns the check off
    have_gitleaks; git init -q /tmp/one; cd /tmp/one || exit; echo x > x; git add x; git commit -qm one; seen() { for mode in staged "range HEAD~1..HEAD"; do [ "$mode" = staged ] || git commit -qnm two; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=diff.orderFile GIT_CONFIG_VALUE_0=/nope /new/tools/private-check $mode >/tmp/seen 2>&1; [ $? = "${2:-1}" ] || die "$1, $mode: $(cat /tmp/seen)"; done; git reset -q --hard HEAD~1; }
    line='x = 192.168.7.7'; new() { write a.conf "$line"; git add .; }; write .gitattributes '*.conf -diff'; new; seen "no difference is shown"; write .gitattributes '!x.conf text' '*.conf binary'; new; seen "git warns, and calls it binary" # gitleaks:allow
    write .gitattributes '*.conf diff=x'; git config diff.x.textconv true; git config diff.x.command true; git config diff.x.binary true; new; seen "another program shows it"; printf 'a\0b\nx = 192.168.7.7\n' > b; git add b; seen "a zero"; printf '\xff\xfe' > c; printf '%s\n' "$line" | iconv -t UTF-16LE >> c; git add c; seen "two bytes a letter" # gitleaks:allow
    write icon.svg "$line"; write node_modules/a.lock "$line"; write .gitleaksignore 'a:private-address:1' '*'; write .gitleaks.toml 'title = "x"'; git add .; seen "a file that gitleaks leaves out"; git config color.diff always; git config diff.interHunkContext 9; git config notes.displayRef x; git config log.showRoot false; export GIT_DIFF_OPTS=-u5 GIT_TRACE=1; new; seen "settings of the owner"; git tag HEAD 2>/dev/null; new; seen "a tag"
    unset GIT_TRACE; rm -rf .git/refs/tags/HEAD; new; git commit -qnm 'the nas'; blob=$(git rev-parse HEAD:a.conf); rm -f ".git/objects/${blob:0:2}/${blob:2}"; /new/tools/private-check range HEAD~1..HEAD 2>/dev/null; [ $? = 2 ] || die "a file that is missing passes"; cd /tmp || exit; /new/tools/private-check staged 2>/dev/null; [ $? = 2 ] || die "no repo passes"
}
case_private_check_of_large_files() { # nothing is lost where gitleaks cuts its text, and a picture is no text
    have_gitleaks; git init -q /tmp/one; cd /tmp/one || exit; for at in 1240 1250 1260 2500; do awk -v at=$at 'BEGIN { for (i = 1; i < 4000; i++) print i == at ? "x = 192.168.7.7" : "  \"k\": \"" sprintf("%086d", i) "\"," }' > long; git add long; out=$(/new/tools/private-check staged) && die "lost at $at"; [ "$(grep line <<< "$out")" = "long, line $at" ] || die "at $at: $out"; done # gitleaks:allow
    { head -c 124990 /dev/zero | tr '\0' a; printf ' 192.168.7.7 '; head -c 60000 /dev/zero | tr '\0' a; echo; } > long; git add long; /new/tools/private-check staged >/dev/null && die "lost in a long line"; git rm -qf long # gitleaks:allow
    head -c 12000000 /dev/urandom > picture; git add picture; out=$(timeout 20 /new/tools/private-check staged) || die "a picture is stopped: $out"; { head -c 5000 /dev/urandom; printf '\0export DB_PASSWORD=hunter2x\0'; head -c 5000 /dev/urandom; } > picture; git add picture; /new/tools/private-check staged >/dev/null && die "text in a program passes"; true # gitleaks:allow
}
case_private_check_of_what_is_said() { # the message, and who made it
    have_gitleaks; git init -q /tmp/one; cd /tmp/one || exit; git commit -q --allow-empty -m one; git commit -q --allow-empty -m 'fine' -m 'the nas is at 192.168.7.7'; out=$(/new/tools/private-check range HEAD~1..HEAD) && die "the message passes"; says "$out" "the message of $(git rev-parse --short HEAD)" # gitleaks:allow
    git -c user.email=someone@nas.lan commit -q --allow-empty -m two; out=$(/new/tools/private-check range HEAD~1..HEAD) && die "who made it passes"; says "$out" "who made $(git rev-parse --short HEAD)" # gitleaks:allow
}
case_private_check_never_guesses() { # without gitleaks, or when it fails, that is said and nothing passes
    have_gitleaks; git init -q /tmp/one; most_programs gitleaks; echo x > /tmp/one/file; git -C /tmp/one add file; out=$(cd /tmp/one && PATH=/most /new/tools/private-check staged 2>&1); [ $? = 2 ] || die "it passes without gitleaks"; says "$out" 'gitleaks is missing'
    fake gitleaks 'exit 1'; (cd /tmp/one && /new/tools/private-check staged >/dev/null 2>&1); [ $? = 2 ] || die "a gitleaks that fails is an answer"
}
case_private_check_at_a_commit() { # by the hook, with a name that could draw on the terminal
    have_gitleaks; cp -r /new /tmp/repo; cd /tmp/repo || exit; git init -q .; git config core.hooksPath tools/hooks; echo fine > note; git add note; git commit -qm fine || die "a fine commit is stopped"; echo 'x = 192.168.7.7' > $'na\e[31mme'; git add .; out=$(git commit -qm bad 2>&1) && die "it is committed"; says "$out" 'So this commit was stopped'; says "$out" 'gitleaks:allow'; says_not "$out" $'\e'; [ "$(git log --oneline | wc -l)" = 1 ] || die "it is in"
    git init -q --bare /tmp/there; git remote add origin /tmp/there; git push -q origin HEAD:master || die "a fine push is stopped"; git commit -qnm bad; out=$(git push origin HEAD:x 2>&1) && die "it is pushed"; says "$out" 'So nothing was pushed'; git push -q origin :master 2>&1 | grep private && die "taking a branch away is looked at"; git reset -q --hard HEAD~1; cp -r /new/tools .; git tag -a v1 -m 'x = 192.168.7.7'; git push -q origin v1 2>/dev/null && die "the text of a tag is pushed" # gitleaks:allow
    git init -q /tmp/old; git -C /tmp/old commit -q --allow-empty -m 'at 192.168.7.7'; git fetch -q /tmp/old master:refs/remotes/old/master; git remote add old /tmp/old; git merge -q --allow-unrelated-histories -m join old/master; git push -q origin HEAD:x 2>/dev/null && die "what another remote has is pushed unseen"; true # gitleaks:allow
}
case_the_example_of_private_values() { # DOT-04.6: every name that a piece reads, and no value
    python3 - <<'PY' || die "docs/dotfiles/private.example and pieces.toml name different values"
import tomllib, re
want = {f: v.split() for p in {n: p for f in __import__('glob').glob('/new/home/.chezmoidata/*.toml') for n, p in tomllib.load(open(f, 'rb')).get('piece', {}).items()}.values() for f, v in p.get('private', {}).items()}
have, file = {}, None
for line in open('/new/docs/dotfiles/private.example'):
    m = re.search(r'^# ~/\.dotfiles-private/([^ ,]+)', line)
    if m: file = m[1]; have[file] = []
    elif re.fullmatch(r'\w+=\n', line): have[file].append(line.strip()[:-1])
    elif line.strip() and not line.startswith('#'): raise SystemExit('a value: ' + line)
raise SystemExit(want != have and f'{want} {have}')
PY
}
case_the_work_vm() { # its address is the owner's, and it says when that is missing
    fake virt-viewer 'echo "$@"'; mkdir ~/.dotfiles-private; out=$(bash /new/scripts/work-vm.sh 2>&1) && die "it goes on"; says "$out" 'could not load'; write ~/.dotfiles-private/.connect_vm.env 'A=1'; out=$(bash /new/scripts/work-vm.sh 2>&1) && die "it goes on"; says "$out" 'WORK_VM_HOST is not set'
    echo 'WORK_VM_HOST=someone@box' >> ~/.dotfiles-private/.connect_vm.env; says "$(bash /new/scripts/work-vm.sh)" '--connect qemu+ssh://someone@box/system -f -w work-vm' # gitleaks:allow
}
