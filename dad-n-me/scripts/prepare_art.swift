import AppKit
let input=URL(fileURLWithPath:CommandLine.arguments[1]),output=URL(fileURLWithPath:CommandLine.arguments[2])
let rep=NSBitmapImageRep(data:try Data(contentsOf:input))!,image=rep.cgImage!
let w=image.width,h=image.height,bytes=w*4
let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:bytes,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
let p=ctx.data!.assumingMemoryBound(to:UInt8.self)
var x0=w,y0=h,x1=0,y1=0
for y in 0..<h {for x in 0..<w where p[y*bytes+x*4+3]>8 {x0=min(x0,x);x1=max(x1,x);y0=min(y0,y);y1=max(y1,y)}}
guard x1>x0,y1>y0 else{fatalError("Empty sprite")}
let cropped=ctx.makeImage()!.cropping(to:CGRect(x:x0,y:y0,width:x1-x0+1,height:y1-y0+1))!
try NSBitmapImageRep(cgImage:cropped).representation(using:.png,properties:[:])!.write(to:output)
print("\(cropped.width)x\(cropped.height)")
