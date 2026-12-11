import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
metadata = {}
for name in ("config", "module_config", "device_ui", "channel", "mesh"):
    source = (ROOT / f"third_party/meshtastic/meshtastic/{name}.proto").read_text()
    source = re.sub(r"/\*.*?\*/|//[^\n]*", "", source, flags=re.S)
    stack = []
    cursor = 0
    token = re.compile(r"message\s+(\w+)\s*\{|\{|\}|(?:optional\s+|repeated\s+)?[\w.]+\s+(\w+)\s*=\s*\d+(\s*\[.*?\])?\s*;", re.S)
    for match in token.finditer(source):
        if match.group(1):
            stack.append(match.group(1))
        elif match.group(0) == "{":
            stack.append(None)
        elif match.group(0) == "}":
            if stack:
                stack.pop()
        elif match.group(2):
            options = match.group(3) or ""
            if not options:
                continue
            values = {}
            for key, output in (("label", "label"), ("description", "description"), ("unit", "unit"), ("since_firmware", "sinceFirmware")):
                found = re.search(rf'{key}:\s*("(?:[^"\\]|\\.)*")', options)
                if found:
                    values[output] = json.loads(found[1])
            for key, output in (("min_value", "minimum"), ("max_value", "maximum")):
                found = re.search(rf"{key}:\s*(-?[\d.]+)", options)
                if found:
                    values[output] = float(found[1])
            if re.search(r"deprecated\s*=\s*true", options):
                values["deprecated"] = True
            if values:
                field = re.sub(r"_([a-z])", lambda match: match[1].upper(), match[2])
                message = ".".join(item for item in stack if item)
                metadata[f"{message}.{field}"] = values

encoded = json.dumps(metadata, ensure_ascii=False, indent=2)
encoded = re.sub(r"\btrue\b", "true", encoded)
destination = ROOT / "lib/radio/meshtastic_field_metadata.dart"
destination.write_text("const Map<String, Map<String, Object>> meshtasticFieldMetadata = " + encoded + ";\n")
print(f"Generated metadata for {len(metadata)} fields")
