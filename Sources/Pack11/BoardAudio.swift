import OldGamesArcadeCore

extension BoardGame: ArcadeAudioSource {
    func drainAudioEvents()->[ArcadeTone] {
        defer {tones.removeAll(keepingCapacity:true)}
        return tones
    }
    func strike(_ move:Move,_ previous:[Int]) {
        let k=board.kind
        let register:[Double]=[392,493.88,196,261.63,329.63,220,659.25,146.83,440,174.61,293.66,369.99,246.94,311.13,783.99]
        let pitch=register[k],amount=changedCells.count
        tones.removeAll(keepingCapacity:true)
        if k==14 {
            let struck=board.hits[board.side==1 ? 1:0][move.a]==2
            tones.append(ArcadeTone(struck ? 113:pitch,struck ? 0.20:0.11,0.11,struck ? 3:0))
            if struck {tones.append(ArcadeTone(57,0.30,0.10,1))}
        } else if k==10 {
            let seeds=previous[move.a]
            for f in 0..<min(seeds,4) {tones.append(ArcadeTone(pitch*Double(f+2),0.024+Double(f)*0.02,0.042,1))}
        } else if [4,6,7,8,11].contains(k) {
            let harmonic=1.0+Double(min(amount,6))*0.05
            tones.append(ArcadeTone(pitch,0.075,0.10,1))
            tones.append(ArcadeTone(pitch*harmonic*2.0,0.055,0.06,0))
        } else {
            let force=move.b>=0 && previous[move.b] != 0 || (k==1 && amount>1)
            tones.append(ArcadeTone(pitch,force ? 0.11:0.05,0.13,1))
            tones.append(ArcadeTone(pitch*2.63,0.028,force ? 0.085:0.043,3))
        }
        if board.result != 0 {
            let end=board.result==1 ? 1.5:board.result==2 ? 1.25:0.75
            tones.append(ArcadeTone(pitch*end,0.27,0.12,0))
        }
    }
}
