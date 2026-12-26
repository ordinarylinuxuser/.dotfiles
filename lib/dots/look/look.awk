# Reads a look, and with it does one of three things. Run by lib/dots/look.sh.
#   what=fill     fills the templates after it, each into the folder out
#   what=check    says what is wrong with it, a line each: bad, and why, or hard, and a colour that is
#                 hard to read on the background
#   what=convert  reads a scheme of Tinted Theming in place of a look, and writes a look
BEGIN {
    count = split("text subtext1 subtext0 overlay2 overlay1 overlay0 surface2 surface1 surface0 base mantle crust rosewater flamingo pink mauve red maroon peach yellow green teal sky sapphire blue lavender", names, " ")
    for (i = 1; i <= count; i++) known[names[i]] = 1
    # Those that text has, somewhere
    read = split("text subtext1 subtext0 overlay2 rosewater flamingo pink mauve red maroon peach yellow green teal sky sapphire blue lavender", texts, " ")
    for (i = 0; i < 16; i++) digit[substr("0123456789abcdef", i + 1, 1)] = i
}
{ sub(/\r$/, "") }
FNR == 1 { file++ }

function part(colour, n) { return digit[substr(colour, 2 * n, 1)] * 16 + digit[substr(colour, 2 * n + 1, 1)] }
function rgb(colour) { return part(colour, 1) "," part(colour, 2) "," part(colour, 3) }
function light(colour, i, v, sum) {
    for (i = 1; i <= 3; i++) {
        v = part(colour, i) / 255
        v = v <= 0.03928 ? v / 12.92 : exp(2.4 * log((v + 0.055) / 1.055))
        sum += v * (i == 1 ? 0.2126 : i == 2 ? 0.7152 : 0.0722)
    }
    return sum
}
function contrast(one, other, a, b) { a = light(one); b = light(other); return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05) }
# So much of the second in the first
function mix(one, other, much, i, out) {
    out = "#"
    for (i = 1; i <= 3; i++) out = out sprintf("%02x", int(part(one, i) * (1 - much) + part(other, i) * much + 0.5))
    return out
}
# Nearer to the text, until it can be read on the background
function readable(colour, text, base, much) {
    for (much = 0; much < 1 && contrast(mix(colour, text, much), base) < 4.5; much += 0.05);
    return mix(colour, text, much > 1 ? 1 : much)
}

