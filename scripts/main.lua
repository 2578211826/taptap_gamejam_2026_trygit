-- ============================================================================
-- 末日生存者 - 回合制生存小游戏
-- 玩法: 每回合面对随机事件，使用道具存活10回合即为胜利
-- ============================================================================

local UI = require("urhox-libs/UI")
local Video = require("urhox-libs/Video")

-- ============================================================================
-- 游戏数据
-- ============================================================================
local STATE = {
    hp = 100,
    maxHp = 100,
    energy = 50,
    maxEnergy = 100,
    shield = 0,        -- 护盾值
    turn = 0,
    maxTurn = 10,
    phase = "intro",   -- intro / menu / play / event / gameover / win
    eventText = "",
    inventory = {},    -- 背包道具
    eventQueue = nil,  -- 当前事件
}

-- 道具定义（使用用户上传的图片）
local ITEMS = {
    { id = "food",     name = "食物",     icon = "image/食物.png",     desc = "+30 HP",          effect = function() heal(30) end },
    { id = "plasma",   name = "应急血浆", icon = "image/应急血浆.png", desc = "+50 HP",          effect = function() heal(50) end },
    { id = "energy",   name = "能量药剂", icon = "image/能量药剂.png", desc = "+40 能量",        effect = function() addEnergy(40) end },
    { id = "smoke",    name = "烟雾弹",   icon = "image/烟雾弹.png",   desc = "闪避本次攻击",    effect = function() dodge() end },
    { id = "spray",    name = "寄生喷雾", icon = "image/寄生喷雾.png", desc = "对敌人造成40伤害", effect = function() counterAttack(40) end },
    { id = "trap",     name = "陷阱",     icon = "image/陷阱.png",     desc = "+20 护盾",        effect = function() addShield(20) end },
}

-- 事件定义
local EVENTS = {
    { text = "一只变异怪物从废墟中冲出!", type = "attack", damage = 25 },
    { text = "你踩到了地雷陷阱!", type = "attack", damage = 20 },
    { text = "一群变异鼠向你袭来!", type = "attack", damage = 30 },
    { text = "毒雾扩散，空气变得刺鼻!", type = "attack", damage = 15 },
    { text = "你在废墟中发现了补给箱!", type = "loot", items = 2 },
    { text = "一个友善的幸存者分享了物资。", type = "loot", items = 1 },
    { text = "暴风雨来了，你找到了庇护所休息。", type = "rest", heal = 15 },
    { text = "你发现了一个安全的营地。", type = "rest", heal = 20 },
}

-- ============================================================================
-- 游戏逻辑
-- ============================================================================
local uiRoot_ = nil

function heal(amount)
    STATE.hp = math.min(STATE.maxHp, STATE.hp + amount)
end

function addEnergy(amount)
    STATE.energy = math.min(STATE.maxEnergy, STATE.energy + amount)
end

function addShield(amount)
    STATE.shield = STATE.shield + amount
end

function dodge()
    STATE.eventQueue = nil -- 清除伤害
    STATE.eventText = STATE.eventText .. "\n你使用烟雾弹闪避了攻击!"
end

function counterAttack(dmg)
    STATE.eventQueue = nil
    STATE.eventText = STATE.eventText .. "\n你喷射寄生喷雾，击退了敌人! (-" .. dmg .. ")"
end

