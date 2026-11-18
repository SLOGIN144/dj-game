"""Turns the console text of measure_r15.luau into tools/models/guests/r15_proxy.json.

py tools/models/guests/collect_proxy.py <saved console text file>
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def main(path):
    chunks = {}
    with open(path, encoding="utf-8", errors="replace") as file:
        for line in file:
            found = re.search(r"RIGJSON (\S+) (\d+)/(\d+) (.*)$", line.rstrip("\r\n"))
            if found:
                chunks.setdefault(found[1], {})[int(found[2])] = (int(found[3]), found[4])
    if "default" not in chunks:
        sys.exit("no RIGJSON lines for 'default' in " + path)
    rigs, bad = {}, []
    for label, parts in sorted(chunks.items()):
        total = next(iter(parts.values()))[0]
        missing = [i for i in range(1, total + 1) if i not in parts]
        if missing:
            bad.append(f"{label}: missing chunks {missing} of {total}")
            continue
        rig = json.loads("".join(parts[i][1] for i in range(1, total + 1)))
        full = (
            len(rig["parts"]) == 16
            and len(rig["joints"]) == 15
            and all(n in rig["attachments"] for n in ("HatAttachment", "BodyFrontAttachment", "LeftShoulderAttachment", "RightGripAttachment", "LeftFootAttachment"))
        )
        if not full:
            bad.append(f"{label}: not a full R15 rig (16 parts, 15 joints, the sockets the looks use)")
            continue
        rigs[label] = rig
    print(f"{len(rigs)} bodies read (the default and {len(rigs) - 1} guest looks; the game has 20)")
    if bad or len(rigs) != 21:
        sys.exit("measure again: " + "; ".join(bad or ["expected the default and 20 guest looks"]))
    with open(os.path.join(HERE, "r15_proxy.json"), "w", encoding="utf-8") as file:
        json.dump(rigs, file, indent=1, sort_keys=True)
    print("wrote r15_proxy.json")


main(sys.argv[1])
