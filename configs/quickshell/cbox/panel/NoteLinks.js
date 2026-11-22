.pragma library

// Markdown preparation for the notes preview.
//
// Obsidian wikilinks ([[Note]], [[Note|label]], [[Folder/Note#Heading]]) and
// Markdown links to vault files become obsidian://open links. Qt's Markdown
// renderer ignores Text.linkColor and paints links in the platform's blue, so
// every link is written as inline HTML (<a><font color>) in the shell's colour;
// Qt passes that through. Code (fences, inline spans) is left alone. The link
// grammar is the one of bin/obsidian-open-link, the Helix helper: keep the two
// in step.

var SCHEME = /^([A-Za-z][A-Za-z0-9+.\-]*):/;

// 1 wikilink (2 inner) | 3 Markdown link (4 text, 5 destination) | 6 bare URL (optionally in <>)
var LINK = /(!?\[\[([^\[\]\n]+?)\]\])|(!?\[([^\[\]\n]*)\]\(\s*(<[^>\n]*>|[^()\s]+)(?:\s+(?:"[^"\n]*"|'[^'\n]*'))?\s*\))|<?((?:obsidian|https?):\/\/[^\s<>()\[\]]+)>?/g;

function encode(value) {
    return encodeURIComponent(value).replace(/[!'()*]/g, function (c) {
        return "%" + c.charCodeAt(0).toString(16).toUpperCase();
    });
}

function openUrl(vault, file) {
    return "obsidian://open?vault=" + encode(vault) + "&file=" + encode(file);
}

function splitHeading(target) {
    var hash = target.indexOf("#");
    return hash < 0 ? [target, null] : [target.slice(0, hash), target.slice(hash + 1)];
}

// Vault-relative `file` value, or null. An empty path means "this note".
function noteTarget(path, heading, sourceRel) {
    if (path === "") {
        if (sourceRel === "" || heading === null)
            return null;
        path = sourceRel;
    }
    return heading === null ? path : path + "#" + heading;
}

// { url, label } for the inside of a wikilink, or null.
function resolveWiki(inner, vault, sourceRel) {
    var pipe = inner.indexOf("|");
    var target = (pipe < 0 ? inner : inner.slice(0, pipe)).replace(/\\+$/, "").trim();
    var alias = pipe < 0 ? "" : inner.slice(pipe + 1).trim();
    var parts = splitHeading(target);
    var file = noteTarget(parts[0].trim(), parts[1], sourceRel);
    if (file === null)
        return null;
    return {
        url: openUrl(vault, file),
        alias: alias,
        label: parts[0].trim() === "" ? parts[1] : parts[1] === null ? parts[0].trim() : parts[0].trim() + " > " + parts[1]
    };
}

// { url, file } for the destination of a Markdown link: vault files and
// obsidian:// URLs are opened in Obsidian, web and mailto links as they are.
// null for anything else (other schemes, paths leaving the vault).
function resolveDestination(dest, vault, sourceRel) {
    if (dest.charAt(0) === "<")
        dest = dest.slice(1, -1);
    dest = dest.trim();
    var scheme = SCHEME.exec(dest);
    if (scheme)
        return /^(obsidian|https?|mailto)$/i.test(scheme[1]) ? { url: dest, file: dest } : null;
    try {
        dest = decodeURIComponent(dest);
    } catch (e) {
        // keep the undecoded text
    }

    var parts = splitHeading(dest);
    var path = parts[0];
    if (path.indexOf("./") === 0 || path.indexOf("../") === 0) {
        if (sourceRel === "")
            return null;
        path = normalize(sourceRel.replace(/[^\/]*$/, "") + path);
        if (path === null)
            return null;
    } else {
        path = path.replace(/^\/+/, "");
    }
    var file = noteTarget(path, parts[1], sourceRel);
    return file === null ? null : { url: openUrl(vault, file), file: file };
}

// Collapse "." and ".." segments; null if the path climbs out of the vault.
function normalize(path) {
    var out = [];
    var segments = path.split("/");
    for (var i = 0; i < segments.length; ++i) {
        var s = segments[i];
        if (s === "" || s === ".")
            continue;
        if (s === "..") {
            if (out.length === 0)
                return null;
            out.pop();
        } else {
            out.push(s);
        }
    }
    return out.join("/");
}

function escapeLabel(text) {
    return text.replace(/([\\\[\]*_`<])/g, "\\$1");
}

function anchor(url, label, color) {
    return '<a href="' + url.replace(/&/g, "&amp;").replace(/"/g, "&quot;") + '"><font color="' + color + '">' + label + "</font></a>";
}

function convertSegment(text, vault, sourceRel, color) {
    text = text.replace(/%%.*?%%/g, "");
    return text.replace(LINK, function (match, wiki, inner, md, mdText, dest, url) {
        if (wiki !== undefined) {
            var w = resolveWiki(inner, vault, sourceRel);
            if (w === null)
                return match;
            var embed = match.charAt(0) === "!";
            // ![[image.png|300]]: the alias is a size, not a label.
            var alias = embed && /^\d+(x\d+)?$/.test(w.alias) ? "" : w.alias;
            return anchor(w.url, escapeLabel(alias !== "" ? alias : w.label), color);
        }
        if (md !== undefined) {
            var r = resolveDestination(dest, vault, sourceRel);
            if (r === null)
                return match;
            return anchor(r.url, mdText !== "" ? mdText : escapeLabel(r.file), color);
        }
        return anchor(url, url, color);
    });
}

// Index of the next run of exactly `length` backticks at or after `from`, or -1.
function findTickRun(line, length, from) {
    var i = from;
    while (true) {
        i = line.indexOf("`", i);
        if (i < 0)
            return -1;
        var run = 1;
        while (line.charAt(i + run) === "`")
            run++;
        if (run === length)
            return i;
        i += run;
    }
}

// Convert links in one line, skipping inline code spans.
function convertLine(line, vault, sourceRel, color) {
    var out = "";
    var i = 0;
    while (i < line.length) {
        var tick = line.indexOf("`", i);
        if (tick < 0) {
            out += convertSegment(line.slice(i), vault, sourceRel, color);
            break;
        }
        out += convertSegment(line.slice(i, tick), vault, sourceRel, color);
        var run = 1;
        while (line.charAt(tick + run) === "`")
            run++;
        var close = findTickRun(line, run, tick + run);
        if (close < 0) {
            out += line.slice(tick, tick + run);
            i = tick + run;
        } else {
            out += line.slice(tick, close + run);
            i = close + run;
        }
    }
    return out;
}

// `text` is the note as written. Returns Markdown for Text.MarkdownText.
//   vault     Obsidian vault name
//   sourceRel path of the note inside the vault ("Logs/2026-11-21.md")
//   color     link colour, "#rrggbb"
function renderMarkdown(text, vault, sourceRel, color) {
    if (text === "")
        return "";
    var lines = text.replace(/\r\n?/g, "\n").split("\n");
    var out = [];
    var start = 0;

    // YAML front matter shows as a code block.
    if (lines[0] === "---") {
        for (var k = 1; k < lines.length; ++k) {
            if (lines[k] === "---" || lines[k] === "...") {
                out.push("```yaml");
                for (var f = 1; f < k; ++f)
                    out.push(lines[f]);
                out.push("```");
                start = k + 1;
                break;
            }
        }
    }

    var fenceChar = "";
    var fenceLength = 0;
    for (var i = start; i < lines.length; ++i) {
        var line = lines[i];
        var fence = /^ {0,3}(`{3,}|~{3,})/.exec(line);
        if (fenceChar !== "") {
            out.push(line);
            if (fence && fence[1].charAt(0) === fenceChar && fence[1].length >= fenceLength && /^ {0,3}[`~]+\s*$/.test(line))
                fenceChar = "";
            continue;
        }
        if (fence) {
            fenceChar = fence[1].charAt(0);
            fenceLength = fence[1].length;
            out.push(line);
            continue;
        }

        line = line.replace(/\s\^[A-Za-z0-9\-]+\s*$/, "");
        line = convertLine(line, vault, sourceRel, color);

        // Obsidian shows a single newline as a line break; CommonMark does not.
        var next = lines[i + 1];
        if (line.trim() !== "" && next !== undefined && next.trim() !== ""
                && line.indexOf("|") < 0 && !/^\s{0,3}#{1,6}(\s|$)/.test(line)
                && !/(\s{2}|\\)$/.test(line) && !/^ {0,3}(`{3,}|~{3,})/.test(next))
            line += "  ";
        out.push(line);
    }
    return out.join("\n");
}

// What to open for a link activated in the preview, or "" for nothing.
function linkTarget(link) {
    var url = String(link).replace(/&amp;/g, "&");
    return /^(obsidian|https?|mailto):/i.test(url) ? url : "";
}
