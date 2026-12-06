import java.io.*;
import java.util.*;
import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.tags.*;
import com.jpexs.decompiler.flash.abc.*;
import com.jpexs.decompiler.flash.abc.types.*;
import com.jpexs.decompiler.flash.abc.types.traits.*;
import com.jpexs.decompiler.flash.abc.avm2.*;
import com.jpexs.decompiler.flash.abc.avm2.instructions.*;

public class Adapt {
    static AVM2Instruction op(int opcode,int... args){return new AVM2Instruction(0,opcode,args);}
    static String name(ABC a,int id){return a.constants.getString(a.constants.getMultiname(id).name_index);}
    static int pkg(ABC a){return a.constants.getNamespaceId(0x16,"",0,true);}
    static int q(ABC a,String s){
        Multiname m=Multiname.createQName(false,a.constants.getStringId(s,true),pkg(a));
        return a.constants.getMultinameId(m,true);
    }
    static void replace(MethodBody b,AVM2Instruction... ops){
        b.exceptions=new ABCException[0]; b.max_stack=Math.max(3,b.max_stack);
        b.setCode(new AVM2Code(new ArrayList<>(List.of(ops)))); b.markOffsets(); b.setModified();
    }
    public static void main(String[] args) throws Exception {
        SWF swf=new SWF(new FileInputStream(args[0]),false);
        SWF helpers=new SWF(new FileInputStream(args[1]),false);
        int edition=Integer.parseInt(args[3]),hooks=0,hazards=0;
        Set<String> fields=Set.of("m_level","m_mainMenu","m_introMenu","m_nodeTree","The_cookie","Translation","pers1","pers2","myContactListener","kongregate","brandingManager");
        for(Tag t: swf.getTags()){
            if (!(t instanceof DoABC2Tag tag)) continue;
            ABC a=tag.getABC(); boolean changed=false;
            for(int idx=0;idx<a.instance_info.size();idx++){
                InstanceInfo klass=a.instance_info.get(idx); String cls=name(a,klass.name_index);
                for(Trait trait:klass.instance_traits.traits){
                    String s=name(a,trait.name_index);
                    if ((cls.equals("Game") || cls.equals("level")) && fields.contains(s)){
                        a.constants.getMultiname(trait.name_index).namespace_index=pkg(a);changed=true;
                    }
                    if(!(trait instanceof TraitMethodGetterSetter method))continue;
                    MethodBody b=a.findBody(method.method_info);if(b==null)continue;
                    if(cls.equals("Game") && s.equals(edition==4?"APISetup":"CreatePreloader")){
                        replace(b,op(0x60,q(a,"TempleBridge")),op(0xd0),op(0x4f,q(a,"install"),1),op(0x47));hooks++;changed=true;
                    }else if(cls.equals("Game") && Set.of("KongAPISetup","postKongStats").contains(s)){
                        replace(b,op(0x47));changed=true;
                    }else if(cls.equals("BrandingManager") && s.equals("getCurrentLanguage")){
                        replace(b,op(0x2c,a.constants.getStringId("en-US",true)),op(0x48));changed=true;
                    }else if(cls.equals("BrandingManager") && s.equals("getLocalizedString")){
                        replace(b,op(0x60,q(a,"TempleBridge")),op(0xd1),op(0x46,q(a,"localized"),1),op(0x48));changed=true;
                    }else if(cls.equals("ContactListener") && s.equals("Add")){
                        AVM2Code c=b.getCode();
                        for(int i=c.code.size()-1;i>=1;i--){
                            var ins=c.code.get(i);
                            if((ins.definition.instructionCode==0x61 || ins.definition.instructionCode==0x68) && Set.of("deadFire","deadWater").contains(name(a,ins.operands[0])) && c.code.get(i-1).definition.instructionCode==0x26){
                                c.replaceInstruction(i-1,op(0x60,q(a,"TempleBridge")),b);
                                c.insertInstruction(i,op(0x66,q(a,"mortal")),b);hazards++;
                            }
                        }
                        b.setModified();changed=true;
                    }
                }
                if(cls.equals("Game") && edition==2){
                    MethodBody b=a.findBody(klass.iinit_index);AVM2Code c=b.getCode();
                    for(int i=c.code.size()-1;i>=0;i--){
                        var v=c.code.get(i);
                        if(v.definition.instructionCode==0x4f && name(a,v.operands[0]).equals("load") && v.operands[1]==1){
                            c.replaceInstruction(i,op(0x29),b);c.insertInstruction(i+1,op(0x29),b);b.setModified();changed=true;
                        }
                    }
                }
                if (cls.equals("MochiServices") || cls.equals("MochiBot")){
                    for(Trait tr:a.class_info.get(idx).static_traits.traits){
                        if(tr instanceof TraitMethodGetterSetter m && Set.of("track","connect").contains(name(a,tr.name_index))){
                            MethodBody b=a.findBody(m.method_info);replace(b,op(0x20),op(0x48));changed=true;
                        }
                    }
                }
            }
            if(changed)tag.setModified(true);
        }
        if(hooks!=1 || hazards!=8)throw new IOException("Unexpected game bytecode: hooks="+hooks+" hazards="+hazards);
        int at=0;while(!(swf.getTags().get(at) instanceof DoABC2Tag))at++;
        for(Tag t:helpers.getTags())if(t instanceof DoABC2Tag)swf.addTag(at++,t);
        try(var out=new FileOutputStream(args[2])){swf.saveTo(out);}
        System.out.println("Edition "+edition+": "+hooks+" startup hook, "+hazards+" verified contact writes");
    }
}
