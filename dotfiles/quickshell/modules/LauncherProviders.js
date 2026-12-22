.pragma library

var WEB_BANGS = [
    { key: "g",    name: "Google",          glyph: "󰊭", urlTemplate: "https://www.google.com/search?q=%s" },
    { key: "nix",  name: "NixOS Packages",  glyph: "", urlTemplate: "https://search.nixos.org/packages?query=%s" },
    { key: "no",  name: "NixOS Options",   glyph: "", urlTemplate: "https://search.nixos.org/options?query=%s" },
    { key: "wp",  name: "Wikipedia",       glyph: "󰖬", urlTemplate: "https://en.wikipedia.org/w/index.php?search=%s" },
    { key: "r",   name: "Reddit",          glyph: "", urlTemplate: "https://www.reddit.com/search/?q=%s" },
    { key: "imdb", name: "IMDb",            glyph: "", urlTemplate: "https://www.imdb.com/find/?q=%s" }
];

var _bangMap = (function() {
    var m = {};
    for (var i = 0; i < WEB_BANGS.length; i++) {
        m[WEB_BANGS[i].key] = WEB_BANGS[i];
    }
    return m;
})();

function shellQuote(str) {
    return "'" + String(str).replace(/'/g, "'\\''") + "'";
}

function luaLongString(str) {
    var s = String(str);
    var eq = "";
    while (s.indexOf("]" + eq + "]") !== -1 || s.slice(-(eq.length + 1)) === "]" + eq) {
        eq += "=";
    }
    return "[" + eq + "[" + s + "]" + eq + "]";
}

function _isBoundary(str, idx) {
    if (idx === 0) return true;
    var c = str.charAt(idx - 1);
    return c === " " || c === "-" || c === "_" || c === "." || c === "/" || c === ":";
}

function fuzzyScore(text, query) {
    if (!query) return 1;
    if (!text) return 0;
    var t = String(text).toLowerCase();
    var q = String(query).toLowerCase();
    if (t === q) return 1000;
    if (t.indexOf(q) === 0) return 800;

    var subIdx = t.indexOf(q);
    if (subIdx > 0) {
        return _isBoundary(t, subIdx) ? 650 : 500;
    }

    var ti = 0;
    var qi = 0;
    var consecutive = 0;
    var bonus = 0;
    var firstMatch = -1;

    while (ti < t.length && qi < q.length) {
        if (t.charAt(ti) === q.charAt(qi)) {
            if (firstMatch === -1) firstMatch = ti;
            if (_isBoundary(t, ti)) bonus += 25;
            if (consecutive > 0) bonus += 20;
            consecutive++;
            qi++;
        } else {
            consecutive = 0;
        }
        ti++;
    }

    if (qi < q.length) return 0;
    var score = 100 + bonus - Math.min(80, firstMatch * 2) - Math.min(50, Math.floor((t.length - q.length) / 3));
    return Math.max(100, Math.min(350, score));
}

function _joinList(val) {
    if (!val) return "";
    if (typeof val === "string") return val;
    if (val.length !== undefined) {
        var parts = [];
        for (var i = 0; i < val.length; i++) {
            parts.push(String(val[i]));
        }
        return parts.join(" ");
    }
    return "";
}

function scoreDesktopEntry(entry, query) {
    if (!entry || entry.noDisplay === true) return 0;
    if (!query) return 1;

    var fields = [
        { val: entry.name || "", weight: 1.0 },
        { val: entry.genericName || "", weight: 0.7 },
        { val: entry.id || "", weight: 0.65 },
        { val: _joinList(entry.keywords), weight: 0.55 },
        { val: entry.comment || "", weight: 0.45 },
        { val: _joinList(entry.categories), weight: 0.35 }
    ];

    var best = 0;
    for (var i = 0; i < fields.length; i++) {
        var s = fuzzyScore(fields[i].val, query) * fields[i].weight;
        if (s > best) best = s;
    }
    return best;
}

function parseQuery(rawText) {
    var s = String(rawText || "");
    var trimmed = s.replace(/^\s+/, "");
    if (trimmed.length === 0) {
        return { mode: "app", arg: "", bang: null, modeLabel: "", modeIcon: "" };
    }

    var ch = trimmed.charAt(0);
    if (ch === ">" || ch === "!") {
        return { mode: "cmd", arg: trimmed.slice(1).trim(), bang: null, modeLabel: "cmd", modeIcon: "" };
    }
    if (ch === "/" || ch === "~") {
        return { mode: "file", arg: trimmed, bang: null, modeLabel: "files", modeIcon: "󰉋" };
    }
    if (ch === "@") {
        return { mode: "window", arg: trimmed.slice(1).trim(), bang: null, modeLabel: "windows", modeIcon: "󰖯" };
    }
    if (ch === "?") {
        return { mode: "web", arg: trimmed.slice(1).trim(), bang: null, modeLabel: "web", modeIcon: "󰖟" };
    }

    var m = trimmed.match(/^([a-zA-Z]{1,4})\s+(.+)$/);
    if (m) {
        var b = _bangMap[m[1].toLowerCase()];
        if (b) {
            return { mode: "web", arg: m[2].trim(), bang: b, modeLabel: b.key, modeIcon: b.glyph };
        }
    }

    return { mode: "app", arg: trimmed.trim(), bang: null, modeLabel: "", modeIcon: "" };
}

function _makeWebItem(bang, query) {
    return {
        kind: "web",
        title: "Search " + bang.name + ": " + query,
        subtitle: bang.key + " " + query,
        iconSource: "",
        glyph: bang.glyph,
        glyphSize: 18,
        trailingIcon: "󰖟",
        actionData: {
            isHint: false,
            bang: bang.key,
            url: bang.urlTemplate.replace("%s", encodeURIComponent(query))
        }
    };
}

function buildWebItems(arg, bang) {
    var items = [];
    if (!bang && !arg) {
        for (var i = 0; i < WEB_BANGS.length; i++) {
            var b = WEB_BANGS[i];
            items.push({
                kind: "web",
                title: b.name,
                subtitle: b.key + " <query>",
                iconSource: "",
                glyph: b.glyph,
                glyphSize: 18,
                trailingIcon: "󰅂",
                actionData: { isHint: true, bang: b.key, url: "" }
            });
        }
        return items;
    }

    if (bang) {
        items.push(_makeWebItem(bang, arg));
        return items;
    }

    var m = arg.match(/^([a-zA-Z]{1,4})\s+(.+)$/);
    if (m && _bangMap[m[1].toLowerCase()]) {
        items.push(_makeWebItem(_bangMap[m[1].toLowerCase()], m[2].trim()));
        return items;
    }

    for (var j = 0; j < WEB_BANGS.length; j++) {
        items.push(_makeWebItem(WEB_BANGS[j], arg));
    }
    return items;
}

function fileIconFor(path, isDir) {
    if (isDir) return "󰉋";
    var name = String(path || "");
    var dot = name.lastIndexOf(".");
    var ext = dot >= 0 ? name.slice(dot + 1).toLowerCase() : "";
    switch (ext) {
        case "qml": case "js": case "ts": case "nix": case "py": case "rs":
        case "c": case "cpp": case "h": case "go": case "lua": case "sh":
        case "json": case "yaml": case "yml": case "toml":
            return "󰈮";
        case "png": case "jpg": case "jpeg": case "webp": case "svg": case "gif":
            return "󰈟";
        case "pdf":
            return "󰈦";
        case "md": case "txt": case "log":
            return "󰈙";
        case "mp3": case "flac": case "wav": case "ogg": case "opus":
            return "󰈣";
        case "mp4": case "mkv": case "webm": case "mov":
            return "󰈫";
        case "zip": case "tar": case "gz": case "xz": case "7z": case "zst":
            return "󰗄";
        default:
            return "󰈔";
    }
}

function filterCommands(arg, pathBinaries) {
    var cmd = String(arg || "").trim();
    if (!cmd) {
        return [{
            kind: "info",
            title: "Run shell command",
            subtitle: "Enter: run  •  Shift+Enter: terminal",
            iconSource: "",
            glyph: "",
            glyphSize: 18,
            trailingIcon: "",
            actionData: {}
        }];
    }

    var items = [];
    var hasSpace = /\s/.test(cmd);
    var exactBinary = false;
    var matches = [];

    if (!hasSpace && pathBinaries && pathBinaries.length > 0) {
        for (var i = 0; i < pathBinaries.length; i++) {
            var bin = pathBinaries[i];
            if (bin === cmd) {
                exactBinary = true;
                continue;
            }
            var s = fuzzyScore(bin, cmd);
            if (s > 0) {
                matches.push({ bin: bin, score: s });
            }
        }
        matches.sort(function(a, b) {
            return b.score - a.score || a.bin.localeCompare(b.bin);
        });
    }

    items.push({
        kind: "cmd",
        title: cmd,
        subtitle: exactBinary ? "Executable in PATH  •  Shift+Enter: terminal" : "Run command  •  Shift+Enter: terminal",
        iconSource: "",
        glyph: "",
        glyphSize: 18,
        trailingIcon: "󰅂",
        actionData: { cmd: cmd, isCompletion: exactBinary }
    });

    for (var j = 0; j < matches.length && j < 15; j++) {
        items.push({
            kind: "cmd",
            title: matches[j].bin,
            subtitle: "PATH executable  •  Tab: complete",
            iconSource: "",
            glyph: "",
            glyphSize: 18,
            trailingIcon: "󰅂",
            actionData: { cmd: matches[j].bin, isCompletion: true }
        });
    }

    return items;
}
