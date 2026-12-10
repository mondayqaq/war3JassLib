library Timer requires CommonLib

// ============================================================================
// 库初始化
// ============================================================================

globals
    private timer GameTimeTimer = null
    private real GameTime = 0.0
    private constant integer INVULNERABLE_TIMER_KEY = -32000
endglobals

// ============================================================================
// 游戏时间系统
// ============================================================================

// 游戏时间更新回调
private function UpdateGameTime takes nothing returns nothing
    set GameTime = GameTime + 0.1
endfunction

// 库初始化函数
function TimerLib_Init takes nothing returns nothing
    if GameTimeTimer == null then
        set GameTimeTimer = CreateTimer()
        call TimerStart(GameTimeTimer, 0.1, true, function UpdateGameTime)
    endif
endfunction

// 获取游戏时间（秒）
function GetGameTime takes nothing returns real
    return GameTime
endfunction

/**
 * 判断计时器变量是否为空
 * DestroyTimer 不会把变量置空，销毁后需要自行将变量设为 null
 *
 * @param whichTimer 目标计时器
 * @returns true = 计时器为空
 */
function IsTimerNull takes timer whichTimer returns boolean
    return whichTimer == null
endfunction

// ============================================================================
// 单位时间间隔系统
// 用于检查单位是否满足时间间隔要求（通用用途）
// 例如：伤害冷却、技能释放间隔、触发间隔等
// ============================================================================

/**
 * 检查单位是否满足时间间隔要求
 * 如果距离上次操作已超过指定间隔，自动更新时间戳并返回 true
 * 
 * @param u 目标单位
 * @param interval 最小时间间隔（秒）
 * @param key 存储键值（用于区分不同操作类型，默认填0）
 * @returns true = 可以执行操作，false = 时间间隔不足
 */
function CheckUnitTimeInterval takes unit u, real interval, integer key returns boolean
    local integer unitId = GetHandleId(u)
    local real lastTime = LoadReal(GlobalHash, unitId, key)
    
    // 如果没有记录时间或间隔已满足
    if lastTime == 0.0 or GameTime - lastTime >= interval then
        call SaveReal(GlobalHash, unitId, key, GameTime)
        return true
    endif
    return false
endfunction

/**
 * 重置单位的时间间隔记录
 * 
 * @param u 目标单位
 * @param key 存储键值
 */
function ResetUnitTimeInterval takes unit u, integer key returns nothing
    call RemoveSavedReal(GlobalHash, GetHandleId(u), key)
endfunction

/**
 * 清理单位所有时间间隔数据
 * 用于单位死亡时清理内存
 * 
 * @param u 目标单位
 */
function CleanUnitAllTimeIntervals takes unit u returns nothing
    call FlushChildHashtable(GlobalHash, GetHandleId(u))
endfunction

// ============================================================================
// 单位动画计时器系统
// ============================================================================

// 计时器回调函数 - 恢复单位
private function ResumeUnitAfterAnimation takes nothing returns nothing
    local timer expiredTimer = GetExpiredTimer()
    local integer timerId = GetHandleId(expiredTimer)
    local unit whichUnit = LoadUnitHandle(GlobalHash, timerId, 0)
    local boolean wasPaused = LoadBoolean(GlobalHash, timerId, 1)
    
    // 检查单位是否仍然有效
    if whichUnit != null and GetUnitTypeId(whichUnit) != 0 then
        if wasPaused then
            call PauseUnit(whichUnit, false)
        endif
        // 重置单位动画
        call ResetUnitAnimation(whichUnit)
    endif
    
    // 清理哈希表数据
    call FlushChildHashtable(GlobalHash, timerId)
    
    // 销毁计时器
    call DestroyTimer(expiredTimer)
    
    // 清理变量
    set expiredTimer = null
    set whichUnit = null
endfunction

/**
 * 播放单位动画，可选暂停单位，指定时间后重置动画
 *
 * @param whichUnit 目标单位
 * @param animation 动画名称
 * @param pauseUnit 是否暂停单位
 * @param seconds 持续时间（秒）
 */
