'use strict';

// Operate in stage coordinates. Floor scrolling moves the player and enemies
// together, so use their current separation for aiming.
function targetFor(s) {
    const candidates = [];
    for (let slot = 1; slot <= 5; slot++) {
        const id = 'e' + slot;
        const x = s[id + 'x'], y = s[id + 'y'];
        // A civilian in a scripted idle pose can receive the first hit
        // before the original AI sets its alive flag (e.g. wave 5.1).
        const pose = s[id + 'pose'];
        const passive = pose >= 46 && s[id + 'hp'] > 0;
        if (!Number.isFinite(x) || !Number.isFinite(y) || (!passive && (x < -120 || x > 720)) ||
            y < -50 || y > 600 || s[id + 'visible'] === false ||
            (s[id + 'alive'] === false && !passive) || pose === 43 ||
            s[id + 'hp'] <= 0 || s.n === 0) continue;
        // These two street actors keep their old alive flag while waiting
        // for the first hit. Their HP trigger releases the opposite actor.
        const waitingAtClub = s.level === 18.1 && s[id + 'hp'] === 30 &&
            ((slot === 4 && pose === 49) || (slot === 2 && pose === 51));
        candidates.push({ x, y, slot, passive: passive && (!s[id + 'alive'] || waitingAtClub) });
    }
    if (s.level >= 19 && s.level <= 20.2 && [3, 25].includes(s.truckpose) && Number.isFinite(s.truckx) &&
        s.trucky > 30 && s.trucky < 540 && s.truckpose > 1 &&
        s.truckx > -180 && s.truckx < 780) {
        candidates.push({ x: s.truckx, y: s.trucky, truck: true });
    }
    const cost = t => Math.abs(t.x - s.x) + 1.4 * Math.abs(t.y - s.y);
    return candidates.sort((a, b) => cost(a) - cost(b))[0];
}

