#!/usr/bin/env python3
import os, subprocess
from swf_tools import Path, unpack, tags
root=Path(__file__).resolve().parents[1]
work=root/".work"
work.mkdir(exist_ok=True)
hook=work/"fombies-hook.swf"
subprocess.run([os.environ.get("HAXE","haxe"),"-cp",str(root/"scripts/avm2"),"-main","FombiesLive","-swf",str(hook),"-swf-version","11.1","-D","no-traces"],check=True)
parts=[p for k,p in tags(unpack(hook.read_bytes())[2]) if k==82]
assert len(parts)==1
(root/"scripts/avm2/FombiesLive.abc-tag").write_bytes(parts[0])
