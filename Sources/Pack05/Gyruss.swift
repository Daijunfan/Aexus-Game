import Foundation
import OldGamesArcadeCore

private let gyTau = Double.pi * 2

private func gyWrap(_ a: Double) -> Double { atan2(sin(a),cos(a)) }
private func gyScreen(_ a: Double, _ r: Double) -> FlightVector {
    FlightVector(480 + cos(a)*r*1.34, 272 + sin(a)*r)
}
private struct GyFoe {
    let serial: Int
    var angle, depth: Double
    let lane: Int
    var hp: Int
}
private struct GyRay {
    var angle, radius, spin: Double
    var hostile: Bool
}

final class GyrussOrbit: ArcadeGame, ArcadeAudioSource {
    private var synth = FlightSynth()
    func drainAudioEvents() -> [ArcadeTone] { synth.take() }
    private let start: Int
    private var route = 0, wave = 0, clock = 0, launched = 0, eliminated = 0
    private var shipAngle = Double.pi / 2, turnRate = 0.0, orbit = 210.0
    private var hull = 3, immunity = 100, recharge = 0, dual = 0
    private var satellite: Double?
    private var enemies: [GyFoe] = [], rays: [GyRay] = []
    private var fx = FlightFX()
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    private let planets = ["NEPTUNE","URANUS","SATURN"]
    init(_ level: Int) { start = min(3,max(1,level))-1; reset() }
    private func reset() {
        synth = FlightSynth(); route = start; wave = 0; shipAngle = .pi/2; turnRate = 0; orbit = 210
        hull = 3; immunity = 100; dual = 0; recharge = 0; score = 0
        outcome = .playing; fx = FlightFX(); prepare()
    }
    private func prepare() {
        clock = 0; eliminated = 0; launched = 0; satellite = nil; rays = []; enemies = []
        // The first squadron approaches on the player's bearing before breaking into the spiral.
        for n in 0..<3 { release(n,initial:true) }
    }
    private var count: Int { 8+route*2+wave*2 }
    private func release(_ serial: Int, initial: Bool = false) {
        let lane = (serial+wave)%3
        let offset = initial ? Double(serial-1)*0.18 : Double(serial)*2.39996
        let angle = gyWrap(shipAngle + offset)
        enemies.append(GyFoe(serial:serial,angle:angle,depth:initial ? 81+Double(serial)*15 : 21,
                             lane:lane,hp:lane == 2 ? 2 : 1))
        launched += 1
    }
    var stateKey: String {
        let fleet = enemies.map { "\($0.serial).\($0.hp)" }.joined(separator:"/")
        return "\(route).\(wave)|\(Int(shipAngle*100)),\(Int(orbit))|\(hull),\(dual > 0),\(score),\(eliminated)|\(rays.filter { !$0.hostile }.count)|\(fleet)"
    }
    private func collision() {
        guard immunity == 0 else { return }
        synth.note(123,0.24,0.19,3)
        hull -= 1; immunity = 132; dual = 0
        fx.burst(gyScreen(shipAngle,orbit),0xf19573,20)
        if hull == 0 { outcome = .lost }
    }
    private func formation() {
        if clock % 57 == 0 && launched < count { release(launched) }
        for j in enemies.indices {
            let e = enemies[j]
            let d = (0.43 + 0.10*Double(route)) * (0.62+e.depth/195)
            enemies[j].depth += d
            let sign = (e.serial%2 == 0 ? 1.0 : -1.0)
            let swirl: Double
            if e.depth < 112 { swirl = sign*0.012 }
            else if e.lane == 0 { swirl = sign*0.002 }
            else if e.lane == 1 { swirl = 0.008*sin(e.depth*0.06) }
            else { swirl = gyWrap(shipAngle - e.angle)*0.008 }
            enemies[j].angle = gyWrap(e.angle+swirl)
            if e.depth > 73 && e.depth < 154 && (clock+e.serial*17) % (143-route*15) == 0 {
                let drift = min(0.009,max(-0.009,gyWrap(shipAngle-e.angle)*0.013))
                rays.append(GyRay(angle:e.angle,radius:e.depth,spin:drift,hostile:true))
            }
            if abs(e.depth-orbit)<12 && abs(gyWrap(e.angle-shipAngle))*orbit < 17 { collision() }
            if enemies[j].depth > 228 {
                // The ship dives back through the vanishing point and rejoins the squad.
                enemies[j].depth = 20; enemies[j].angle = gyWrap(e.angle + .pi + Double(route)*0.22)
            }
        }
    }
    private func fireAndResolve(_ input: InputFrame) {
        if (input.held.contains(.action) || input.pressed.contains(.action)) && recharge == 0 {
            synth.note(dual > 0 ? 659:440,0.066,0.1,2)
            let bearings: [Double] = dual > 0 ? [-0.055,0.055] : [0]
            for a in bearings { rays.append(GyRay(angle:shipAngle+a,radius:orbit-11,spin:0,hostile:false)) }
            recharge = dual > 0 ? 9 : 12
        }
        for j in rays.indices.reversed() {
            rays[j].angle = gyWrap(rays[j].angle + rays[j].spin)
            rays[j].radius += rays[j].hostile ? 1.45+Double(route)*0.16 : -4.7
            let b = rays[j]
            if b.hostile {
                if abs(b.radius-orbit)<8 && abs(gyWrap(b.angle-shipAngle))*orbit<11 {
                    collision(); rays.remove(at:j)
                } else if b.radius>235 { rays.remove(at:j) }
            } else if let k = enemies.firstIndex(where:{ abs($0.depth-b.radius)<10 && abs(gyWrap($0.angle-b.angle))*max(32,b.radius)<12 }) {
                let e = enemies[k]; enemies[k].hp -= 1
                if enemies[k].hp <= 0 {
                    fx.burst(gyScreen(e.angle,e.depth),e.lane == 2 ? 0xffd56a : 0x8ee8fd)
                    synth.note(196+Double(e.lane*98),0.08,0.13,1)
                    enemies.remove(at:k); score += 120+e.lane*60; eliminated += 1
                    if e.lane == 2 { satellite = e.angle }
                }
                rays.remove(at:j)
            } else if b.radius<16 { rays.remove(at:j) }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        clock += 1; immunity = max(0,immunity-1); recharge = max(0,recharge-1); dual = max(0,dual-1); fx.tick()
        let turn = (input.held.contains(.right) ? 1.0:0.0) - (input.held.contains(.left) ? 1.0:0.0)
        let inner = input.held.contains(.up) || input.held.contains(.alt)
        let targetRadius = inner ? 164.0 : 210.0
        orbit += (targetRadius-orbit)*0.09
        // Right moves to screen right from the starting point at six o'clock.
        turnRate += (-turn*(inner ? 0.034 : 0.023)-turnRate)*0.23
        shipAngle = gyWrap(shipAngle+turnRate)
        formation(); fireAndResolve(input)
        if let a = satellite {
            satellite = gyWrap(a+0.004)
            if abs(gyWrap(shipAngle-a))<0.10 && abs(orbit-165)<16 {
                synth.note(1047,0.21,0.17,1); satellite = nil; dual = 1000; score += 150; fx.burst(gyScreen(shipAngle,orbit),0xffd97b)
            }
        }
        if eliminated == count && outcome == .playing {
            wave += 1; score += 500
            if wave == 2 { route += 1; wave = 0; hull = min(4,hull+1) }
            if route == 3 { outcome = .won } else { prepare() }
        }
    }
    func draw(_ c: Canvas) {
        let r = min(2,route)
        let hue: UInt32 = [UInt32(0x67caff),0x92e0bc,0xeab87e][r]
        c.rect(0,0,960,540,0x080b1f)
        for n in 0..<126 {
            let a = Double(n)*2.39996
            let z = Double((n*43+clock/2)%273) / 273
            let p = gyScreen(a,26+z*z*344), q = gyScreen(a,26+z*z*337)
            c.line(p.x,p.y,q.x,q.y,z > 0.75 ? 1.9 : 1,0xc8d7ff,0.22+0.67*z)
        }
        for n in 0..<80 {
            let a = Double(n)*gyTau/80
            let p = gyScreen(a,210), q = gyScreen(a, n%5 == 0 ? 216:212)
            c.line(p.x,p.y,q.x,q.y,n%5 == 0 ? 2:1,hue,0.43)
        }
        c.circle(480,272,27,0x26324c); c.circle(476,268,22,hue,0.75)
        c.circle(467,262,7,0xe1edf3,0.35)
        if r == 2 { c.line(444,279,516,265,4,0xf0d0a3) }
        for e in enemies {
            let p = gyScreen(e.angle,e.depth), s = 0.35+e.depth/200
            let color: UInt32 = [UInt32(0xff637b),0xa491ff,0xffcf6d][e.lane]
            flightSprite(c,p,e.angle + .pi/2,s,[(-12,8),(-11,-5),(-3,-2),(0,-10),(3,-2),(11,-5),(12,8),(4,4),(0,9),(-4,4)],color)
            c.circle(p.x,p.y,2.4*s,0xfff2d1)
        }
        if let a = satellite {
            let p = gyScreen(a,165)
            flightSprite(c,p,a,1,[(-9,0),(0,-9),(9,0),(0,9)],0xffd65c); c.circle(p.x,p.y,3,0xffffff)
        }
        for b in rays {
            let p = gyScreen(b.angle,b.radius), q = gyScreen(b.angle,b.radius + (b.hostile ? -5:10))
            c.line(p.x,p.y,q.x,q.y,b.hostile ? 3:2.5,b.hostile ? 0xff857e:0x85e9ff)
        }
        if immunity/8%2 == 0 {
            let p = gyScreen(shipAngle,orbit)
            let a = atan2(-sin(shipAngle),-1.34*cos(shipAngle)) + .pi/2
            flightSprite(c,p,a,1,[(-17,13),(-11,-3),(-5,0),(0,-17),(5,0),(11,-3),(17,13),(5,8),(0,12),(-5,8)],0xccedff)
            flightSprite(c,p,a,1,[(-6,8),(0,-11),(6,8),(0,4)],0x3879d1)
        }
        fx.draw(c)
        c.text("GYRUSS",27,22,30,0xf6dfaa); c.text("WARP  /  "+planets[r],29,68,14,hue)
        c.text("SCORE",798,26,13,0x99adc7); c.text("\(score)",798,48,24,0xf6dfaa)
        c.text("SQUAD   \(wave+1) / 2",27,443,15,hue); c.text("SHIPS   \(hull)",27,469,15,0xc4d9e4)
        c.text("左右绕轨 · 上键切入内轨拾取双炮",28,508,14,0x9fb3c9)
        c.text(dual>0 ? "DUAL CANNON" : "PULSE CANNON",776,470,15,dual>0 ? 0xffd65c:hue)
        flightMeter(c,777,499,150,Double(eliminated)/Double(count),hue)
    }
}
