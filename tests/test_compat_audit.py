#!/usr/bin/env python3
"""tools/compat/audit.py against two tiny fixture clients and a fixture addon."""
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools" / "compat"))
import audit  # noqa: E402

DOC = """local T = { Name = "Sys", Type = "System", Namespace = "C_Thing", Functions = {
  { Name = "Same", Type = "Function", Arguments = { { Name = "a", Type = "number" } } },
  { Name = "Grows", Type = "Function", Arguments = { %(grows)s } },
  { Name = "Secret", Type = "Function", %(secret)s },
  %(only)s
}, Events = { { Name = "Pinged", Type = "Event", LiteralName = "THING_PINGED", Payload = { %(payload)s } } } }
APIDocumentation:AddDocumentationTable(T)
"""
ADDON = """local C = C_Thing
C.Same(1); C_Thing.Grows(); C_Thing.Secret(); C_Thing.Gone()
MysteryGlobal()
local f = CreateFrame("Button", nil, UIParent, "PlainTemplate, ForeverTemplate")
f:RegisterEvent("THING_PINGED")
-- C_Thing.InAComment()
"""


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def client(root, forever):
    addons = root / "Interface" / "AddOns"
    write(root / "version.txt", "1.0\n" if forever else "2.0\n")
    arg = '{ Name = "a", Type = "number" }'
    write(addons / "Blizzard_APIDocumentationGenerated" / "ThingDocumentation.lua", DOC % {
        "grows": arg if forever else arg + ', { Name = "b", Type = "number", Nilable = true }',
        "secret": "SecretReturns = false," if forever else "SecretReturns = true,",
        "only": '{ Name = "Gone", Type = "Function" },' if forever else "",
        "payload": ""})
    ui = addons / "Blizzard_UI"
    other = "" if forever else "[AllowLoadGameType camelot]"
    write(ui / "Blizzard_UI.toc", "Plain.xml [LoadIntoEnvironment global]\nForever.xml %s\n" % other)
    write(ui / "Plain.xml", '<Ui><Button name="PlainTemplate" virtual="true"/></Ui>')
    write(ui / "Forever.xml", '<Ui><Button name="ForeverTemplate" virtual="true"/></Ui>')


class CompatAuditTest(unittest.TestCase):
    def test_classification_and_stability(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            client(tmp / "forever", True)
            client(tmp / "retail", False)
            write(tmp / "repo" / "!!!TwichUI" / "a.lua", ADDON)
            report = audit.audit(tmp / "repo", tmp / "forever", tmp / "retail")
            got = {i["name"]: i["class"] for i in report["items"]}
            self.assertEqual(got, {
                "C_Thing.Same": "compatible",
                "C_Thing.Grows": "compatible-with-adapter",
                "C_Thing.Secret": "restricted-or-different",
                "C_Thing.Gone": "unsupported",
                "MysteryGlobal": "needs-runtime-check",
                "CreateFrame": "needs-runtime-check",
                "THING_PINGED": "compatible",
                "PlainTemplate": "compatible",
                "ForeverTemplate": "unsupported",
            })
            self.assertEqual(report["provenance"]["retail"]["version"], "2.0")
            self.assertEqual(report, audit.audit(tmp / "repo", tmp / "forever", tmp / "retail"))
            self.assertIn('"C_Thing.Gone"', audit.probe(report))


if __name__ == "__main__":
    unittest.main()
