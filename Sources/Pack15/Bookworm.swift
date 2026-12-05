import Foundation
import OldGamesArcadeCore

private let bookWords = """
ace act add age ago aid aim air ale all amp and ant any ape apt arc are ark arm art ash ask ate awe awl awn axe aye
bad bag ban bar bat bay bed bee beg bet bib bid big bin bit boa bob bog boo bop bow box boy bra bud bug bum bun bus but buy bye
cab cad cam can cap car cat cob cod cog con coo cop cot cow coy cry cub cud cue cup cur cut
dab dad dam day den dew did die dig dim din dip dog don dot dry dub dud due dug dun duo dye
ear eat ebb eel egg ego elf elk elm emu end eon era ere err eve ewe eye
fad fan far fat fax fed fee fen few fib fig fin fir fit fix flu fly fob foe fog for fox fry fun fur
gab gag gal gap gas gay gel gem get gig gin gnu gob god goo got gum gun gut guy gym
had hag ham has hat hay hem hen her hew hex hey hid him hip his hit hob hog hop hot how hub hue hug hum hut
ice icy ill imp ink inn ion ire irk ism its ivy jab jag jam jar jaw jay jet jig job jog jot joy jug jut
keg ken key kid kin kit lab lad lag lap law lax lay lea led leg lei let lid lie lip lit lob log loo lop lot low lug ly e
mad mag man map mar mat maw may men met mew mid mix mob mod moo mop mow mud mug mum nab nag nap nay net new nib nil nip nod nor not now nub nun nut
oak oar oat odd ode off oft ohm oil old one opt orb ore our out ova owe owl own
pad pal pan pap par pat paw pay pea peg pen pep per pet pew pie pig pin pip pit ply pod pop pot pow pox pry pub pug pun pup put
rag ram ran rap rat raw ray red ref rib rid rig rim rip rob rod roe rot row rub rue rug rum run rut rye
sac sad sag sap sat saw sax say sea see set sew she shy sin sip sir sit six ski sky sly sob sod son sop sow soy spa spy sub sue sum sun sup
tab tad tag tan tap tar tat tax tea tee ten the thy tic tie tin tip toe ton too top tor tot tow toy try tub tug two
urn use van vat vet vex via vie vow wad wag war was wax way web wed wee wet who why wig win wit woe wok won woo wow wry
yak yam yap yaw yea yen yes yet yew yin you zag zap zen zig zip zoo
able ache acid acorn acre aged aide airy alarm album ale alga alien alley alloy aloe also amber amend ample angel angle animal ankle answer apple apply apron aqua arch area arena argue arise armor army array arrow ashen aside atlas atom aunt aura autumn avid away axis axle
baby back badge bake baker bald bale ball balm band bane bang bank banner bare bark barn base basil basin bask bass bath baton beam bean bear beard beast beat beau beck bed bee beech beef been beep beer beet before bell belly belt bend bent berry best beta bias bike bind birch bird birth bite black blade blame blank blast blaze bleak bleat blend bless blimp blind blink bliss block blond blood bloom blot blow blue bluff blunt blur blush boar board boast boat body boil bold bolt bomb bond bone book boom boon boot bore born borrow boss both bough bounce bound bowl brad brag braid brain brake bran branch brand brass brave brawl braid bread break breed breeze brew brick bride bridge brief bright brim bring brink brisk broad broke bronze brook broom broth brow brown brush buck budge bulb bulk bull bump bunch bundle bunk buoy burn burst bury bush busy byte
cabin cable cacao cacti cage cake calf call calm came camel camp canal cane canoe cant cape caper card care cargo carp carry cart carve case cash cast castle cave cedar cell cent chain chair chalk champ chant chaos chap charm chart chase chat cheap cheat check cheek cheer cheese chef cherry chess chest chew chick chief child chill chime chin chip chirp choir choke chord chore chose chow chunk churn cider cigar cinder civic civil clad claim clam clamp clan clang clap clash clasp class claw clay clean clear cleat clef clerk click cliff climb cling clip cloak clock clog clone close cloth cloud clout clove clown club clue clump coal coast coat coax cobra cocoa code coil coin coke cold cole colt coma comb come comet comic comma cook cool coop cope copy coral cord core cork corn corner cost cosy couch cough could count coupe court cove cover crab crack craft crag cram crane crank crash crate crave crawl craze crazy cream creek creep crest crew crib cried crime crimp crisp croak crock crook crop cross crow crowd crown crude cruel crumb crush crust cube cuff cult curb cure curl curry curse curve cusp cute cycle
daisy dale dame damp dance dare dark darn dart dash data date dawn days daze dead deaf deal dear death debt debug deck decor decoy deed deem deep deer defeat defer deft defy degree delay deli delta delve demo dense dent deny depth derby desk dew dial dice died diet digit dill dime dine diner ding dirt disc dish disk ditch dive diver dizzy dock does doff doll dome done doom door dose dote dots doubt dough dove down dozen draft drag drain drake drama drank drape draw drawn dread dream dreary dress drew dried drift drill drink drip drive drone droop drop drove drown drum drunk dryer dual duck duct duel duet duke dull duly dumb dump dune dunk dusk dust duty dwarf dwell dyer
each eager eagle early earn earth ease east easy eave echo edge edit eggs eight eject elder elect elf else ember emit empty enact ender enemy enjoy enter entry envy epic equal equip erase erect erode error erupt essay ether evade even event ever every evict evoke exact exam excel exert exile exist exit expel expo extra
face fact fade fail fair fairy faith fake fall fame famed fang fare farm fast fate fatty fault fauna favor fawn faze fear feast feat feed feel feet fell felt fend fern ferry fest fetch fete feud fever fiber field fiery fifth fifty fight file fill film find fine finer fire firm first fish fist fits five fizz flag flail flair flake flaky flame flank flap flare flash flask flat flaw flax flea fled flee fleet flesh flew flex flick flier flies fling flint flip flit float flock flood floor flora floss flour flow flown fluid fluke flume flung flush flute flux foal foam focal focus foil fold folk fond font food fool foot force ford fore forge fork form fort forth forty forum foul found four fowl foxtrot frail frame frank fraud fray freak free freed freer freeze fresh fret friar fried friend frill frisk fritz frock frog from front frost froth frown froze fruit fuel full fume fund fungi funk funny furl furry fuse fuss fuzzy
gain gait gala gale gall game gamma gang gape garb garden garlic gasp gate gather gave gaze gear geek geese gems gene genre gent germ getup ghost giant giddy gift gild gill gilt girl girth give given glad glade gland glare glass glaze gleam glean glee glen glide glint glitz gloat globe gloom gloss glove glow glue glum gnarl gnash gnaw gnome goal goat goes gold golf gone gong good goods goose gore gorge gosh gown grab grace grade graft grain gram grand grant grape graph grasp grass grate grave gravy gray graze great greed green greet grew grey grid grief grill grim grime grin grind grip gripe grit groan groin groom grope gross group grove grow growl grown grub gruff grunt guard guess guest guide guild guilt guise gulf gull gulp gummy guru gush gust gusty guts
hail hair hale half hall halt halo hand handy hang happy hard hardy hare hark harm harp harsh hash haste hasty hatch hate haul haunt have haven havoc hawk haze hazel hazy head heal heap hear heard heart heat heave heavy hedge heed heel heft hefty heir held help hemp hence herb herd here hero hers hide high hike hill hilly hilt hind hinge hint hire hiss hive hoard hobby hoist hold hole holy home honey honk hood hoof hook hoop hoot hope horn horse hose host hotel hound hour house hover howl huge hulk hull human humid humor hump hunch hung hunk hunt hurl hurry hurt hush husk hymn hype
iamb ibex ibis iced icon idea ideal idle idol igloo image imply inch index inept inert infer ingot inlet inner input inset into intro iron isle issue item ivory
jack jade jail jamb jane jars java jawed jazz jeans jeep jeer jelly jerk jest jets jewel jinx join joint joke jolly jolt judo juice juicy jump jumbo june junk jury just jute
keel keen keep kelp kept kernel kettle kick kiln kilo kilt kind king kink kiosk kiss kite kitten kiwi knee kneel knelt knew knife knight knit knob knock knot know known
lace lack lacy lade laden lady laid lair lake lamb lame lamp lance land lane lank lapel lapse lard large lark larva lash lass last latch late later latex lath latte laud laugh launch lava lawn laws layer laze lazy lead leaf leafy leak lean leap learn lease leash least leave ledge leek leer left lend lens lent leper less lest level lever liar lice lick lido lied liege lieu life lift light like lilac lily limb lime limit limp line linen liner ling link lint lion lips lira lisp list lite liter lithe live lived liver livid load loaf loam loan loath lobby lobe local lock locus lodge loft lofty logic logo logs loin lone long look loom loop loose loot lord lore lose loss lost lotus loud louse lousy love lover lowly loyal luck lucky lull lump lunar lunch lung lunge lure lurk lush lust lute luxe lynx lyric
mace made magic magma maid mail main major make maker male mall malt mama mane mango mania manor many maple maps march mare mark marsh mart mask mason mass mast match mate math mats matte maul maze meal mean meant meat medal media medic meet mega meld mellow melon melt memo mend menu meow mercy mere merge merit merry mesh mess metal meter mice midst might mild mile milk mill mime mimic mind mine miner mini mink minor mint minus mire mirth miser miss mist misty mite mitt mixed moan moat mob model modem mode mods moist mole mold molt mom mood moody moon moor moose moot mope moral more morn morph moss mossy most moth motif motor motto mound mount mourn mouse mouth move mover movie much muck muddy muff mule mull mummy mural murky muse music musk must mute myth
nail naive name nanny nape napkin narrow nasal nasty natal navy near neat neck need needy neon nerd nerve nest nets never news newt next nice niche nick niece night nine ninja ninth node noise noisy nomad none nook noon noose nope norm north nose nosy note novel nudge nude null numb nurse nuts nylon
oaks oars oasis oats obey oboe occur ocean octal odds odor offer often ogre okay olden older olive omen omit once ones onion only onset onto onyx ooze opaque open opera opal optic orbit orca order organ other otter ouch ought ounce ours oust outer oval oven over overt owed owls owner oxen oxide ozone
pace pack pact page paid pail pain paint pair pale palm pals pane panel pang panic pans pants papa paper park part party pass pasta paste past path patio pats pause pave pawn paws pays peace peach peak peal pear pearl peas peat pebble peck pedal peek peel peep peer peg pens penny perch perk perky perm pest pets phase phone photo piano pick piece pier pies piety pigs pike pile pill pilot pine pink pint pipe pitch pith pity pivot pixel pizza place plaid plain plait plan plane plank plant plate play plaza plea plead pleat pledge plod plot plow ploy pluck plug plum plume plump plunder plunge plus plush poach poem poet pogo point poise poke poker polar pole poll polo pond pony pool poor pope poppy porch pore pork port pose posh post pots pouch pound pour pout power prank prawn pray preen prep press prey price prick pride pried prime print prior prism privy prize probe prod proof prop prose proud prove prowl proxy prune psalm puffs puffy pull pulp pulse puma pump punch punk punt pupil puppy pure purge purl purr purse push putt putty pygmy pylon
quack quail quake qualm quart queen query quest queue quick quiet quill quilt quip quirk quit quite quota quote
race rack radar radii radio raft rage raid rail rain raise rake rally ramp ranch rang range rank rant rapid rare rash rasp rate ratio rattle rave raven rays raze razor reach react read ready real realm ream reap rear rearm reason rebel recap recur redo reed reef reek reel refer regal reign reins relax relay relic rely remit renal rend renew rent repay repel reply reset resin rest retch retry reuse revel rhyme ribs rice rich ride rider ridge rife riff rift rigged right rigid rile rill rime rind ring rink rinse riot ripe ripen rise risen risk risky rite rival river rivet road roam roar roast robe robin robot rock rocky rode rodeo rods rogue role roll roman romp roof rook room roomy roost root rope rose rosy rote rotor rots rouge rough round rouse rout route rover rowdy royal ruby ruddy rude ruff rugby ruin rule ruler rumor rump runes rung runs runt rural rush rust rusty ruts
sable sack sacks safe safer saga sage sago said sail saint sake salad sale salsa salt salty same sand sandy sane sang sank sans sap sapling sari sash sass sassy sate satin sauce saucy sauna save savor savvy saws says scab scald scale scalp scam scan scant scapula scar scare scarf scary scat scene scent scoop scoot scope score scorn scour scout scowl scram scrap scrape screw scrub scuba scuff scull sculpt scurry seal seam sear search seas seat sect seed seek seem seen seep seer sees seize self sell semi send sense sent sept serum serve sets setup seven sever sewer sewn sexy shack shade shady shaft shag shake shaky shale shall sham shame shank shape shard share shark sharp shave shawl shear shed sheen sheep sheer sheet shelf shell shift shin shine shiny ship shire shirk shirt shock shod shoe shone shook shoot shop shore shorn short shot shout shove show shown showy shred shrew shrub shrug shut shyly sick side siege sieve sift sigh sight sign silk silky sill silly silo silt silver since sine sinew sing sink sins sip siren sissy site sits sixes sixth sixty size skate sketch skew skid skies skill skim skin skip skirt skit skunk slab slack slain slam slang slant slap slash slate slats slave slay sled sleek sleep sleet slept slew slice slick slid slide slim slime slimy sling slink slip slit slob slog slope slop slot sloth slow slug slum slump slung slur slush slyly smack small smart smash smear smell smelt smile smirk smite smith smock smog smoke smoky smug snack snag snail snake snap snare snarl sneak sneer sniff snip snipe snob snoop snore snort snout snow snowy snub snuff snug soak soap soar sobs soccer sock soda sofa soft soggy soil solar sold sole solid solo solve some sonata song sonic sons soon soot sore sorry sort soul sound soup sour south sown soya space spade span spare spark sparrow sparse spat spate spawn speak spear speck specs sped speed spell spend spent spice spicy spider spied spies spike spill spin spine spiny spire spit spite split spoil spoke spoof spook spool spoon spoor sport spot spout spray spree sprig spring sprint sprout spruce spry spud spun spur spurn spurt squad squat squid stab stack staff stag stage staid stain stair stake stale stalk stall stamp stand stank star stare stark stars start stash state static statue status stay stead steak steal steam steed steel steep steer stem step stern stew stick stiff still stilt sting stink stint stir stock stole stomp stone stony stood stool stoop stop store stork storm story stout stove stow strap straw stray streak stream street strew strict stride strife strike string strip strive stroke strong strum strut stuck stud study stuff stump stung stunk stunt stun style suave subdue such suck sudden suds sued suede suet sugar suit suite sulk sulky sums sung sunk sunny super surf surge surly sushi swab swag swam swamp swan swap swarm swat sway swear sweat sweep sweet swell swept swift swim swine swing swipe swirl swish swiss swoop sword swore sworn swum syrup
table taboo tack taco tact taffy tags tail taken tale tales talk tall tally tame tamp tang tango tank tans tape taper taps tardy tare tarn tarot tarp tart task tassel taste tasty tatter taunt taut tavern taxes taxi taxa teal team tear tears tease tech teddy teem teen teeth tell tempo tempt tend tenet tenor tense tent tenth term terms tern terra terse test tests text thank thaw theft their them theme then there these they thick thief thigh thin thine thing think third thorn those thou thread three threw thrift thrill thrive throat throne through throw thrown thud thug thumb thump thus tick tidal tide tidy tied tier ties tiger tight tile till tilt time timer timid tinny tins tint tiny tips tire tired titan title toad toast today toe toes toffee toga toil token told toll tomb tome tone tongs tonic tons took tool toot topaz topic tops torch tore torn torso toss total tote tots touch tough tour tout town towns toxic toxin toys trace track tract trade trail train trait tram tramp trap trash tray tread treat tree trees trek trend tress triad trial tribe trick tried tries trike trill trim trio trip tripe trite troll tromp troop trope trot trout trove trowel truce truck trudge true truly trump trunk truss trust truth tryout tubby tube tubs tuck tuft tugs tulip tumble tummy tuna tune tuner tunes tunic tunnel turban turf turn turns tusk tutor tutu tux twin twine twirl twist twitch twos type typo tyro
ugly ultra umber under undo undue unfed unfit unify union unit units unite unity until unto unzip upon upper upset urban urge urns used user uses usher usual usurp utter
vacant vague vain vale valet valid valor value valve vamp vane vans vapor vary vase vast vats vault veer vegan veil vein velvet vend venom vent venue verb verge verse very vest veto vets vial vibe vice video view vigil vigor vile villa vine vinyl viola violet viper viral virus visa vise visit vista vital vivid vocal vodka vogue voice void volt vote voter vouch vowed vowel vows voxel
wade wads wafer wage wager wages wagon wags waif wail waist wait wake waken wakes walk wall waltz wand wane want ward ware warm warn warp wars wart wary wash wasp waste watch water watt wave wavy waxen waxes waxy ways weak weal wealth wean wear weary weave webbed webs wedge weds weed weeds week weep weeps weft weigh weight weird weir weld well wells welt went wept were west wets whale wharf what wheat wheel when where whet which while whiff whim whine whiny whip whirl whisk white whiz whole whom whose wick wide widen widow width wield wife wigs wild wile will willow wilt wily wimp wince winch wind windy wine wing wings wink winner wins winter wipe wire wired wires wiry wise wiser wish wisp wispy wist wit witch with wits witty wobbly woke wok wolf wolves woman womb women won wonder wood woods woody wool words word wore work works world worm worn worry worse worst worth would wound wove woven wows wrap wraps wrath wreak wreck wren wrens wrest wretch wring wrist write wrong wrote wryly
yacht yaks yams yank yaps yard yards yarn yawn yawns yeah year yearn yeast yell yells yelp yen yens yeti yield yodel yoga yoke yolk yore yours youth yowl yuck yummy yurt
zany zaps zeal zebra zero zest zeta zinc zing zips zone zones zoom zoos
"""

