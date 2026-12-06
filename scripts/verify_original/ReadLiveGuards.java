import java.nio.file.Files;
import java.nio.file.Path;
import java.util.TreeSet;
import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;

/** Read scalar damage, cost and fuel gates from the shipped game ABC for VM regression. */
public class ReadLiveGuards {
    public static void main(String[] args) throws Exception {
        var swf = new SWF(Files.newInputStream(Path.of(args[0])), false);
        var results = new TreeSet<String>();
        for (var tag : swf.getAbcList()) {
            var abc = tag.getABC();
            var pool = abc.constants;
            for (var body : abc.bodies) {
                var code = body.getCode().code;
                for (int i=0; i+4<code.size(); i++) {
                    var head = code.get(i);
                    if (head.definition.instructionCode != 0x60) continue;
                    var name = pool.getMultiname(head.operands[0]);
                    if (name.name_index<=0 || !pool.getString(name.name_index).equals("tankClassicLiveBits")) continue;
                    if (code.get(i+1).definition.instructionCode!=0x24 || code.get(i+2).definition.instructionCode!=0xa8) continue;
                    var branch = code.get(i+3);
                    if (branch.definition.instructionCode!=0x12) continue;
                    long end = branch.getAddress()+4+branch.operands[0];
                    int bit=code.get(i+1).operands[0];
                    var first=code.get(i+4);
                    if (first.definition.instructionCode==0x91 && first.getAddress()+1==end)
                        results.add(bit+" increment 1");
                    if (first.definition.instructionCode!=0x29 || i+5>=code.size()) continue;
                    AVM2Instruction value=code.get(i+5);
                    if (value.getAddress()+value.getBytes().length!=end) continue;
                    if (value.definition.instructionCode==0x24) results.add(bit+" pushbyte "+value.operands[0]);
                    if (value.definition.instructionCode==0x2d) results.add(bit+" pushint "+pool.getInt(value.operands[0]));
                }
            }
        }
        for (var result: results) System.out.println(result);
    }
}