function giveRandomItem()
    local item = ITEMS[math.random(1, #ITEMS)]
    table.insert(STATE.inventory, { id = item.id, name = item.name, icon = item.icon, desc = item.desc, effect = item.effect })
end

function startGame()
    STATE.hp = 100
    STATE.energy = 50
    STATE.shield = 0
    STATE.turn = 0
    STATE.phase = "play"
    STATE.eventText = ""
    STATE.inventory = {}
    -- 初始给 3 个随机道具
    for i = 1, 3 do
        giveRandomItem()
    end
    nextTurn()
end

function nextTurn()
    STATE.turn = STATE.turn + 1
    if STATE.turn > STATE.maxTurn then
        STATE.phase = "win"
        refreshUI()
        return
    end
    -- 消耗能量
    STATE.energy = STATE.energy - 10
    if STATE.energy < 0 then
        STATE.hp = STATE.hp + STATE.energy -- 能量不足扣血
        STATE.energy = 0
    end
    -- 随机事件
    local event = EVENTS[math.random(1, #EVENTS)]
    STATE.eventText = "【第 " .. STATE.turn .. "/" .. STATE.maxTurn .. " 回合】\n" .. event.text
    if event.type == "attack" then
        STATE.eventQueue = event
    elseif event.type == "loot" then
        STATE.eventQueue = nil
        for i = 1, event.items do giveRandomItem() end
        STATE.eventText = STATE.eventText .. "\n获得了 " .. event.items .. " 个道具!"
    elseif event.type == "rest" then
        STATE.eventQueue = nil
        heal(event.heal)
        STATE.eventText = STATE.eventText .. "\n恢复了 " .. event.heal .. " HP。"
    end
    STATE.phase = "event"
    refreshUI()
end

function resolveEvent()
    -- 如果还有未处理的攻击事件
    if STATE.eventQueue then
        local dmg = STATE.eventQueue.damage
        -- 护盾先吸收
        if STATE.shield > 0 then
            local absorbed = math.min(STATE.shield, dmg)
            STATE.shield = STATE.shield - absorbed
            dmg = dmg - absorbed
        end
        STATE.hp = STATE.hp - dmg
    end
    STATE.eventQueue = nil
    if STATE.hp <= 0 then
        STATE.hp = 0
        STATE.phase = "gameover"
    else
        STATE.phase = "play"
    end
    refreshUI()
end

function useItem(index)
    if index < 1 or index > #STATE.inventory then return end
    local item = STATE.inventory[index]
    item.effect()
    table.remove(STATE.inventory, index)
    refreshUI()
end

-- ============================================================================
-- UI
-- ============================================================================

function Start()
    graphics.windowTitle = "末日生存者"
    UI.Init({
        fonts = { { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf" } } },
        scale = UI.Scale.DEFAULT,
    })
    STATE.phase = "intro"
    refreshUI()
    print("=== 末日生存者 启动 ===")
end

function Stop()
    UI.Shutdown()
end

function refreshUI()
    if STATE.phase == "intro" then
        buildIntroUI()
    elseif STATE.phase == "menu" then
        buildMenuUI()
    elseif STATE.phase == "event" then
        buildEventUI()
    elseif STATE.phase == "play" then
        buildPlayUI()
    elseif STATE.phase == "gameover" then
        buildEndUI(false)
    elseif STATE.phase == "win" then
        buildEndUI(true)
    end
end

function buildIntroUI()
    local introVideo = nil
    if Video.isSupported then
        introVideo = Video.VideoPlayer {
            src = "video/jimeng-2026-05-05-5877-点击继续轮回，然后进入后面的游戏场景敲掉了拜入青木宗的木牌，出现一个青木宗的弹框....mp4",
            width = "100%", height = "100%",
            position = "absolute",
            autoPlay = true,
            loop = false,
            objectFit = "contain",
            backgroundColor = { 0, 0, 0, 255 },
            onEnded = function(self)
                STATE.phase = "menu"
                refreshUI()
            end,
        }
    end

    local root = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = { 0, 0, 0, 255 },
        children = {
            introVideo or UI.Panel { width = "100%", height = "100%", backgroundColor = { 0, 0, 0, 255 } },
            -- 跳过按钮
            UI.Button {
                text = "跳过",
                variant = "outline",
                position = "absolute",
                top = 24, right = 24,
                onClick = function()
                    STATE.phase = "menu"
                    refreshUI()
                end,
            },
            -- 不支持视频时的提示
            not Video.isSupported and UI.Panel {
                width = "100%", height = "100%", position = "absolute",
                justifyContent = "center", alignItems = "center",
                children = {
                    UI.Label { text = "[ 过场视频 ]", fontSize = 18, fontColor = { 150, 150, 170 } },
                    UI.Label { text = "视频播放仅支持 WASM 平台", fontSize = 12, fontColor = { 100, 100, 120 }, marginTop = 8 },
                    UI.Label { text = "点击「跳过」进入游戏", fontSize = 12, fontColor = { 100, 100, 120 }, marginTop = 4 },
                }
            } or nil,
        }
    }
    UI.SetRoot(root)
end

function buildMenuUI()
    local root = UI.Panel {
        width = "100%", height = "100%",
        justifyContent = "center", alignItems = "center",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            UI.Panel { backgroundImage = "image/game_background_20260529130102.png", width = "100%", height = "100%", position = "absolute", opacity = 0.3 },
            UI.Panel {
                width = "90%", maxWidth = 360, padding = 32, gap = 16,
                backgroundColor = { 30, 35, 50, 230 }, borderRadius = 16,
                alignItems = "center",
                children = {
                    UI.Panel { backgroundImage = "image/player_avatar_20260529130312.png", width = 80, height = 80, borderRadius = 40 },
                    UI.Label { text = "末日生存者", fontSize = 24, fontColor = { 255, 255, 255 } },
                    UI.Label { text = "在废土中存活10回合", fontSize = 13, fontColor = { 160, 170, 200 } },
                    UI.Label { text = "管理道具 · 应对事件 · 活下去", fontSize = 12, fontColor = { 120, 130, 160 } },
                    UI.Button { text = "开始生存", variant = "primary", marginTop = 12, onClick = function() startGame() end },
                }
            }
        }
    }
    UI.SetRoot(root)
end

function buildStatusBar()
    local hpRatio = STATE.hp / STATE.maxHp
    local engRatio = STATE.energy / STATE.maxEnergy
    return UI.Panel {
        width = "100%", padding = 12, gap = 8,
        backgroundColor = { 20, 25, 40, 220 },
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", justifyContent = "space-between",
                children = {
                    UI.Label { text = "回合 " .. STATE.turn .. "/" .. STATE.maxTurn, fontSize = 12, fontColor = { 200, 200, 220 } },
                    UI.Label { text = "护盾: " .. STATE.shield, fontSize = 12, fontColor = { 100, 180, 255 } },
                }
            },
            -- HP bar
            UI.Panel {
                width = "100%", height = 16, backgroundColor = { 60, 20, 20 }, borderRadius = 8, overflow = "hidden",
                children = {
                    UI.Panel { width = tostring(math.floor(hpRatio * 100)) .. "%", height = "100%", backgroundColor = { 220, 50, 50 }, borderRadius = 8 },
                    UI.Label { text = "HP " .. STATE.hp .. "/" .. STATE.maxHp, fontSize = 10, fontColor = { 255, 255, 255 }, position = "absolute", left = 8, top = 2 },
                }
            },
            -- Energy bar
            UI.Panel {
                width = "100%", height = 14, backgroundColor = { 20, 40, 60 }, borderRadius = 7, overflow = "hidden",
                children = {
                    UI.Panel { width = tostring(math.floor(engRatio * 100)) .. "%", height = "100%", backgroundColor = { 60, 160, 220 }, borderRadius = 7 },
                    UI.Label { text = "能量 " .. STATE.energy .. "/" .. STATE.maxEnergy, fontSize = 9, fontColor = { 255, 255, 255 }, position = "absolute", left = 8, top = 1 },
                }
            },
        }
    }
end

function buildEventUI()
    local children = {
        UI.Panel { backgroundImage = "image/enemy_mutant_20260529130102.png", width = 64, height = 64 },
        UI.Label { text = STATE.eventText, fontSize = 14, fontColor = { 255, 220, 180 }, textAlign = "center" },
    }
    -- 如果是攻击事件，显示道具列表供使用
    if STATE.eventQueue then
        table.insert(children, UI.Label { text = "使用道具应对，或直接承受伤害(" .. STATE.eventQueue.damage .. ")", fontSize = 11, fontColor = { 200, 150, 150 }, marginTop = 8 })
        -- 道具按钮
        local itemBtns = {}
        for i, item in ipairs(STATE.inventory) do
            local idx = i
            table.insert(itemBtns, UI.Panel {
                width = 64, height = 80, alignItems = "center", gap = 2,
                backgroundColor = { 40, 45, 60, 200 }, borderRadius = 8, padding = 4,
                onClick = function() useItem(idx) end,
                children = {
                    UI.Panel { backgroundImage = item.icon, width = 40, height = 40 },
                    UI.Label { text = item.name, fontSize = 9, fontColor = { 200, 200, 220 } },
                }
            })
        end
        table.insert(children, UI.Panel {
            width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 8, justifyContent = "center", marginTop = 8,
            children = itemBtns,
        })
        table.insert(children, UI.Button { text = "承受伤害", variant = "danger", marginTop = 12, onClick = function() resolveEvent() end })
    else
        table.insert(children, UI.Button { text = "继续", variant = "primary", marginTop = 12, onClick = function() resolveEvent() end })
    end

    local root = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            buildStatusBar(),
            UI.Panel {
                width = "100%", flex = 1, justifyContent = "center", alignItems = "center", padding = 20, gap = 12,
                children = children,
            },
        }
    }
    UI.SetRoot(root)
