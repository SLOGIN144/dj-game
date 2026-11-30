"""Builds the guest looks: checks each one, renders its review sheet, writes its GLB and manifest, and rewrites the installer.

blender -b --factory-startup --python tools/models/guests/build_guests.py -- [promoter dancer ...] [--no-render] [--quick]
--quick: only the front and three-quarter views and the silhouette (for design iterations).
Without names it builds every look that exists. A look that fails its gate writes nothing.
"""
import importlib
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402

# Role -> rarity, from the contract (docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md).
RARITY = {
    "promoter": "rare", "dancer": "rare", "skater": "rare", "influencer": "rare",
    "streamer": "epic", "rapper": "epic", "football_star": "epic",
    "movie_star": "legendary", "champion": "legendary", "famous_dj": "legendary",
    "alien": "secret", "robot_dj": "secret", "time_traveller": "secret",
}  # fmt: skip
MODULES = ("rare", "epic", "legendary", "secret")


def builders():
    found = {}
    for name in MODULES:
        if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".py")):
            found.update(importlib.import_module(name).LOOKS)
    return found


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    render = "--no-render" not in args
    quick = "--quick" in args
    roles = [a for a in args if not a.startswith("--")]
    lib.load_proxy()
    made = builders()
    failed = {}
    for role in roles or sorted(made, key=list(RARITY).index):
        rarity = RARITY[role]
        lib.kit.clear()
        lib.stage_body, lib.bloomed, lib.fit_accept = None, False, {}  # a look may dress the stage like its picture (lib.proxy), bloom its sheet, and accept a fit it explains
        made[role](lib, rarity)
        bodies = lib.proxy(**{k: v for k, v in (lib.stage_body or {}).items() if k in ("colours", "face")})
        fails, drawn = lib.check_look(rarity)
        print(f"== {role} ({rarity}): draws {drawn} of {lib.TIERS[rarity]['budget']} tris {'ok' if not fails else 'FAILS:'}")
        for fail in fails:
            print("   " + fail)
        if render:
            lib.sheet(role, rarity, bodies, quick=quick)
            lib.silhouette(role)
        if fails:
            failed[role] = fails
            continue
        lib.export(role, rarity, drawn)
        if render:
            lib.lineup(role, rarity, bodies)
    lib.write_installer()
    print(f"FAILED: {', '.join(failed)}" if failed else "ALL PASSED")


main()
