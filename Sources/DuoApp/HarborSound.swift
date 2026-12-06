import AVFoundation

/// Short synthesized arcade cues. The engine is allocated only by the interactive window.
@MainActor
final class HarborSound {
    private let engine=AVAudioEngine()
    private var voices=[AVAudioPlayerNode](),buffers=[AVAudioPCMBuffer](),cursor=0
    init?(){
        guard let format=AVAudioFormat(standardFormatWithSampleRate:22050,channels:1) else{return nil}
        for i in 0..<5 {
            let len=[1700,3400,1100,2100,4800][i]
            guard let b=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(len)),let samples=b.floatChannelData?[0] else{return nil}
            b.frameLength=AVAudioFrameCount(len);var seed:UInt32=74,phase=0.0
            for k in 0..<len{
                let t=Double(k)/Double(len);seed=seed &* 1664525 &+ 1013904223
                let noise=Double(seed>>8)/8388608-1
                let frequency=i==4 ? (t<0.46 ? 440.0:659.25):Double([180,125,244,155][i])*(1-t*0.78)
                phase+=2*Double.pi*frequency/22050
                let wave=i==4 ? sin(phase):sin(phase)*0.56+noise*(1-t)*0.44
                samples[k]=Float(wave*exp(-4*t)*min(1,Double(k)/24)*0.19)
            }
            buffers.append(b)
        }
        for _ in 0..<6{let v=AVAudioPlayerNode();engine.attach(v);engine.connect(v,to:engine.mainMixerNode,format:format);voices.append(v)}
    }
    func play(_ kind:Int,player:Int=0){
        guard buffers.indices.contains(kind) else{return}
        if !engine.isRunning{do{try engine.start()}catch{return}}
        let v=voices[cursor];cursor=(cursor+1)%voices.count
        v.stop();v.pan=player==0 ? -0.2:0.2;v.scheduleBuffer(buffers[kind]);v.play()
    }
    func stop(){for v in voices{v.stop()};engine.stop()}
}
