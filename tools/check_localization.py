#!/usr/bin/env python3
"""Validate Clickety localization files, placeholders, widget strings, and iOS configs."""
import csv
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CSV_LOCALES = ["en", "ja", "de", "zh_Hant", "ko", "sv", "da", "nb", "nl", "es_ES", "es_MX"]
IOS_LOCALES = ["en", "ja", "de", "zh-Hant", "ko", "sv", "da", "nb", "nl", "es", "es-MX"]
PH_CSV = re.compile(r"%[sd]")
PH_IOS = re.compile(r"%\d+\$(?:@|lld|d)")
STR_LINE = re.compile(r'^"((?:\\.|[^"\\])*)"\s*=\s*"((?:\\.|[^"\\])*)"\s*;\s*$')

errors = []

def check_csv():
    path = os.path.join(ROOT, "translations", "strings.csv")
    if not os.path.isfile(path):
        errors.append(f"Missing {path}")
        return
    with open(path, "r", encoding="utf-8", newline="") as f:
        rows = list(csv.reader(f))
    if not rows:
        errors.append("strings.csv is empty")
        return
    header = rows[0]
    expected_header = ["keys"] + CSV_LOCALES
    if header != expected_header:
        errors.append(f"strings.csv header mismatch: {header} != {expected_header}")
        return
    if "ru" in header:
        errors.append("strings.csv must not include Russian (ru)")
    seen = set()
    for idx, row in enumerate(rows[1:], start=2):
        if len(row) != len(expected_header):
            errors.append(f"strings.csv line {idx}: expected {len(expected_header)} cols, got {len(row)}")
            continue
        key = row[0]
        if key in seen:
            errors.append(f"strings.csv duplicate key at line {idx}: {key!r}")
        seen.add(key)
        expected_ph = PH_CSV.findall(key)
        for col_i, loc in enumerate(CSV_LOCALES, start=1):
            val = row[col_i]
            if not val.strip():
                errors.append(f"strings.csv empty value for key={key!r} locale={loc}")
            got_ph = PH_CSV.findall(val)
            if got_ph != expected_ph:
                errors.append(f"strings.csv placeholder mismatch key={key!r} locale={loc}: {got_ph} != {expected_ph}")
            if re.search(r"\bAI\b", val):
                errors.append(f"strings.csv contains 'AI' wording: key={key!r} locale={loc}")
    print(f"OK  translations/strings.csv ({len(seen)} keys x {len(CSV_LOCALES)} locales)")

def parse_strings(path):
    data = {}
    with open(path, "r", encoding="utf-8") as f:
        for idx, raw in enumerate(f, start=1):
            line = raw.strip()
            if not line or line.startswith("//"):
                continue
            m = STR_LINE.match(line)
            if not m:
                errors.append(f"{path}:{idx}: invalid .strings syntax: {line}")
                continue
            k = m.group(1).replace('\\"', '"').replace("\\n", "\n").replace("\\\\", "\\")
            v = m.group(2).replace('\\"', '"').replace("\\n", "\n").replace("\\\\", "\\")
            if k in data:
                errors.append(f"{path}:{idx}: duplicate key {k!r}")
            data[k] = v
    return data

def check_widget():
    base = os.path.join(ROOT, "ios", "widget", "ClicketyWidget")
    ref_keys = None
    ref_ph = {}
    for loc in IOS_LOCALES:
        path = os.path.join(base, f"{loc}.lproj", "Localizable.strings")
        if not os.path.isfile(path):
            errors.append(f"Missing widget strings: {path}")
            continue
        data = parse_strings(path)
        for k, v in data.items():
            if not v.strip():
                errors.append(f"{path}: empty value for {k!r}")
            if re.search(r"\bAI\b", v):
                errors.append(f"{path}: contains 'AI' wording for {k!r}")
        if ref_keys is None:
            ref_keys = set(data.keys())
            ref_ph = {k: PH_IOS.findall(v) for k, v in data.items()}
        else:
            if set(data.keys()) != ref_keys:
                missing = sorted(ref_keys - set(data.keys()))
                extra = sorted(set(data.keys()) - ref_keys)
                errors.append(f"{path}: key mismatch missing={missing} extra={extra}")
            for k in ref_keys & set(data.keys()):
                if PH_IOS.findall(data[k]) != ref_ph[k]:
                    errors.append(f"{path}: placeholder mismatch for {k!r}: {PH_IOS.findall(data[k])} != {ref_ph[k]}")
    if os.path.isdir(os.path.join(base, "ru.lproj")):
        errors.append("Widget must not include ru.lproj")
    print(f"OK  ios/widget/ClicketyWidget/*.lproj/Localizable.strings ({len(IOS_LOCALES)} locales)")

def check_project_godot():
    path = os.path.join(ROOT, "project.godot")
    text = open(path, "r", encoding="utf-8").read()
    for loc in CSV_LOCALES:
        needle = f"res://translations/strings.{loc}.translation"
        if needle not in text:
            errors.append(f"project.godot missing {needle}")
    if "strings.ru.translation" in text:
        errors.append("project.godot must not register Russian")
    print("OK  project.godot locale/translations")

def check_export_presets():
    path = os.path.join(ROOT, "export_presets.cfg")
    text = open(path, "r", encoding="utf-8").read()
    m = re.search(r"<key>CFBundleLocalizations</key><array>(.*?)</array>", text)
    if not m:
        errors.append("export_presets.cfg missing CFBundleLocalizations array")
        return
    found = re.findall(r"<string>([^<]+)</string>", m.group(1))
    if found != IOS_LOCALES:
        errors.append(f"export_presets.cfg CFBundleLocalizations mismatch: {found} != {IOS_LOCALES}")
    print("OK  export_presets.cfg CFBundleLocalizations")

def check_widget_plist():
    path = os.path.join(ROOT, "ios", "widget", "ClicketyWidget", "Info.plist")
    text = open(path, "r", encoding="utf-8").read()
    m = re.search(r"<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>", text, re.S)
    if not m:
        errors.append("widget Info.plist missing CFBundleLocalizations array")
        return
    found = re.findall(r"<string>([^<]+)</string>", m.group(1))
    if found != IOS_LOCALES:
        errors.append(f"widget Info.plist CFBundleLocalizations mismatch: {found} != {IOS_LOCALES}")
    print("OK  ios/widget/ClicketyWidget/Info.plist CFBundleLocalizations")

def main():
    check_csv()
    check_widget()
    check_project_godot()
    check_export_presets()
    check_widget_plist()
    if errors:
        for e in errors:
            print(f"FAIL  {e}", file=sys.stderr)
        sys.exit(1)
    print("LOCALIZATION CHECK: PASS")

if __name__ == "__main__":
    main()
