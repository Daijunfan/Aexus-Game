import java.io.*;
import java.nio.file.*;
import java.util.*;
import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.ABC;
import com.jpexs.decompiler.flash.abc.avm2.AVM2ConstantPool;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;

// Instrument real instructions in the original ABC. Preserve branch targets,
// lookupswitch offsets and protected ranges when adding conditional code.
public class LiveABC {
    final String game;
    final ABC abc;
    final AVM2ConstantPool pool;
    final int bits, large;
    int seen;
    LiveABC(String game, ABC abc) {
        this.game=game; this.abc=abc; pool=abc.constants;
        bits=pool.getPublicQnameId("tankClassicLiveBits",true);
        large=pool.getIntId(999999,true);
    }
    static byte[] op(int opcode, int... args) { return new AVM2Instruction(0,opcode,args).getBytes(); }
    static byte[] join(byte[]... a) {
        var out=new ByteArrayOutputStream();
        for(var b:a) out.writeBytes(b);
        return out.toByteArray();
    }
    static byte[] skip(int opcode,byte[] body) {return join(op(opcode,body.length),body);}
    byte[] gate(int flag,byte[] effect) {
        seen |= flag;
        return join(op(0x60,bits),op(0x24,flag),op(0xa8),skip(0x12,effect));
    }
    String name(int index) {
        if(index<=0) return "";
        var m=pool.getMultiname(index);
        return m.name_index<=0?"":pool.getString(m.name_index);
    }
    int member(List<AVM2Instruction> seq,String name) {
        for(var i:seq) if(i.definition.instructionCode==0x66 && name(i.operands[0]).equals(name)) return i.operands[0];
        return pool.getPublicQnameId(name,true);
    }
    static int s24(byte[] b,int p) {return (b[p]&255)|((b[p+1]&255)<<8)|(b[p+2]<<16);}
    static void put24(byte[] b,int p,int v) {b[p]=(byte)v;b[p+1]=(byte)(v>>8);b[p+2]=(byte)(v>>16);}
    byte[] entry(String owner,String method,List<AVM2Instruction> seq) {
        if(game.equals("bubble-tanks-arenas") && owner.equals("_-Bz") && method.equals("loadComplete")) {
            // The optional Armor Games online component has no API when running offline.
            return join(op(0x2c,pool.getStringId("init",true)),op(0xd1),op(0x66,member(seq,"currentTarget")),
                op(0x66,member(seq,"content")),op(0xb4),skip(0x11,op(0x47)));
        }
        if(game.equals("ballistics-big-battle-tanks") && owner.equals("Tank") && method.equals("damage")){
            byte[] cpu=join(op(0xd0),op(0x66,member(seq,"_playerInfo")),op(0x66,member(seq,"cpuControlled")));
            return join(gate(1,join(cpu,skip(0x11,join(op(0x24,0),op(0x48))))),
                gate(4,join(cpu,skip(0x12,join(op(0x2d,pool.getIntId(Integer.MAX_VALUE,true)),op(0xd5))))));
        }
        if(game.equals("bubble-tanks-arenas") && method.equals("Damage") && seq.stream().anyMatch(i->i.definition.instructionCode==0x66 && name(i.operands[0]).equals("intTankLife"))){
            byte[] type=join(op(0xd0),op(0x66,member(seq,"objData")),op(0x66,member(seq,"intType")));
            return join(gate(1,join(type,op(0x24,1),skip(0x14,op(0x47)))),
                gate(4,join(type,op(0x24,3),skip(0x14,join(op(0x2d,large),op(0xd5))))));
        }
        return new byte[0];
    }
    // A compound assignment must read the earned balance even when the shop displays unlimited funds.
    boolean updatesBalance(List<AVM2Instruction> code,int start,int property) {
        for (int j=start+1; j<Math.min(code.size(),start+32); j++) {
            var next=code.get(j);
            int opcode=next.definition.instructionCode;
            if ((opcode>=0x0c && opcode<=0x1b) || opcode==0x47 || opcode==0x48) break;
            if ((opcode==0x61 || opcode==0x68) && next.operands[0]==property) return true;
        }
        return false;
    }
    void method(MethodBody body,String owner,String method) {
        List<AVM2Instruction> seq=body.getCode().code;
        if(seq.isEmpty()) return;
        byte[] raw=body.getCodeBytes();
        var prefix=entry(owner,method,seq);
        var out=new ByteArrayOutputStream();
        var map=new HashMap<Integer,Integer>();
        var branches=new ArrayList<int[]>();
        out.writeBytes(prefix);
        String prev="";
        boolean edited=prefix.length>0;
        for(int j=0;j<seq.size();j++){
            var i=seq.get(j); int at=(int)i.getAddress(), opcode=i.definition.instructionCode;
            map.put(at,out.size());
            int end=j+1<seq.size()?(int)seq.get(j+1).getAddress():raw.length;
            byte[] ins=Arrays.copyOfRange(raw,at,end);
            String field=(opcode==0x66 || opcode==0x61 || opcode==0x68)?name(i.operands[0]):"";
            boolean read=opcode==0x66, write=opcode==0x61||opcode==0x68;
            boolean cash=switch(game){
                case "awesome-tanks-2" -> field.equals("Money") && owner.toLowerCase().contains("upgrade");
                case "ballistics-big-battle-tanks" -> field.equals("score") && owner.contains("UpgradeScreen");
                case "indestructotank-ae" -> field.equals("experienceTotal") && owner.equals("UPGRADEMENU");
                case "bonus-m10-bubble-tanks-td" -> field.equals("BUBBLES") && owner.equals("Main");
                case "bubble-tanks-arenas" -> owner.equals("TankCreatorScreen") && field.equals("value") && Set.of("gunPointsMax","bubblePointsMax").contains(prev);
                default -> false;
            };
            byte[] before={},after={};
            if(cash && read && !updatesBalance(seq,j,i.operands[0])) after=gate(2,join(op(0x29),op(0x2d,large)));
            boolean spend = cash && write && seq.subList(Math.max(0,j-4),j).stream().anyMatch(op ->
                op.definition.instructionCode==0xa1 || op.definition.instructionCode==0xc6);
            if(spend) before=gate(2,join(op(0x29),op(0x2a),op(0x66,i.operands[0])));
            if(game.equals("awesome-tanks-2") && read && owner.equals("playerJeepController") &&
              ((method.equals("BulletHit")&&field.equals("damage")) || (method.equals("processOnFire")&&field.equals("onFireDamage"))))
                after=gate(1,join(op(0x29),op(0x24,0)));
            if(game.equals("awesome-tanks-2") && read && !owner.equals("playerJeepController") && method.equals("BulletHit") && field.equals("damage"))
                after=gate(4,join(op(0x29),op(0x2d,large)));
            if(game.equals("indestructotank-ae") && opcode==0x93 && prev.equals("fuel"))
                after=gate(1,op(0x91)); // Undo the game's decrement on its stack.
            if(game.equals("bonus-m10-bubble-tanks-td") && opcode==0x93 && method.equals("EnemyFinished"))
                after=gate(1,op(0x91));
            if(game.equals("bonus-m10-bubble-tanks-td") && owner.equals("Enemy") && method.equals("Damage") && write && field.equals("life"))
                before=gate(4,join(op(0x29),op(0x24,0)));
            if(before.length+after.length>0) edited=true;
            out.writeBytes(before);
            int pos=out.size();
            if(opcode>=0x0c && opcode<=0x1a)
                branches.add(new int[]{pos+1,pos+4,at+4+s24(ins,1)});
            if(opcode==0x1b){
                branches.add(new int[]{pos+1,pos,at+s24(ins,1)});
                for(int k=ins.length-3;k>=4 && k>=ins.length-3*(i.operands[1]+1);k-=3)
                    branches.add(new int[]{pos+k,pos,at+s24(ins,k)});
            }
            out.writeBytes(ins);out.writeBytes(after);prev=field;
        }
        if(!edited)return;
        map.put(raw.length,out.size());
        var code=out.toByteArray();
        for(var b:branches)put24(code,b[0],map.get(b[2])-b[1]);
        for(var e:body.exceptions){e.start=map.get(e.start);e.end=map.get(e.end);e.target=map.get(e.target);}
        body.max_stack+=4;
        body.setCodeBytes(code);
    }
    void edit() {
        Map<Integer,String[]> names=new HashMap<>();
        for(int i=0;i<abc.instance_info.size();i++){
            var inst=abc.instance_info.get(i);String owner=name(inst.name_index);
            for(var traits:List.of(inst.instance_traits,abc.class_info.get(i).static_traits))
                for(var trait:traits.traits) if(trait instanceof TraitMethodGetterSetter m)
                    names.put(m.method_info,new String[]{owner,name(trait.name_index)});
        }
        for(var b:abc.bodies){var n=names.get(b.method_info);if(n!=null)method(b,n[0],n[1]);}
    }
    public static void main(String[] args)throws Exception{
        var swf=new SWF(Files.newInputStream(Path.of(args[1])),false);
        int idx=0,mask=0;
        for(var tag:swf.getAbcList()){
            var patch=new LiveABC(args[0],tag.getABC());patch.edit();
            if(patch.seen!=0)try(var f=Files.newOutputStream(Path.of(args[2],idx+".abc"))){patch.abc.saveTo(f);}
            mask|=patch.seen;idx++;
        }
        System.out.println(mask);
    }
}
