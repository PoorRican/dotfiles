.pragma library

// Notification text for Qt's StyledText.
//
// A sender's body is "markup" in the sense of the Desktop Notifications
// Specification: <b>, <i>, <u>, <a href> and <img>, with XML entities for
// everything else. StyledText understands more tags than that (headings, fonts,
// lists), refuses an unbalanced one, and has no <img>. The body is therefore
// taken apart and rebuilt: the tags the shell shows are kept, balanced; the
// rest is dropped (an <img> leaves its alt text); entities are decoded and the
// characters StyledText treats specially are escaped again.

var NAMED = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'", nbsp: "\u00a0" };

function decode(text) {
    return text.replace(/&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/g, function (whole, name) {
        if (name.charAt(0) === "#") {
            var code = name.charAt(1) === "x" || name.charAt(1) === "X" ? parseInt(name.substring(2), 16) : parseInt(name.substring(1), 10);
            return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : whole;
        }
        return NAMED.hasOwnProperty(name) ? NAMED[name] : whole;
    });
}

function escape(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// A link the shell opens: web and mail only.
function safeLink(href) {
    return /^(https?:\/\/|mailto:)[^\s"'<>]+$/i.test(href);
}

function attribute(tag, name) {
    var match = new RegExp("\\b" + name + "\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')", "i").exec(tag);
    return match === null ? "" : decode(match[1] !== undefined ? match[1] : match[2]);
}

// The body as StyledText.
function body(text) {
    var out = "";
    var open = [];
    var parts = String(text).split(/(<[^<>]*>)/);
    for (var i = 0; i < parts.length; ++i) {
        var part = parts[i];
        if (part === "")
            continue;
        if (part.charAt(0) !== "<" || part.charAt(part.length - 1) !== ">") {
            out += escape(decode(part)).replace(/\r?\n/g, "<br>");
            continue;
        }
        var tag = /^<\s*(\/?)\s*([a-zA-Z][a-zA-Z0-9]*)/.exec(part);
        if (tag === null) {
            out += escape(part);
            continue;
        }
        var closing = tag[1] === "/";
        var name = tag[2].toLowerCase();
        if (name === "b" || name === "i" || name === "u") {
            if (!closing) {
                open.push(name);
                out += "<" + name + ">";
            } else if (open.lastIndexOf(name) >= 0) {
                // Close what was opened after it too, so the nesting stays valid.
                while (open.length > 0) {
                    var top = open.pop();
                    out += "</" + top + ">";
                    if (top === name)
                        break;
                }
            }
        } else if (name === "a") {
            if (!closing) {
                var href = attribute(part, "href");
                if (safeLink(href)) {
                    open.push("a");
                    // StyledText takes the attribute as written, without entities: safeLink
                    // has already refused quotes, angle brackets and spaces.
                    out += "<a href=\"" + href + "\">";
                }
            } else if (open.lastIndexOf("a") >= 0) {
                while (open.length > 0) {
                    var last = open.pop();
                    out += "</" + last + ">";
                    if (last === "a")
                        break;
                }
            }
        } else if (name === "br") {
            out += "<br>";
        } else if (name === "img" && !closing) {
            var alt = attribute(part, "alt");
            if (alt !== "")
                out += escape(alt);
        }
        // Any other tag is dropped; its content stays.
    }
    while (open.length > 0)
        out += "</" + open.pop() + ">";
    return out;
}
