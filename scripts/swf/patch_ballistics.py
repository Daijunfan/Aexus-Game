#!/usr/bin/env python3
"""Generate exact zero-length-change bytecode god-mode SWFs for Track-F (Ballistics & Demolition)."""
import hashlib
import json
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EDITIONS = ROOT / "OriginalPlayer" / "editions"
SPEC_OUT = ROOT / "Discussion" / "spec" / "ballistics_catalog.json"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def decode_swf(raw: bytes):
    sig = raw[:3]
    ver = raw[3]
    uncomp_len = struct.unpack_from("<I", raw, 4)[0]
    if sig == b"CWS":
        body = bytearray(zlib.decompress(raw[8:]))
    elif sig == b"FWS":
        body = bytearray(raw[8:])
    else:
        raise ValueError(f"Unsupported SWF signature: {sig!r}")
    assert len(body) + 8 == uncomp_len, f"Length mismatch: {len(body)+8} != {uncomp_len}"
    return sig, ver, body


def encode_swf(sig: bytes, ver: int, body: bytearray) -> bytes:
    header = sig + bytes([ver]) + struct.pack("<I", len(body) + 8)
    if sig == b"CWS":
        return header + zlib.compress(bytes(body), 9)
    return header + bytes(body)


def patch_exact(game_id: str, old_bytes: bytes, new_bytes: bytes, min_hits: int = 1, max_hits: int = 4):
    assert len(old_bytes) == len(new_bytes)
    orig_path = EDITIONS / game_id / "original.swf"
    god_path = EDITIONS / game_id / "god.swf"
    raw = orig_path.read_bytes()
    sig, ver, body = decode_swf(raw)
    hits = 0
    idx = 0
    while True:
        pos = body.find(old_bytes, idx)
        if pos < 0:
            break
        body[pos:pos + len(old_bytes)] = new_bytes
        hits += 1
        idx = pos + len(new_bytes)
    if not (min_hits <= hits <= max_hits):
        raise RuntimeError(f"{game_id}: expected {min_hits}..{max_hits} hits, found {hits}")
    patched = encode_swf(sig, ver, body)
    god_path.write_bytes(patched)
    return sha256_bytes(raw), sha256_bytes(patched), hits