private struct Leaf {
    var letter: Character
    var burning = false
}

final class LibraryWorm: ArcadeGame {
    private static let lexicon = Set(bookWords.uppercased().split(whereSeparator: { $0.isWhitespace }).map(String.init).filter { $0.count >= 3 })
    private static let letters = Array("EEEEEEEEETTTTTAAAAAAOOOOOIIIIINNNNNSSSSRRRRHHHLLLDDCCUUMMPPGGBBFFYYWKVXZJQ")
    private static let opening = ["BOOK", "LEAF", "FIRE"]
    private static let prefixes: Set<String> = {
        var result = Set<String>()
        for word in lexicon {
            var prefix = ""
            for letter in word {
                prefix.append(letter)
                result.insert(prefix)
            }
        }
        return result
    }()
    private let level: Int
    private var random: UInt32
    private var leaves: [Leaf] = []
    private var path: [Int] = []
    private var cursor = 0
    private var tick = 0
    private var words = 0
    private var hint = ""
    private var recent = "Follow adjacent brass letters"
    private var lastHover: Int?
    private var shuffleCount = 2
    var score = 0
    var outcome = Outcome.playing
    private var goal: Int { [5,7,9][level-1] }
    init(_ difficulty: Int) {
        level = min(3,max(1,difficulty))
        random = UInt32(9161 * level)
        for _ in 0..<49 { leaves.append(Leaf(letter: pick())) }
        let sample = Self.opening[level-1]
        stamp(sample, at: 14)
        stamp("READ", at: 28)
        if level > 1 { leaves[1].burning = true }
        if level == 3 { leaves[24].burning = true }
    }
    private func pick() -> Character {
        random = random &* 1664525 &+ 1013904223
        return Self.letters[Int(random >> 8) % Self.letters.count]
    }
    private func stamp(_ word: String, at i: Int) {
        for (n,ch) in word.enumerated() { leaves[i+n].letter = ch }
    }
    private func center(_ i: Int) -> (Double,Double) {
        let x = i % 7, y = i / 7
        return (114 + Double(x)*58,94 + Double(y)*55 + Double(x%2)*27)
    }
    private func adjacent(_ a: Int, _ b: Int) -> Bool {
        let p = center(a), q = center(b)
        return a != b && hypot(p.0-q.0,p.1-q.1) < 67
    }
    private func hasWord() -> Bool {
        func search(_ i: Int, _ prefix: String, _ used: UInt64) -> Bool {
            let candidate = prefix + String(leaves[i].letter)
            if Self.lexicon.contains(candidate) { return true }
            guard Self.prefixes.contains(candidate) else { return false }
            let visited = used | (UInt64(1) << i)
            for next in leaves.indices where visited & (UInt64(1) << next) == 0 && adjacent(i,next) {
                if search(next,candidate,visited) { return true }
            }
            return false
        }
        return leaves.indices.contains { search($0,"",0) }
    }
    private func seedWord(_ word: String) {
        let width = word.count
        for y in 0..<7 {
            for x in 0...(7-width) {
                let start = y*7+x
                if (start..<(start+width)).allSatisfy({ !leaves[$0].burning }) {
                    stamp(word,at:start)
                    return
                }
            }
        }
        stamp(word,at:0)
    }
    private var spelling: String { String(path.map { leaves[$0].letter }) }
    private func select(_ i: Int) {
        cursor = i
        if path.count >= 2 && path[path.count-2] == i { path.removeLast(); return }
        if path.last == i { submit(); return }
        if path.isEmpty || (path.last.map { adjacent($0,i) } == true && !path.contains(i)) {
            path.append(i); hint = ""
        } else if !path.contains(i) { path = [i]; hint = "" }
    }
    private func submit() {
        let word = spelling
        guard Self.lexicon.contains(word) else { hint = "Choose an English word of 3+ letters"; return }
        let points = word.count * word.count * 10 + path.filter { leaves[$0].burning }.count * 90
        score += points
        words += 1
        recent = word + "  +" + String(points)
        let removed = Set(path)
        for x in 0..<7 {
            var column = (0..<7).map { $0*7+x }.filter { !removed.contains($0) }.map { leaves[$0] }
            while column.count < 7 { column.insert(Leaf(letter: pick()),at:0) }
            for y in 0..<7 { leaves[y*7+x] = column[y] }
        }
        path.removeAll(); hint = ""
        if (42..<49).contains(where: { leaves[$0].burning }) { outcome = .lost; return }
        // Descending order lets neighbouring fires each consume one tile this turn.
        for i in (0..<42).reversed() where leaves[i].burning {
            let fire = leaves[i]
            leaves[i+7] = fire
            leaves[i] = Leaf(letter: pick())
        }
        if (42..<49).contains(where: { leaves[$0].burning }) { outcome = .lost; return }
        if words >= goal { outcome = .won; return }
        if word.count == 3 || words.isMultiple(of: 5-level) { leaves[(words*3+level)%7].burning = true }
        if !hasWord() {
            seedWord("INK")
            hint = "Fresh ink restored a playable word"
        }
    }
    private func shuffle() {
        guard shuffleCount > 0 else { hint = "Both bookmarks used"; return }
        shuffleCount -= 1
        path = []
        for i in leaves.indices where !leaves[i].burning { leaves[i].letter = pick() }
        seedWord(["BIRD","PAGE","WORD"][(level+shuffleCount)%3])
        hint = "A fresh page"
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }; tick = (tick+1)%7200
        let pressed = f.pressed
        if pressed.contains(.alt) { if path.isEmpty { shuffle() } else { path.removeAll() }; return }
        if pressed.contains(.secondary) { submit(); return }
        var x = cursor%7, y = cursor/7
        if pressed.contains(.up) { y = max(0,y-1) }
        if pressed.contains(.down) { y = min(6,y+1) }
        if pressed.contains(.left) { x = max(0,x-1) }
        if pressed.contains(.right) { x = min(6,x+1) }
        cursor = y*7+x
        if pressed.contains(.action) { select(cursor) }
        if pressed.contains(.click) && f.x >= 570 && f.x < 896 {
            if f.y >= 325 && f.y < 367 { submit() }
            if f.y >= 383 && f.y < 425 { shuffle() }
            return
        }
        if f.held.contains(.click) || pressed.contains(.click) {
            let hit = leaves.indices.first { i in let p = center(i); return hypot(f.x-p.0,f.y-p.1)<25 }
            if let hit, pressed.contains(.click) || hit != lastHover { select(hit) }
            lastHover = hit
        } else { lastHover = nil }
    }
    var stateKey: String {
        leaves.map { String($0.letter) + ($0.burning ? "*" : "") }.joined() + "/\(cursor)/\(path)/\(words)/\(shuffleCount)"
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x182623)
        for i in 0..<17 { c.rect(Double(i*60),0,Double(24+i%4*5),540,[0x283830,0x26362f,0x21312d][i%3]) }
        c.rect(51,31,497,473,0x402f22); c.rect(60,39,479,455,0xc19658)
        c.rect(68,46,463,440,0x384937)
        for i in leaves.indices {
            let p = center(i), leaf = leaves[i], active = path.contains(i)
            c.circle(p.0,p.1+3,27,0x202e28)
            c.circle(p.0,p.1,26,active ? 0xffeb9e : 0x9a784d)
            c.circle(p.0,p.1,23,leaf.burning ? 0xc34a28 : active ? 0x88b886 : 0xf1d9a0)
            if leaf.burning { c.circle(p.0+11,p.1-14,4+sin(Double(tick)/9),0xffbe55) }
        }
        for (a,b) in zip(path,path.dropFirst()) { let p = center(a), q = center(b); c.line(p.0,p.1,q.0,q.1,5,0x43734b,0.8) }
        for i in leaves.indices {
            let p = center(i)
            c.text(String(leaves[i].letter),p.0-9,p.1-14,23,0x29372b)
            if cursor == i { c.line(p.0-9,p.1+15,p.0+9,p.1+15,3,0x64512e) }
        }
        c.text("THE READING ROOM",574,53,16,0xcdab72)
        c.text("Bookworm",571,81,43,0xffe8ab)
        c.text("Volume \(level)     Words \(words) / \(goal)",575,154,20,0xa6c8a7)
        c.text("Score   \(score)",575,187,20,0xf1d9a0)
        let label = spelling
        c.text(label.isEmpty ? "..." : String(label.suffix(18)),575,245,min(30,330/Double(max(1,min(18,label.count)))),0xffdc8b)
        c.text(hint.isEmpty ? recent : hint,575,291,15,0xc2d4ba)
        c.rect(570,325,326,42,0x45634a); c.text("Bind word",589,332,20,0xffeac5)
        c.rect(570,383,326,42,0x52483b); c.text("Shuffle   ×\(shuffleCount)",589,390,20,0xedcf9f)
        let urgent = (35..<42).contains { leaves[$0].burning }
        c.text(urgent ? "Last chance: spell with the low fire!" : "Fire descends after each word.",574,461,17,urgent ? 0xffa35c : 0xe7a16d)
        if outcome != .playing { c.rect(53,209,491,71,0x20382c); c.text(outcome == .won ? "Volume complete" : "The shelves caught fire",99,226,28,0xffe6a1) }
    }
}