end

function buildPlayUI()
    -- 道具列表
    local itemCards = {}
    for i, item in ipairs(STATE.inventory) do
        table.insert(itemCards, UI.Panel {
            width = 72, height = 90, alignItems = "center", gap = 2,
            backgroundColor = { 40, 45, 60, 200 }, borderRadius = 8, padding = 6,
            children = {
                UI.Panel { backgroundImage = item.icon, width = 44, height = 44 },
                UI.Label { text = item.name, fontSize = 9, fontColor = { 200, 200, 220 } },
                UI.Label { text = item.desc, fontSize = 8, fontColor = { 140, 150, 170 } },
            }
        })
    end

    local root = UI.Panel {
        width = "100%", height = "100%",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            buildStatusBar(),
            UI.Panel {
                width = "100%", flex = 1, justifyContent = "center", alignItems = "center", padding = 16, gap = 16,
                children = {
                    UI.Label { text = "准备进入下一回合", fontSize = 16, fontColor = { 200, 210, 230 } },
                    UI.Label { text = "背包 (" .. #STATE.inventory .. " 件道具)", fontSize = 12, fontColor = { 140, 150, 180 } },
                    UI.Panel {
                        width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 8, justifyContent = "center",
                        children = itemCards,
                    },
                    UI.Button { text = "下一回合", variant = "primary", marginTop = 12, onClick = function() nextTurn() end },
                }
            },
        }
    }
    UI.SetRoot(root)
