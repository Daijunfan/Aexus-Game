import java.nio.file.*;
import com.jpexs.decompiler.flash.SWF;
import com.jpexs.decompiler.flash.tags.DoActionTag;
import com.jpexs.decompiler.flash.action.Action;
import com.jpexs.decompiler.flash.action.parser.script.ActionScript2Parser;

public class CompileActions {
    public static void main(String[] args) throws Exception {
        SWF swf = new SWF();
        swf.version = 8;
        var parser = new ActionScript2Parser(swf, new DoActionTag(swf));
        var actions = parser.actionsFromString(Files.readString(Path.of(args[0])), "UTF-8");
        Files.write(Path.of(args[1]), Action.actionsToBytes(actions, true, 8));
    }
}
