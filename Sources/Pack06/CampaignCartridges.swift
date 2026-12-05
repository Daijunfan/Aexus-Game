import OldGamesArcadeCore

enum CampaignCartridges {
    static let all: [Cartridge] = [
        Cartridge("pack06-13","防御之旅","Defender's Quest","塔防","点击职业和符阵招募，再点同一符阵强化。方向键左右选择，行动键部署，副键换职业，向上或右键施放群体冰封。", make: { QuestDefense($0) }, demo: { frame in
            switch frame {
            case 2: return InputFrame(pressed:[.click],x:141,y:219)
            case 18: return InputFrame(pressed:[.alt])
            case 34: return InputFrame(pressed:[.click],x:287,y:116)
            case 68: return InputFrame(pressed:[.click],x:287,y:116)
            default: return InputFrame()
            }
        }),
        Cartridge("pack06-14","最后的防线","The Last Stand","塔防","点按瞄准射击，方向键可移动准星，行动键开火，副键换弹。白昼分配搜索和维修工时，向上开始下一夜。", make: { StandDefense($0) }, demo: { frame in
            if (55...115).contains(frame) {
                return InputFrame(held:[.click],x:150+Double(frame-45)*0.7,y:302)
            }
            return InputFrame()
        }),
        Cartridge("pack06-15","机械塔防","Robo Defense","塔防","点击选择机炮、冰塔或防空并布置，原位强化，右键拆除。方向键选格，行动键确认，副键切换。为地面敌军保留通道。", make: { RoboBoard($0) }, demo: { frame in
            switch frame {
            case 2: return InputFrame(pressed:[.action])
            case 19: return InputFrame(pressed:[.right])
            case 36: return InputFrame(pressed:[.alt])
            case 45: return InputFrame(pressed:[.action])
            case 69: return InputFrame(pressed:[.click],x:865,y:395)
            default: return InputFrame()
            }
        })
    ]
}
