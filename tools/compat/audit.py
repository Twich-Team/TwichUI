#!/usr/bin/env python3
"""Static compatibility audit: the APIs TwichUI uses, in WoW: Forever against Retail.

    python3 tools/compat/audit.py            # writes docs/compat/report.json and tools/compat/probe.lua
    python3 tools/compat/audit.py --forever DIR --retail DIR --repo DIR

Both DIRs are read-only Blizzard UI source checkouts (version.txt, Interface/AddOns). Needs lua5.1 and luac5.1.
Documentation files are data: they are run in an empty environment. Static comparison does not prove runtime behavior.
See docs/compat/SUMMARY.md.
"""
import argparse
import hashlib
import json
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CLASSES = ("compatible", "compatible-with-adapter", "client-specific", "restricted-or-different",
           "needs-runtime-check", "unsupported")
# How each client answers TOC conditions. "camelot" is Forever; its "mainline" family is shown by entries that have to
# ExcludeLoadGameType camelot from mainline lines.
CLIENTS = {
    "forever": {"types": {"camelot", "mainline"}, "Family": "Mainline", "Game": "Camelot"},
    "retail": {"types": {"standard", "mainline"}, "Family": "Mainline", "Game": "Standard"},
}
SECURE_FILES = [
    "Blizzard_FrameXML/SecureTemplates.lua", "Blizzard_FrameXML/SecureTemplates.xml",
] + ["Blizzard_RestrictedAddOnEnvironment/%s.lua" % n for n in (
    "RestrictedEnvironment", "RestrictedExecution", "RestrictedFrames", "SecureHandlers", "SecureStateDriver",
    "SecureGroupHeaders")]
# Flags that limit what addon code may do or read. SecretArguments describes what may be passed in; on its own it is
# on nearly every function and does not make one restricted.
RESTRICTING = re.compile(r"^(HasRestrictions|IsProtectedFunction|SecretReturns|SecretPayloads|SecretInActivePvPMatch|"
                         r"SecretInChatMessagingLockdown|SecretWhen\w+|SecretReturnsForAspect)$")
STDLIB = set("""_G _VERSION assert collectgarbage error getfenv getmetatable ipairs load loadstring next pairs pcall print
rawequal rawget rawset select setfenv setmetatable tonumber tostring type unpack xpcall coroutine string table math
bit date time difftime LibStub""".split())

LOADER = r'''
local out = {}
local function quote(s) return '"' .. s:gsub('[%c"\\]', function(c) return ('\\u%04x'):format(c:byte()) end) .. '"' end
local function json(v)
    local t = type(v)
    if t == "string" then return quote(v) end
    if t == "number" or t == "boolean" then return tostring(v) end
    if t ~= "table" then return "null" end
    if #v > 0 then
        local p = {} for i = 1, #v do p[i] = json(v[i]) end
        return "[" .. table.concat(p, ",") .. "]"
    end
    local keys, p = {}, {}
    for k in pairs(v) do if type(k) == "string" then keys[#keys + 1] = k end end
    table.sort(keys)
    for i, k in ipairs(keys) do p[i] = quote(k) .. ":" .. json(v[k]) end
    return "{" .. table.concat(p, ",") .. "}"
end
for path in io.lines() do
    local file = assert(io.open(path, "rb"))
    local source = file:read("*a"):gsub("^\239\187\191", "")
    file:close()
    assert(source:byte(1) ~= 27, "bytecode refused: " .. path)
    local proxy
    local function zero() return 0 end
    proxy = function()
        return setmetatable({}, { __index = function() return proxy() end, __add = zero, __sub = zero, __mul = zero })
    end
    local env = setmetatable({ APIDocumentation = { AddDocumentationTable = function(_, t) out[#out + 1] = t end } },
        { __index = function() return proxy() end })
    local chunk = loadstring(source, "doc")
    if chunk then
        setfenv(chunk, env)
        local ok, err = pcall(chunk)
        if not ok then io.stderr:write(path, ": ", tostring(err), "\n") end
    else
        io.stderr:write(path, ": does not parse\n")
    end
end
io.write(json(out))
'''

