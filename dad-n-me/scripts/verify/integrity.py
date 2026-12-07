"""Independently compare release tags and assert only the player HP guard changed."""
import sys, struct, json, hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"swf"))
from movie import ROOT,decode,tags,header_size,actions,ORIGINAL_SHA256
a=(ROOT/"OriginalPlayer/original.swf").read_bytes();b=(ROOT/"OriginalPlayer/god.swf").read_bytes()
assert hashlib.sha256(a).hexdigest()==ORIGINAL_SHA256
aa,bb=map(decode,(a,b));head=header_size(aa);assert aa[:head]==bb[:head]
counts={"sprites":0,"tags":0,"changedActions":0,"changedFunctions":0}
def compare(left,right,owner=0):
    lt=list(tags(left));rt=list(tags(right));assert len(lt)==len(rt)
    for (code,p,_),(c2,q,_) in zip(lt,rt):
        assert code==c2;counts["tags"]+=1
        if code==39:
            counts["sprites"]+=1;assert p[:4]==q[:4]
            compare(p[4:],q[4:],struct.unpack_from("<H",p)[0])
        elif p!=q:
            assert (code,owner)==(12,1741);counts["changedActions"]+=1
            la,ra=list(actions(p)),list(actions(q));assert len(la)==len(ra)
            for (op,h,body,raw),(rp,rh,rbody,rraw) in zip(la,ra):
                if raw==rraw:continue
                assert op==rp==142 and h.startswith(b"f_Damage\0") and h[:-2]==rh[:-2]
                prefix=rbody[:-len(body)]
                assert rbody[len(prefix):]==body
                assert prefix.hex()=="9602000402960700006475646531001c499d02001300"
                assert body[:19].hex()=="96080004020834040208344e96020004050b4f"
                counts["changedFunctions"]+=1
compare(aa[head:],bb[head:]);assert counts["changedActions"]==counts["changedFunctions"]==1
print(json.dumps({**counts,"originalSHA256":hashlib.sha256(a).hexdigest(),"godSHA256":hashlib.sha256(b).hexdigest(),
 "guardBytes":len(bb)-len(aa),"gameplay":"skip first 19 bytes of f_Damage only when the receiver is dude1","ok":True},indent=2))