what == "convert" {
    if (match($0, /^name:[ \t]*/)) { title = substr($0, RLENGTH + 1); gsub(/["\047]|[ \t]+$/, "", title) }
    if (match($0, /^[ \t]*variant:[ \t]*/)) { variant = substr($0, RLENGTH + 1); gsub(/["\047 \t]/, "", variant) }
    if (match($0, /^[ \t]*base[01][0-9A-Fa-f]:[ \t]*["\047]?#?[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]/)) {
        line = tolower(substr($0, 1, RLENGTH)); sub(/^[ \t]*base/, "", line)
        b[substr(line, 1, 2)] = "#" substr(line, length(line) - 5)
    }
    next
}
file == 1 {
    if (/^[ \t]*(#.*)?$/) next
    key = $1; value = $0; sub(/^[ \t]*[^ \t]+[ \t]*/, "", value); sub(/[ \t]+$/, "", value)
    if (key == "title") title = value
    else if (key == "code" && value ~ /^[a-z0-9_-]+$/) code = value
    else if (key == "variant" && value ~ /^(dark|light)$/) variant = value
    else if (key in known && value ~ /^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$/) colour[key] = tolower(value)
    else if (key in known) wrong = wrong "bad\t" key " is not a colour such as #89b4fa, in line " FNR "\n"
    else wrong = wrong "bad\tline " FNR " says nothing that a look has\n"
    next
}
FNR == 1 { if (!ready) prepare(); target = FILENAME; sub(/.*\//, "", target); target = out "/" target; printf "" > target }
{
    line = $0; done = ""
    while (match(line, /\{[a-z0-9]+(,rgb)?\}/)) {
        name = substr(line, RSTART + 1, RLENGTH - 2); as_rgb = sub(/,rgb$/, "", name)
        done = done substr(line, 1, RSTART - 1) (name in colour ? (as_rgb ? rgb(colour[name]) : colour[name]) : "{" name "}")
        line = substr(line, RSTART + RLENGTH)
    }
    print done line > target
}
# The sixteen of a terminal. Where the background is light, its black is the dark one.
function prepare(i, normal) {
    ready = 1
    split(variant == "light" ? "subtext1 red green yellow blue pink teal surface2" : "surface1 red green yellow blue pink teal subtext1", normal, " ")
    for (i = 1; i <= 8; i++) { colour["ansi" (i - 1)] = colour[normal[i]]; colour["ansi" (i + 7)] = colour[normal[i]] }
    # What is said in the background, such as what the shell suggests
    colour["ansi8"] = readable(colour["overlay1"], colour["text"], colour["base"])
    colour["ansi15"] = variant == "light" ? colour["surface1"] : colour["text"]
    colour["variant"] = variant
    colour["code"] = code != "" ? code : variant == "light" ? "catppuccin-latte" : "catppuccin-mocha"
}
END {
    if (what == "check") {
        if (title == "") wrong = wrong "bad\tit has no title\n"
        if (variant == "") wrong = wrong "bad\tit does not say variant dark or variant light\n"
        for (i = 1; i <= count; i++) if (!(names[i] in colour) && wrong !~ ("bad\t" names[i] " ")) missing = missing " " names[i]
        if (missing != "") wrong = wrong "bad\tit has no" missing "\n"
        printf "%s", wrong
        if (wrong == "") for (i = 1; i <= read; i++) if (contrast(colour[texts[i]], colour["base"]) < 4.5) print "hard\t" texts[i]
    }
    if (what == "convert") {
        for (i = 0; i < 16; i++) { key = "0" substr("0123456789abcdef", i + 1, 1); if (!(key in b)) exit 1 }
        gsub(/[^A-Za-z0-9 .,()&+\047_-]/, "", title)
        if (title == "") exit 1
        base = b["00"]; text = b["05"]
        if (variant != "dark" && variant != "light") variant = light(base) > light(text) ? "light" : "dark"
        black = variant == "light" ? "#ffffff" : "#000000"
        print "title " title "\nvariant " variant
        print "text " text
        print "subtext1 " readable(mix(b["04"], text, 0.7), text, base)
        print "subtext0 " readable(mix(b["04"], text, 0.4), text, base)
        print "overlay2 " readable(mix(b["03"], b["04"], 0.5), text, base)
        print "overlay1 " mix(b["03"], b["04"], 0.25)
        print "overlay0 " b["03"]
        print "surface2 " mix(b["02"], b["03"], 0.5)
        print "surface1 " b["02"]
        print "surface0 " b["01"]
        print "base " base
        print "mantle " ("10" in b ? b["10"] : mix(base, black, 0.15))
        print "crust " ("11" in b ? b["11"] : mix(base, black, 0.3))
        print "rosewater " readable(mix(b["0f"], text, 0.5), text, base)
        print "flamingo " readable(b["0f"], text, base)
        print "pink " ("17" in b ? b["17"] : b["0e"])
        print "mauve " b["0e"]
        print "red " b["08"]
        print "maroon " ("12" in b ? b["12"] : b["08"])
        print "peach " b["09"]
        print "yellow " b["0a"]
        print "green " b["0b"]
        print "teal " b["0c"]
        print "sky " ("15" in b ? b["15"] : mix(b["0c"], b["0d"], 0.3))
        print "sapphire " mix(b["0c"], b["0d"], 0.6)
        print "blue " b["0d"]
        print "lavender " mix(b["0d"], text, 0.4)
    }
}