TOKEN = re.compile(r'''--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[(.*?)\]\2\]|"((?:\\.|[^"\\\n])*)"|'((?:\\.|[^'\\\n])*)'|'''
                   r'''([A-Za-z_]\w*)|(\d[\w.]*)|(\.\.\.|\.\.|[=~<>]=|\S)''', re.S)


def read(path):
    return path.read_text(encoding="utf-8-sig", errors="replace").replace("\r\n", "\n")


def tokens(source):
    """(kind, text, line): kind is 's' string, 'n' name, 'p' punctuation or number. Comments are dropped."""
    out, line, last = [], 1, 0
    for m in TOKEN.finditer(source):
        line += source.count("\n", last, m.start())
        last = m.start()
        if m.group(0).startswith("--"):
            continue
        for group, kind in ((3, "s"), (4, "s"), (5, "s"), (6, "n"), (7, "p"), (8, "p")):
            if m.group(group) is not None:
                out.append((kind, m.group(group), line))
                break
    return out


# ---------------------------------------------------------------- a client's source

def allowed(conditions, client):
    """Evaluate TOC conditions given as (key, value) pairs."""
    for key, value in conditions:
        values = {v.strip().lower() for v in value.split(",")}
        if key == "AllowLoadGameType" and not values & client["types"]:
            return False
        if key == "ExcludeLoadGameType" and values & client["types"]:
            return False
        if key == "AllowLoad" and not values & {"game", "both"}:
            return False
    return True


def child(base, relative):
    """A path the client would load: TOC and XML paths ignore case."""
    path = base
    for part in relative.replace("\\", "/").split("/"):
        if part in ("", "."):
            continue
        if part == "..":
            path = path.parent
            continue
        found = path / part
        if not found.exists() and path.is_dir():
            found = next((p for p in sorted(path.iterdir()) if p.name.lower() == part.lower()), found)
        path = found
    return path


def loaded_files(addons, client):
    """The .lua and .xml files the in-game client loads, by following TOCs and XML includes."""
    seen = []
    done = set()

    def add(path):
        if path in done or not path.is_file():
            return
        done.add(path)
        seen.append(path)
        if path.suffix.lower() == ".xml":
            for m in re.finditer(r'<(?:Script|Include)\s+file\s*=\s*"([^"]+)"', read(path)):
                add(child(path.parent, m.group(1)))

    for folder in sorted(p for p in addons.iterdir() if p.is_dir()):
        tocs = [folder / (folder.name + suffix + ".toc") for suffix in ("_" + client["Game"], "_" + client["Family"], "")]
        toc = next((t for t in tocs if t.is_file()), None)
        if not toc:
            continue
        lines = read(toc).split("\n")
        header = [m.groups() for m in (re.match(r"##\s*(AllowLoad\w*|ExcludeLoad\w*)\s*:\s*([^\[]+)", x) for x in lines) if m]
        if not allowed([(k, v) for k, v in header], client):
            continue
        for line in lines:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            conditions = re.findall(r"\[(AllowLoad\w*|ExcludeLoad\w*)\s+([^\]]+)\]", line)
            name = re.sub(r"\s+\[[^\]]*\]", "", line)   # annotations; [Family] and [Game] are part of the path
            name = name.replace("[Family]", client["Family"]).replace("[Game]", client["Game"])
            if allowed(conditions, client):
                add(child(folder, name))
    return seen