end

function buildEndUI(isWin)
    local title = isWin and "你存活了下来!" or "你倒在了废土中..."
    local color = isWin and { 80, 220, 120 } or { 220, 80, 80 }
    local root = UI.Panel {
        width = "100%", height = "100%",
        justifyContent = "center", alignItems = "center",
        backgroundColor = { 20, 22, 30, 255 },
        children = {
            UI.Panel {
                width = "90%", maxWidth = 340, padding = 32, gap = 16,
                backgroundColor = { 30, 35, 50, 230 }, borderRadius = 16, alignItems = "center",
                children = {
                    UI.Panel { backgroundImage = isWin and "image/player_avatar_20260529130312.png" or "image/enemy_mutant_20260529130102.png", width = 72, height = 72, borderRadius = 36 },
                    UI.Label { text = title, fontSize = 20, fontColor = color },
                    UI.Label { text = "存活 " .. math.min(STATE.turn, STATE.maxTurn) .. " 回合", fontSize = 14, fontColor = { 180, 180, 200 } },
                    UI.Button { text = "再来一局", variant = "primary", marginTop = 8, onClick = function() startGame() end },
                    UI.Button { text = "返回主菜单", variant = "outline", onClick = function() STATE.phase = "menu"; refreshUI() end },
                }
            }
        }
    }
    UI.SetRoot(root)
end
