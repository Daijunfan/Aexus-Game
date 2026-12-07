import SwiftUI
struct Emblem: View {
    var body: some View {
        Canvas { c, size in
            let scale=min(size.width,size.height)/1024
            c.scaleBy(x:scale,y:scale)
            let tile=Path(roundedRect:CGRect(x:64,y:64,width:896,height:896),cornerRadius:196)
            c.fill(tile,with:.linearGradient(Gradient(colors:[Color(red:0.22,green:0.15,blue:0.17),Color(red:0.085,green:0.091,blue:0.12)]),startPoint:CGPoint(x:100,y:64),endPoint:CGPoint(x:700,y:950)))
            c.stroke(tile,with:.color(.white.opacity(0.23)),lineWidth:9)
            let fire=Color(red:1,green:0.36,blue:0.19),light=Color(red:1,green:0.85,blue:0.56)
            // A taped boxing glove, built from palm, thumb, four knuckles and wrist.
            c.translateBy(x:525,y:500);c.rotate(by:.degrees(-18))
            let palm=Path(roundedRect:CGRect(x:-194,y:-160,width:386,height:355),cornerRadius:100)
            c.fill(palm,with:.linearGradient(Gradient(colors:[light,fire]),startPoint:CGPoint(x:0,y:-150),endPoint:CGPoint(x:20,y:195)))
            for (i,h) in [135,165,153,123].enumerated(){
                let rect=CGRect(x:-192+i*94,y:-100-h,width:100,height:h+109)
                let shape=Path(roundedRect:rect,cornerRadius:45)
                c.fill(shape,with:.linearGradient(Gradient(colors:[light,fire]),startPoint:CGPoint(x:0,y:-260),endPoint:CGPoint(x:0,y:20)))
                c.stroke(shape,with:.color(lacquer),lineWidth:12)
            }
            let thumb=Path(roundedRect:CGRect(x:-240,y:0,width:155,height:166),cornerRadius:63)
            c.fill(thumb,with:.color(fire));c.stroke(thumb,with:.color(lacquer),lineWidth:12)
            let cuff=Path(roundedRect:CGRect(x:-145,y:162,width:286,height:96),cornerRadius:27)
            c.fill(cuff,with:.color(paper));c.stroke(cuff,with:.color(lacquer),lineWidth:12)
            var stitch=Path();stitch.move(to:CGPoint(x:-102,y:212));stitch.addLine(to:CGPoint(x:104,y:212))
            c.stroke(stitch,with:.color(lacquer.opacity(0.65)),lineWidth:10)
        }
    }
}