function PlayUnitAnimationTimed takes unit whichUnit, string animation, boolean pauseUnit, real seconds returns nothing
    local timer resumeTimer
    local integer timerId
    
    if seconds <= 0 then
        return
    endif
    
    // 检查单位是否有效
    if whichUnit == null or GetUnitTypeId(whichUnit) == 0 then
        return
    endif
    
    if pauseUnit then
        call PauseUnit(whichUnit, true)
    endif
    
    call SetUnitAnimation(whichUnit, animation)
    
    // 创建计时器用于恢复单位
    set resumeTimer = CreateTimer()
    set timerId = GetHandleId(resumeTimer)
    
    // 将单位和暂停状态保存到哈希表中
    call SaveUnitHandle(GlobalHash, timerId, 0, whichUnit)
    call SaveBoolean(GlobalHash, timerId, 1, pauseUnit)
    
    // 设置计时器，在指定时间后执行恢复操作
    call TimerStart(resumeTimer, seconds, false, function ResumeUnitAfterAnimation)
    
    // 清理计时器变量
    set resumeTimer = null
endfunction

/**
 * 播放单位出生动画
 * 暂停单位并播放出生动画，指定时间后自动恢复
 * 
 * @param whichUnit 目标单位
 * @param seconds 持续时间（秒）
 */
function PlayUnitBirthAnimation takes unit whichUnit, real seconds returns nothing
    call PlayUnitAnimationTimed(whichUnit, "birth", true, seconds)
endfunction

// ============================================================================
// 定时无敌系统
// 通过 GlobalHash 管理单位的无敌计时器
// 单位 → 计时器：parentKey = 单位 handle id，childKey = INVULNERABLE_TIMER_KEY
// 计时器 → 单位：parentKey = 计时器 handle id，childKey = 0
// ============================================================================

// 计时器到期回调：移除无敌并清理数据
private function RemoveInvulnerableCallback takes nothing returns nothing
    local timer t = GetExpiredTimer()
    local integer timerId = GetHandleId(t)
    local unit u = LoadUnitHandle(GlobalHash, timerId, 0)

    if u != null and GetUnitTypeId(u) != 0 then
        call SetUnitInvulnerable(u, false)
        call RemoveSavedHandle(GlobalHash, GetHandleId(u), INVULNERABLE_TIMER_KEY)
    endif

    call FlushChildHashtable(GlobalHash, timerId)
    call DestroyTimer(t)
    set t = null
    set u = null
endfunction

// 设置单位定时无敌
// option: 0 = 设为（将剩余时间设为 duration）, 1 = 增加（在剩余时间基础上增加 duration，支持负数减少）
// 若单位未绑定计时器，则设置无敌并启动计时器
// 若单位已绑定计时器，则根据 option 调整剩余时间
// 减少后剩余时间不足时立即移除无敌
function SetUnitInvulnerableTimed takes unit whichUnit, integer option, real duration returns nothing
    local integer unitId = GetHandleId(whichUnit)
    local timer t
    local real remaining

    if whichUnit == null then
        return
    endif

    if HaveSavedHandle(GlobalHash, unitId, INVULNERABLE_TIMER_KEY) then
        // 已有无敌计时器，调整时间
        set t = LoadTimerHandle(GlobalHash, unitId, INVULNERABLE_TIMER_KEY)
        if option == 0 then
            set remaining = duration
        else
            set remaining = TimerGetRemaining(t) + duration
        endif

        if remaining <= 0 then
            // 剩余时间不足，立即移除无敌
            call SetUnitInvulnerable(whichUnit, false)
            call RemoveSavedHandle(GlobalHash, unitId, INVULNERABLE_TIMER_KEY)
            call FlushChildHashtable(GlobalHash, GetHandleId(t))
            call DestroyTimer(t)
        else
            call TimerStart(t, remaining, false, function RemoveInvulnerableCallback)
        endif
    else
        // 首次设置，duration 必须为正数
        if duration <= 0 then
            set t = null
            return
        endif
        set t = CreateTimer()
        call SetUnitInvulnerable(whichUnit, true)
        call SaveTimerHandle(GlobalHash, unitId, INVULNERABLE_TIMER_KEY, t)
        call SaveUnitHandle(GlobalHash, GetHandleId(t), 0, whichUnit)
        call TimerStart(t, duration, false, function RemoveInvulnerableCallback)
    endif

    set t = null
endfunction

endlibrary