class Fighter {
    constructor() {
        this.beat = 0;
        this.lastFace = 1;
        this.freeWalk = 0;
        this.backFromEdge = false;
        this.flankSide = 0;
    }
    keys(s) {
        if (s.pause === 3 || s.pose === 59 || s.hp <= 0 ||
            !Number.isFinite(s.x) || !Number.isFinite(s.y)) return [];
        // Once the driver boards, the truck loops through two lanes separated
        // by 100 stage pixels. Its top-lane stop is near x=200. Wait on the
        // rear side of that stop and keep jabbing through the stationary pages.
        const upperTruck = [3, 5, 25, 27].includes(s.truckpose);
        const lowerTruck = [4, 6, 26, 28].includes(s.truckpose);
        if (s.level === 20.2 && Number.isFinite(s.trucky) && (upperTruck || lowerTruck)) {
            const upperY = s.trucky - (lowerTruck ? 100 : 0);
            const relativeY = s.y - upperY;
            const offset = 18 - relativeY;
            const releasedLoad = (this.truckPose === 25 && s.truckpose === 3) ||
                (this.truckPose === 26 && s.truckpose === 4);
            this.truckTicks = this.truckPose === s.truckpose ? this.truckTicks + 1 : 1;
            this.truckPose = s.truckpose;
            // The driver drops a separate object at the player's feet when
            // restarting. Its clip hits on frames 9–12 even on the other lane.
            if (releasedLoad) {
                this.dodgeLeft = 8;
                this.dodgeLane = relativeY + (s.y < 399 ? 40 : -40);
            }
            if (this.dodgeLeft > 0) {
                this.dodgeLeft--;
                const delta = this.dodgeLane - relativeY;
                return Math.abs(delta) <= 5 ? [] : [delta > 0 ? 'ArrowDown' : 'ArrowUp'];
            }
            const keys = [];
            if (Math.abs(offset) > 3) keys.push(offset > 0 ? 'ArrowDown' : 'ArrowUp');
            if (s.x < 375) keys.push('ArrowRight');
            else if (s.x > 428 || [1,3,5,7,39,41].includes(s.pose)) keys.push('ArrowLeft');
            const stopAttacking = s.truckpose === 25 && this.truckTicks >= 8;
            if (!stopAttacking && Math.abs(offset) < 5 && upperTruck && s.truckx < s.x + 40 &&
                Math.abs(s.truckx - s.x) < 348) {
                if (this.beat++ % 2 === 0) keys.push([11,12].includes(s.pose) ? 's' : 'a');
            }
            return keys;
        }
        const target = targetFor(s);
        if (!target) {
            // The camera cannot scroll once the player's bounds touch the edge.
            // Step inward until the original right-block sensor has cleared.
            if (s.right && s.rightblock) this.backFromEdge = true;
            if (this.backFromEdge && s.x > 465) return ['ArrowLeft'];
            this.backFromEdge = false;
            const route = [s.level, s.x, s.bg1x, s.bg1frame].join('/');
            this.blockedTicks = this.lastRoute === route ? (this.blockedTicks || 0) + 1 : 0;
            this.lastRoute = route;
            // Benches and street props can undo horizontal movement even
            // when the stage boundary flag is clear. Walk around the prop.
            if (this.blockedTicks >= 14 && !this.sideSteps) {
                this.sideSteps = 12;
                this.routeLaneKey = s.y < 360 ? 'ArrowDown' : 'ArrowUp';
                this.blockedTicks = 0;
            }
            if (this.sideSteps > 0) {
                this.sideSteps--;
                return [this.routeLaneKey, 'ArrowRight'];
            }
            this.lastFace = 1;
            this.freeWalk++;
            // A second tap starts a run. Hold the direction afterwards.
            return this.freeWalk === 2 ? [] : ['ArrowRight'];
        }
        this.freeWalk = 0;
        const dx = target.x - s.x, dy = target.y - s.y;
        // Track damage, not attack animation. Stationary NPCs and armed
        // enemies can use different hit areas even when they share a slot.
        const hitSignature = [s.scene, s.level, target.slot, s['e' + target.slot + 'hp']].join('/');
        if (this.hitSignature !== hitSignature || Math.abs(dx) > 200) {
            this.hitSignature = hitSignature;
            this.dryTicks = 0;
        }
        this.dryTicks = (this.dryTicks || 0) + 1;
        const closeIn = target.passive || this.dryTicks > 34;
        // The pipe attack on wave 3.1 covers the player's foot shadow on
        // the enemy's lane. A near-side offset leaves room to jab its body.
        const pipe = s.level === 3.1 && target.slot === 4;
        const idealGap = closeIn ? 32 : target.truck ? 205 : s.level >= 3 ? 85 : 65;
        const face = Math.abs(dx) < 7 ? this.lastFace : Math.sign(dx);
        const direction = face > 0 ? 'ArrowRight' : 'ArrowLeft';
        const keys = [];
        // Across open ground ranged foes can chain-hit a player who runs
        // straight towards them. Approach on a parallel lane and turn in late.
        if (Math.abs(dx) > 145 && !target.truck) {
            if (!this.flankSide) this.flankSide = s.y < 330 ? 1 : -1;
            const laneDelta = dy + this.flankSide * 50;
            if (Math.abs(laneDelta) > 9) keys.push(laneDelta > 0 ? 'ArrowDown' : 'ArrowUp');
        } else {
            this.flankSide = 0;
            const laneDelta = dy - (closeIn ? 0 : target.y > 311 ? 17 : -17);
            if (Math.abs(laneDelta) > (closeIn || pipe ? 3 : 7)) keys.push(laneDelta > 0 ? 'ArrowDown' : 'ArrowUp');
        }
        // All directional punch/kick and idle pages use odd=right, even=left.
        if ([1,2,5,6,7,8,11,12,13,14,39,40,41,42].includes(s.pose)) {
            this.lastFace = s.pose % 2 ? 1 : -1;
        }
        if ((this.lastFace !== face && (s.pose <= 4 || [7,8,39,40,41,42].includes(s.pose))) ||
            Math.abs(dx) > idealGap) {
            keys.push(direction);
            this.lastFace = face;
        }
        if (Math.abs(dx) <= (target.truck ? 255 : s.level >= 3 ? 155 : 116) && Math.abs(dy) < 25) {
            // Leave real release frames so the next attack can latch.
            if (closeIn && (Math.abs(dy) > 7 || Math.abs(dx) > 72) && this.dryTicks % 24 < 12) {
                // Attacking here would keep putting the player back in a
                // stationary punch pose before the corrective step completes.
                if (Math.abs(dy) > 7) return [dy > 0 ? 'ArrowDown' : 'ArrowUp'];
                return keys;
            }
            if (this.beat % 2 === 0) {
                const spit = s.level >= 3 && [11, 12].includes(s.pose);
                keys.push(closeIn ? (this.beat % 8 < 4 ? 'a' : 's') : spit ? 's' : 'a');
            }
            this.beat++;
        } else {
            this.beat = 0;
        }
        return keys;
    }
}

module.exports = { Fighter, combatRevision: 10 };
