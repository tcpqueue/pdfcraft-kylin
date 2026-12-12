#!/usr/bin/env python3
"""Exercise local workflows via the packaged CLI. Only synthetic data is written."""

from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile


def make_pdf(path):
    page = b"BT /F1 18 Tf 36 120 Td (Kylin offline PDF test) Tj ET"
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>",
        b"<< /Length %d >>\nstream\n%s\nendstream" % (len(page), page),
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    ]
    body = b"%PDF-1.4\n"
    offsets = []
    for number, obj in enumerate(objects, 1):
        offsets.append(len(body))
        body += b"%d 0 obj\n%s\nendobj\n" % (number, obj)
    index = len(body)
    body += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objects) + 1)
    body += b"".join(b"%010d 00000 n \n" % offset for offset in offsets)
    body += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objects) + 1, index)
    path.write_bytes(body)


cli = str(Path(sys.argv[1]).absolute())
chinese_fixture = Path(sys.argv[2]).absolute() if len(sys.argv) > 2 else None
with tempfile.TemporaryDirectory(prefix="pdfcraft-kylin-test.") as folder:
    root = Path(folder)
    os.chdir(str(root))
    make_pdf(root / "fixture.pdf")

    def run(*args):
        command = subprocess.run([cli, *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                 universal_newlines=True, timeout=180)
        if command.returncode:
            raise RuntimeError("{}: {}\n{}".format(args, command.stdout, command.stderr))
        return command.stdout

    def workflow(name, steps):
        payload = [{"tool": tool, "args": args} for tool, args in steps]
        (root / "workflow.json").write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
        report = json.loads(run("run", "--script", "workflow.json", "--root", str(root), "--report"))
        if isinstance(report, dict):
            if report.get("ok") is False:
                raise RuntimeError("{}: {}".format(name, report))
            results = report.get("results", report.get("steps", []))
        else:
            results = report
        if len(results) != len(steps) or any(step.get("ok") is False or "error" in step for step in results):
            raise RuntimeError("{}: {}".format(name, report))
        print("PASS {}".format(name), flush=True)
        return results

    opened = ("doc_open", {"path": "fixture.pdf"})
    make = lambda tool, **args: (tool, {"doc": 1, **args})
    assert "Kylin offline PDF test" in run("text", "fixture.pdf")
    run("render", "fixture.pdf", "--page", "1", "--out", "raster.png")
    assert (root / "raster.png").read_bytes().startswith(b"\x89PNG")
    run("check", "fixture.pdf", "--timeout", "20", "--json", "check.json")
    assert '"ok"' in (root / "check.json").read_text()
    print("PASS open, text, render, and subprocess check", flush=True)

    run("combine", "fixture.pdf", "fixture.pdf", "--out", "combined.pdf")
    run("edit", "combined.pdf", "--rotate", "1:90", "--title", "Offline title", "--out", "edited.pdf")
    (root / "split").mkdir()
    run("split", "edited.pdf", "--every", "1", "--out-dir", "split")
    assert len(list((root / "split").glob("*.pdf"))) == 2
    assert "Offline title" in run("info", "edited.pdf")
    print("PASS combine, rotate, metadata, and split", flush=True)

    workflow("annotation, bookmark, attachment, form, save and reopen", [
        opened,
        make("comment_add", page=1, type="highlight", find="offline PDF", contents="本地批注"),
        make("comment_list", page=1),
        make("bookmark_add", page=1, title="本地书签"),
        make("bookmark_list"),
        make("attachment_add", path="raster.png"),
        make("form_add_field", page=1, type="text", name="Field1", rect=[25, 145, 140, 175]),
        make("form_fill", values={"Field1": "Local form"}),
        make("form_fields"),
        make("doc_save", path="forms.pdf"),
        ("doc_open", {"path": "forms.pdf"}),
    ])
    workflow("encrypt, save and reopen with password", [
        opened,
        make("doc_protect", open_password="kylin-test-only", permissions_password="test-owner-only"),
        make("doc_save", path="encrypted.pdf"),
        ("doc_open", {"path": "encrypted.pdf", "password": "kylin-test-only"}),
    ])
    workflow("local redaction", [
        opened,
        make("redact_mark", page=1, find="offline"),
        make("redact_apply"),
        make("doc_save", path="redacted.pdf"),
    ])
    assert "offline" not in run("text", "redacted.pdf")
    workflow("print to PDF, compare, accessibility and PDF/A checks", [
        opened,
        make("doc_print", path="printed.pdf"),
        make("accessibility_check"),
        make("pdfa_verify", level="2b"),
        ("doc_open", {"path": "edited.pdf"}),
        make("doc_compare", other=2),
    ])
    workflow("local digital identity, sign and inspect signature", [
        opened,
        ("sign_id_create", {"name": "Offline test identity", "password": "test-identity-only", "path": "fixture.p12"}),
        make("sign_document", id="fixture.p12", password="test-identity-only", out="signed.pdf"),
        ("doc_open", {"path": "signed.pdf"}),
        ("sign_list", {"doc": 2}),
    ])
    (root / "exported").mkdir()
    workflow("image export, DOCX export and PDF optimization", [
        opened,
        make("doc_export_images", folder="exported", format="png"),
        make("doc_export_office", path="exported.docx"),
        make("doc_optimize", path="optimized.pdf"),
    ])
    workflow("built-in OCR and packaged English Tesseract OCR", [
        opened,
        ("ocr_status", {}),
        make("ocr_words", pages=[1], engine="ocrs", language="en", force_ocr=True),
        make("ocr_words", pages=[1], engine="tesseract", language="en", force_ocr=True),
    ])
    if chinese_fixture is not None:
        shutil.copyfile(str(chinese_fixture), str(root / "scan.pdf"))
        workflow("Simplified Chinese OCR to searchable PDF", [
            ("doc_open", {"path": "scan.pdf"}),
            make("ocr_recognize", pages=[1], engine="tesseract", language="zh", force_ocr=True),
            make("doc_save", path="searchable.pdf"),
        ])
        text = run("text", "searchable.pdf")
        assert "中文字符识别测试" in "".join(text.split()), text