def git_commit(root):
    try:
        return subprocess.run(["git", "-C", str(root), "rev-parse", "HEAD"], capture_output=True, text=True,
                              check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def strip_docs(value):
    if isinstance(value, dict):
        return {k: strip_docs(v) for k, v in value.items() if k != "Documentation"}
    if isinstance(value, list):
        return [strip_docs(v) for v in value]
    return value


def entry(raw):
    """A function or event as compared: arguments, returns, payload, and every other field as a flag."""
    raw = strip_docs(raw)
    out = {k: raw.pop(k, []) or [] for k in ("Arguments", "Returns", "Payload")}
    for key in ("Name", "Type", "LiteralName", "Namespace", "Environment"):
        raw.pop(key, None)
    out["flags"] = raw
    return out


class Client:
    def __init__(self, root, key):
        self.root = Path(root)
        self.addons = self.root / "Interface" / "AddOns"
        version = self.root / "version.txt"
        self.provenance = {"version": read(version).strip() if version.is_file() else "unknown",
                           "commit": git_commit(self.root)}
        self.functions, self.events, self.methods = {}, {}, {}
        self._docs()
        self.defined, self.called, self.templates = {}, set(), {}
        self._source(loaded_files(self.addons, CLIENTS[key]))

    def _docs(self):
        folder = self.addons / "Blizzard_APIDocumentationGenerated"
        paths = "".join("%s\n" % p for p in sorted(folder.glob("*.lua")))
        run = subprocess.run(["lua5.1", "-e", LOADER], input=paths, capture_output=True, text=True, check=True)
        if run.stderr:
            sys.stderr.write(run.stderr)
        for system in json.loads(run.stdout) or []:
            widget = system.get("Type") == "ScriptObject"
            for function in system.get("Functions") or []:
                namespace = function.get("Namespace", system.get("Namespace"))
                if widget:
                    self.methods.setdefault(function["Name"], {})[system.get("Name", "?")] = entry(function)
                else:
                    name = "%s.%s" % (namespace, function["Name"]) if namespace else function["Name"]
                    self.functions[name] = entry(function)
            for event in system.get("Events") or []:
                self.events[event.get("LiteralName", event["Name"])] = entry(event)

    def _source(self, files):
        xml = {}
        for path in files:
            relative = path.relative_to(self.addons).as_posix()
            if relative.startswith("Blizzard_APIDocumentation"):
                continue
            if path.suffix.lower() == ".lua":
                text = re.sub(r"--\[(=*)\[.*?\]\1\]|--[^\n]*", "", read(path), flags=re.S)
                for m in re.finditer(r"^[ \t]*function[ \t]+((?:C_\w+\.)?[A-Za-z_]\w*)[ \t]*\(([^)]*)\)", text, re.M):
                    self._define(m.group(1), relative, re.sub(r"\s", "", m.group(2)))
                for m in re.finditer(r"^((?:C_\w+\.)?[A-Za-z_]\w*)[ \t]*=[ \t]*(?!=)", text, re.M):
                    self._define(m.group(1), relative, None)
                self.called.update(m.group(1) for m in re.finditer(r"(?<![\w.:])((?:C_\w+\.)?[A-Za-z_]\w*)\s*\(", text))
            elif path.suffix.lower() == ".xml":
                try:
                    tree = ET.fromstring(read(path))
                except ET.ParseError:
                    continue
                for node in tree.iter():
                    name = node.get("name")
                    if name and (node.get("virtual") == "true" or node.get("intrinsic") == "true"):
                        for part in node.iter():
                            part.tag = part.tag.split("}")[-1]
                        node.tail = None
                        text = re.sub(r">\s+<", "><", ET.tostring(node, encoding="unicode").strip())
                        xml[name] = (relative, text, [i.strip() for i in (node.get("inherits") or "").split(",") if i.strip()])
        self.templates = xml

    def _define(self, name, relative, params):
        deprecated = relative.startswith("Blizzard_Deprecated")
        old = self.defined.get(name)
        if old is None or (old["deprecated"] and not deprecated):
            self.defined[name] = {"file": relative, "params": params, "deprecated": deprecated}

    def chain(self, name, seen=None):
        """A template and everything it inherits, as {template: digest}."""
        seen = {} if seen is None else seen
        if name in self.templates and name not in seen:
            _, text, parents = self.templates[name]
            seen[name] = hashlib.sha1(text.encode()).hexdigest()[:12]
            for parent in parents:
                self.chain(parent, seen)
        return seen


# ---------------------------------------------------------------- TwichUI

def addon_files(repo):
    folders = [p for p in repo.iterdir() if p.is_dir() and (p.name == "!!!TwichUI" or p.name.startswith("TwichUI_"))]
    return sorted(f for folder in folders for f in folder.rglob("*.lua") if "tests" not in f.parts and f.name != "ProbeList.lua")


def global_access(path):
    run = subprocess.run(["luac5.1", "-p", "-l", str(path)], capture_output=True, text=True)
    if run.returncode:
        sys.stderr.write(run.stderr)
    reads, writes = set(), set()
    for m in re.finditer(r"\t(GETGLOBAL|SETGLOBAL)\s.*?;\s+(\S+)", run.stdout):
        (reads if m.group(1) == "GETGLOBAL" else writes).add(m.group(2))
    return reads, writes


def call_arguments(toks, start):
    """Top-level arguments of the call whose '(' is at toks[start], each a list of tokens."""
    depth, args = 0, [[]]
    for tok in toks[start:]:
        if tok[0] == "p" and tok[1] in "([{":
            depth += 1
            if depth == 1:
                continue
        elif tok[0] == "p" and tok[1] in ")]}":
            depth -= 1
            if depth == 0:
                break
        elif tok[0] == "p" and tok[1] == "," and depth == 1:
            args.append([])
            continue
        args[-1].append(tok)
    return args


def scan(repo, forever, retail):
    """{(kind, name): {file: first line}} for everything TwichUI refers to."""
    files = addon_files(repo)
    access = {f: global_access(f) for f in files}
    own = set().union(*[w for _, w in access.values()]) if files else set()
    documented = set(forever.functions) | set(retail.functions)
    events = set(forever.events) | set(retail.events)
    methods = set(forever.methods) | set(retail.methods)
    known = documented | set(forever.defined) | set(retail.defined)
    uses, called, candidates = {}, set(), {}
    for path in files:
        relative = path.relative_to(repo).as_posix()
        toks = tokens(read(path))

        def use(kind, name, line):
            uses.setdefault((kind, name), {}).setdefault(relative, line)

        def at(i):
            return toks[i] if 0 <= i < len(toks) else ("", "", 0)

        aliases = {at(i)[1]: at(i + 2)[1] for i in range(len(toks))
                   if at(i - 1)[1] == "local" and at(i + 1)[1] == "=" and at(i + 2)[1].startswith("C_")
                   and at(i + 3)[1] not in (".", "[", "and", "or", "(")}
        reads = access[path][0]
        dynamic = set()
        for i, (kind, text, line) in enumerate(toks):
            before, after = at(i - 1), at(i + 1)
            if kind == "s":
                if text in events:
                    use("event", text, line)
                elif re.fullmatch(r"C_\w+\.\w+", text):
                    use("function", text, line)
                continue
            if kind != "n":
                continue
            field = before[1] in (".", ":")
            if text in ("RegisterEvent", "RegisterUnitEvent") and after[1] == "(":
                first = call_arguments(toks, i + 1)[0]
                if len(first) == 1 and first[0][0] == "s":
                    use("event", first[0][1], line)
            if text == "CreateFrame" and after[1] == "(":
                args = call_arguments(toks, i + 1)
                if len(args) >= 4 and len(args[3]) == 1 and args[3][0][0] == "s":
                    for template in args[3][0][1].split(","):
                        if template.strip():
                            use("template", template.strip(), line)
            if before[1] == ":" and after[1] == "(" and text in methods:
                use("method", text, line)
            namespace = text if text.startswith("C_") else aliases.get(text)
            if namespace and not field:
                if after[1] == "." and at(i + 2)[0] == "n":
                    member = "%s.%s" % (namespace, at(i + 2)[1])
                    # A short alias name is often reused for something else: through one, only real members count.
                    if text.startswith("C_") or member in known or member in forever.called or member in retail.called:
                        use("function", member, line)
                elif after[1] == "[":
                    dynamic.add(namespace)
            if not field and text in reads and text not in own and text not in STDLIB and not text.startswith("C_"):
                candidates.setdefault(text, {}).setdefault(relative, line)
                if after[1] in ("(", "{") or after[0] == "s":
                    called.add(text)
        for namespace in dynamic:   # C_Foo[name]: take the strings in this file that name its functions
            for kind, text, line in toks:
                if kind == "s" and "%s.%s" % (namespace, text) in documented:
                    use("function", "%s.%s" % (namespace, text), line)
    for name, where in candidates.items():
        if name in called or name in known:
            # A table or frame assigned at file scope is "defined" too; only functions belong here.
            if name in called or name in documented or any(
                    c.defined.get(name, {}).get("params") is not None for c in (forever, retail)):
                uses.setdefault(("function", name), {}).update(where)
    return uses


# ---------------------------------------------------------------- comparison

def extends(short, long):
    """Whether `long` only adds optional values to the end of `short`."""
    return long[:len(short)] == short and all(v.get("Nilable") or "Default" in v for v in long[len(short):])


def compare_entry(a, b):
    restrictions = sorted(k for k in set(a["flags"]) | set(b["flags"]) if RESTRICTING.match(k))
    if a == b:
        if restrictions:
            return "restricted-or-different", "same in both, but restricted: " + ", ".join(restrictions)
        return "compatible", "documented identically"
    changed = sorted(k for k in set(a["flags"]) | set(b["flags"]) if a["flags"].get(k) != b["flags"].get(k))
    parts = [k for k in ("Arguments", "Returns", "Payload") if a[k] != b[k]]
    if not changed and all(extends(a[k], b[k]) or extends(b[k], a[k]) for k in parts):
        return "compatible-with-adapter", "optional values added: " + ", ".join(parts)
    return "restricted-or-different", "differs in " + ", ".join(parts + changed)


def classify_function(name, forever, retail):
    a, b = forever.functions.get(name), retail.functions.get(name)
    if a and b:
        return compare_entry(a, b)
    have, evidence = [], []
    for label, client in (("Forever", forever), ("Retail", retail)):
        definition = client.defined.get(name)
        if name in client.functions:
            have.append("documented")
        elif definition and not definition["deprecated"]:
            have.append("defined")
        elif definition:
            have.append("deprecated")
        elif name in client.called:
            have.append("called")
        else:
            have.append(None)
        evidence.append("%s: %s" % (label, have[-1] or "not found"))
    reason = "; ".join(evidence)
    f, r = have
    if f and r:
        if "deprecated" in have:
            return "compatible-with-adapter", reason + " (deprecation fallback, loaded only with loadDeprecationFallbacks)"
        x, y = forever.defined.get(name), retail.defined.get(name)
        if x and y and x["params"] != y["params"]:
            return "compatible-with-adapter", reason + "; parameters differ"
        return "compatible", reason
    if not f and not r:
        return "needs-runtime-check", "not documented, defined or called in either source tree"
    if f in ("documented", "defined"):
        return "unsupported", reason
    if r in ("documented", "defined"):
        return "client-specific", reason
    return "needs-runtime-check", reason


def classify_event(name, forever, retail):
    a, b = forever.events.get(name), retail.events.get(name)
    if a and b:
        return compare_entry(a, b)
    if a:
        return "unsupported", "documented in Forever only"
    if b:
        return "client-specific", "documented in Retail only"
    return "needs-runtime-check", "not documented in either client"


def classify_template(name, forever, retail):
    a, b = forever.chain(name), retail.chain(name)
    if a and b:
        differ = sorted(k for k in set(a) | set(b) if a.get(k) != b.get(k))
        if differ:
            return "restricted-or-different", "XML differs: " + ", ".join(differ)
        return "compatible", "XML identical, inherited templates included (mixin Lua not compared)"
    if a:
        return "unsupported", "defined in Forever only"
    if b:
        return "client-specific", "defined in Retail only"
    return "needs-runtime-check", "no XML definition loaded by either client"


def classify_method(name, forever, retail):
    a, b = forever.methods.get(name, {}), retail.methods.get(name, {})
    if a == b:
        return "compatible", "documented identically (%s)" % ", ".join(sorted(a))
    differ = sorted(k for k in set(a) | set(b) if a.get(k) != b.get(k))
    if not set(a) & set(b):
        return "needs-runtime-check", "documented on different objects: " + ", ".join(differ)
    shared = [compare_entry(a[k], b[k])[0] for k in set(a) & set(b) if a[k] != b[k]]
    label = "compatible-with-adapter" if all(s == "compatible-with-adapter" for s in shared) else "restricted-or-different"
    return label, "differs on %s (the receiver's type is not known statically)" % ", ".join(differ)


def flags_of(kind, name, client):
    if kind == "function":
        return client.functions.get(name, {}).get("flags")
    if kind == "event":
        return client.events.get(name, {}).get("flags")
    if kind == "method":
        merged = {}
        for found in client.methods.get(name, {}).values():
            merged.update(found["flags"])
        return merged
    return None


def digest(path):
    return hashlib.sha256(read(path).encode()).hexdigest()[:16] if path.is_file() else None


def audit(repo, forever_root, retail_root):
    repo = Path(repo)
    forever, retail = Client(forever_root, "forever"), Client(retail_root, "retail")
    classify = {"function": classify_function, "event": classify_event, "template": classify_template,
                "method": classify_method}
    items = []
    for (kind, name), where in sorted(scan(repo, forever, retail).items()):
        label, reason = classify[kind](name, forever, retail)
        item = {"kind": kind, "name": name, "class": label, "reason": reason,
                "files": {f: n for f, n in sorted(where.items()) if "/libs/" not in f},
                "lib_files": {f: n for f, n in sorted(where.items()) if "/libs/" in f}}
        if label == "compatible":   # who uses it matters only where something can go wrong
            del item["files"], item["lib_files"]
        for side, client in (("forever", forever), ("retail", retail)):
            flags = flags_of(kind, name, client)
            if flags:
                item[side + "_flags"] = flags
        items.append(item)
    secure = {}
    for relative in SECURE_FILES:
        a, b = digest(forever.addons / relative), digest(retail.addons / relative)
        secure[relative] = "identical" if a and a == b else "missing" if not (a and b) else "differs"
    counts = {}
    for item in items:
        by = counts.setdefault(item["kind"], {c: 0 for c in CLASSES})
        by[item["class"]] += 1
    return {"note": "Static comparison of source and documentation; it does not prove runtime behavior.",
            "provenance": {"forever": forever.provenance, "retail": retail.provenance},
            "counts": counts, "secure_files": secure, "items": items}


def probe(report):
    lua = ["-- Generated by tools/compat/audit.py. Names for an in-game probe to check with type(); data only.", "return {"]
    for key, kind in (("functions", "function"), ("events", "event"), ("templates", "template")):
        lua.append("    %s = {" % key)
        lua += ['        "%s",' % i["name"] for i in report["items"]
                if i["kind"] == kind and re.fullmatch(r"[\w.]+", i["name"])]
        lua.append("    },")
    return "\n".join(lua + ["}"]) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--repo", default=REPO, type=Path)
    parser.add_argument("--forever", default=REPO.parent / "wow-ui-source", type=Path)
    parser.add_argument("--retail", default=REPO.parent / "wow-ui-retail", type=Path)
    args = parser.parse_args()
    report = audit(args.repo, args.forever, args.retail)
    out = args.repo / "docs" / "compat"
    out.mkdir(parents=True, exist_ok=True)
    (out / "report.json").write_text(json.dumps(report, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    (args.repo / "tools" / "compat").mkdir(parents=True, exist_ok=True)
    names = probe(report)
    (args.repo / "tools" / "compat" / "probe.lua").write_text(names, encoding="utf-8")
    lab = args.repo / "TwichUI_DeveloperLab" / "observatory"
    if lab.is_dir():   # the same names, for the in-game probe (/tui dev probe)
        (lab / "ProbeList.lua").write_text(names.replace("return {", "TwichUI.DevLab.Observatory.ProbeList = {", 1), encoding="utf-8")
    for kind, by in sorted(report["counts"].items()):
        print(kind, " ".join("%s=%d" % (c, n) for c, n in by.items() if n))


if __name__ == "__main__":
    main()