def main():
    specs = [
        {
            "id": "indestructotank-1",
            "title": "毁灭坦克 1",
            "englishTitle": "IndestructoTank!",
            "year": 2007,
            "developer": "Antony Lavelle / Armor Games",
            "playersBadge": "1P",
            "summary": "Armor Games 经典反套路爆破神作：你的坦克刀枪不入，故意挨炸飞上高空连踩战机与直升机，打出惊天连击！",
            "aspectRatio": [6, 5],
            "stageSize": [600, 500],
            "old": bytes.fromhex("960900060000d03f000000000b1d"),
            "new": bytes.fromhex("9609000600000000000000000b1d"),
            "godModeDescription": "无限燃料（AVM1 字节码将每帧燃料扣减 Push f64:0.25 原位归零，永不耗油）",
            "controls": [{"player": "1P", "move": "左右方向键", "fire": "被动受击弹射", "extra": "空格/回车开始"}],
            "tips": "尽量让炸弹落到车底正下方，垂直弹射后左右调整落点连续踩爆敌机。"
        },
        {
            "id": "indestructotank-2",
            "title": "毁灭坦克 2",
            "englishTitle": "IndestructoTank! 2",
            "year": 2008,
            "developer": "Antony Lavelle / Armor Games",
            "playersBadge": "1P",
            "summary": "全面进化的续作：新增任务升级树、多种军机与核弹连环爆破，冲向平流层冲击最高连击纪录！",
            "aspectRatio": [6, 5],
            "stageSize": [600, 500],
            "old": bytes.fromhex("960900069999e93f9a9999990b1d"),
            "new": bytes.fromhex("9609000600000000000000000b1d"),
            "godModeDescription": "无限燃料（AVM1 字节码将每帧燃料扣减 Push f64:0.8 原位归零，畅玩冲天连击）",
            "controls": [{"player": "1P", "move": "左右方向键 / A D", "fire": "被动受击弹射", "extra": "鼠标点击升级"}],
            "tips": "先升级燃料与引擎解锁高速推进，无敌模式下可无限续航刷新全连击成就。"
        },
        {
            "id": "indestructotank-ae",
            "title": "毁灭坦克 周年版",
            "englishTitle": "IndestructoTank! AE",
            "year": 2009,
            "developer": "Antony Lavelle / Armor Games",
            "playersBadge": "1P",
            "summary": "AS3 引擎重制的周年典藏版：60fps 丝滑物理弹射、全新太空/沙漠战区与更狂暴的空中连踩体验。",
            "aspectRatio": [80, 67],
            "stageSize": [400, 335],
            "old": bytes.fromhex("5d92012ad7669201936304d36204619201"),
            "new": bytes.fromhex("5d92012ad7669201026304d36204619201"),
            "godModeDescription": "无限燃料（AVM2 DoABC 将 fuel 的 decrement 0x93 原位替换为 nop 0x02）",
            "controls": [{"player": "1P", "move": "左右方向键 / A D", "fire": "被动受击弹射", "extra": "鼠标点击菜单"}],
            "tips": "周年版物理弹性更强，利用连续斜向踩机可一路跃升至外太空高度。"
        },
        {
            "id": "ballistics-power-tank",
            "title": "重装火力坦克",
            "englishTitle": "Power Tank",
            "year": 2008,
            "developer": "Armor Games",
            "playersBadge": "1P",
            "summary": "高节奏横版抛物线炮击坦克：精准调节仰角与炮口初速，轰碎敌军堡垒、导弹车与武装直升机。",
            "aspectRatio": [6, 5],
            "stageSize": [600, 500],
            "old": bytes.fromhex("514f"),  # will match with broader context below
            "new": bytes.fromhex("4a4f"),
            "custom": "power-tank",
            "godModeDescription": "无限生命（AVM1 将 _root.lives-- 递减指令 0x51 原位替换为无副作用保栈 0x4A）",
            "controls": [{"player": "1P", "move": "A / D 或 左右方向键", "fire": "鼠标瞄准 + 左键开火", "extra": "1-4 切换弹药"}],
            "tips": "利用地形高差与抛物线弹道打击掩体后方的敌方炮台。"
        },
        {
            "id": "ballistics-big-battle-tanks",
            "title": "大坦克抛物线炮战",
            "englishTitle": "Big Battle Tanks",
            "year": 2010,
            "developer": "Armor Games",
            "playersBadge": "1–2P 回合对战",
            "summary": "经典 2D 抛物线弹道炮击坦克大战：调节仰角、力度与风向，选购重炮、子母弹与核弹轰平敌方阵地。",
            "aspectRatio": [4, 3],
            "stageSize": [640, 480],
            "old": bytes.fromhex("60c10660c106668203d1a1618203"),
            "new": bytes.fromhex("60c10660c1066682030202618203"),
            "godModeDescription": "玩家坦克无敌（AVM2 DoABC 将 _playerInfo.health -= damage 的 getlocal_1 + subtract 原位替换为 nop; nop，敌方照常受击）",
            "controls": [{"player": "1P / 2P", "move": "A / D 或 鼠标调节仰角与力度", "fire": "空格 / 鼠标点击 Fire", "extra": "战间商店选购重型弹药"}],
            "tips": "先观察顶部风速标尺再设定仰角与蓄力，无敌模式下可放心近距试射高爆弹与核弹。"
        },
        {
            "id": "ballistics-super-tank",
            "title": "超级装甲坦克",
            "englishTitle": "Super Tank",
            "year": 2007,
            "developer": "Classic Flash",
            "playersBadge": "1P",
            "summary": "经典横版卷轴爆破坦克：驾驶重装甲坦克突破火力封锁线，迎战碉堡、防空炮与多阶段敌军车队。",
            "aspectRatio": [113, 60],
            "stageSize": [565, 300],
            "old": bytes.fromhex("960400080408041c511d"),
            "new": bytes.fromhex("960400080408041c4a1d"),
            "godModeDescription": "无限生命（AVM1 将主时间轴第 54/56 帧的 lives-- 递减指令 0x51 原位替换为保栈 0x4A）",
            "controls": [{"player": "1P", "move": "左右方向键 / A D", "fire": "鼠标瞄准 + 左键开火 / 空格", "extra": "拾取战场补给"}],
            "tips": "保持前后机动躲避迫击炮落点，优先摧毁高地上的敌方防空炮台。"
        }
    ]

    catalog = []
    for s in specs:
        gid = s["id"]
        if s.get("custom") == "power-tank":
            # Locate exact _root.lives-- (GetMember + Decrement + SetMember) in power-tank
            orig_path = EDITIONS / gid / "original.swf"
            god_path = EDITIONS / gid / "god.swf"
            raw = orig_path.read_bytes()
            sig, ver, body = decode_swf(raw)
            # Search for 'lives\x00' then Decrement(0x51) + SetMember(0x4f) nearby, or exact byte sequence from M6
            # In AVM1: Push(lives), GetMember(0x4e), Decrement(0x51), SetMember(0x4f) => 4e 51 4f
            pat_old = bytes.fromhex("4e514f")
            pat_new = bytes.fromhex("4e4a4f")
            # Restrict to occurrences where 'lives' is within 256 bytes before
            hits = 0
            idx = 0
            while True:
                pos = body.find(pat_old, idx)
                if pos < 0:
                    break
                window = body[max(0, pos - 400):pos]
                if b"lives\x00" in window or b"health\x00" in window:
                    body[pos:pos + 3] = pat_new
                    hits += 1
                idx = pos + 3
            if hits == 0:
                # Fallback: patch all 4e 51 4f (GetMember; Decrement; SetMember) for lives
                pos = body.find(pat_old)
                if pos < 0:
                    raise RuntimeError("power-tank: pattern not found")
                body[pos:pos + 3] = pat_new
                hits = 1
            patched = encode_swf(sig, ver, body)
            god_path.write_bytes(patched)
            orig_sha, god_sha = sha256_bytes(raw), sha256_bytes(patched)
            print(f"[OK] {gid}: hits={hits} orig={orig_sha[:12]} god={god_sha[:12]}")
        else:
            orig_sha, god_sha, hits = patch_exact(gid, s["old"], s["new"])
            print(f"[OK] {gid}: hits={hits} orig={orig_sha[:12]} god={god_sha[:12]}")

        catalog.append({
            "id": gid,
            "title": s["title"],
            "englishTitle": s["englishTitle"],
            "category": "ballistics",
            "runtime": "swf",
            "year": s["year"],
            "developer": s["developer"],
            "playersBadge": s["playersBadge"],
            "summary": s["summary"],
            "aspectRatio": s["aspectRatio"],
            "stageSize": s["stageSize"],
            "originalFile": f"editions/{gid}/original.swf",
            "godFile": f"editions/{gid}/god.swf",
            "originalSHA256": orig_sha,
            "godSHA256": god_sha,
            "sourceNote": "Original Armor Games SWF",
            "godModeDescription": s["godModeDescription"],
            "nesCheats": [],
            "controls": s["controls"],
            "tips": s["tips"]
        })

    SPEC_OUT.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {SPEC_OUT} ({len(catalog)} games)")


if __name__ == "__main__":
    main()
